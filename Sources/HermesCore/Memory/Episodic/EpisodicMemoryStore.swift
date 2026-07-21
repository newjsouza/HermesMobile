import Foundation
import SQLite

// MARK: - Episodic Memory (Memória de Eventos e Experiências)
public actor EpisodicMemoryStore {
    
    public func createTable(db: Connection?) throws {
        guard let db else { return }
        try db.run("""
            CREATE TABLE IF NOT EXISTS episodic_memory (
                id TEXT PRIMARY KEY,
                type TEXT NOT NULL,
                content TEXT NOT NULL,
                response TEXT,
                timestamp REAL NOT NULL,
                importance REAL NOT NULL DEFAULT 0.5,
                tags TEXT,
                metadata TEXT
            )
        """)
        try db.run("CREATE INDEX IF NOT EXISTS idx_episodic_timestamp ON episodic_memory(timestamp DESC)")
        try db.run("CREATE INDEX IF NOT EXISTS idx_episodic_importance ON episodic_memory(importance DESC)")
    }
    
    public func save(_ entry: MemoryEntry, db: Connection?) throws {
        guard let db else { return }
        let stmt = try db.prepare("""
            INSERT OR REPLACE INTO episodic_memory (id, type, content, response, timestamp, importance, tags, metadata)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """)
        try stmt.run(
            entry.id.uuidString,
            entry.type.rawValue,
            entry.content,
            entry.response,
            entry.timestamp.timeIntervalSince1970,
            Double(entry.importance),
            try JSONEncoder().encode(entry.tags).base64EncodedString(),
            try JSONEncoder().encode(entry.metadata).base64EncodedString()
        )
    }
    
    public func search(query: String, db: Connection?, limit: Int = 10) async -> [MemoryEntry] {
        guard let db else { return [] }
        var results: [MemoryEntry] = []
        
        do {
            let stmt = try db.prepare("""
                SELECT id, type, content, response, timestamp, importance, tags, metadata
                FROM episodic_memory
                WHERE content LIKE ? OR response LIKE ?
                ORDER BY importance DESC, timestamp DESC
                LIMIT ?
            """)
            
            let pattern = "%\(query)%"
            for row in try stmt.run(pattern, pattern, limit) {
                if let entry = memoryEntry(from: row) {
                    results.append(entry)
                }
            }
        } catch {
            print("Episodic search error: \(error)")
        }
        
        return results
    }
    
    public func recent(limit: Int = 20, db: Connection?) async -> [MemoryEntry] {
        guard let db else { return [] }
        var results: [MemoryEntry] = []
        
        do {
            let stmt = try db.prepare("""
                SELECT id, type, content, response, timestamp, importance, tags, metadata
                FROM episodic_memory
                ORDER BY timestamp DESC
                LIMIT ?
            """)
            
            for row in try stmt.run(limit) {
                if let entry = memoryEntry(from: row) {
                    results.append(entry)
                }
            }
        } catch { }
        
        return results
    }
    
    public func delete(olderThan days: Int, db: Connection?) throws {
        guard let db else { return }
        let cutoff = Date().timeIntervalSince1970 - TimeInterval(days * 86400)
        try db.run("DELETE FROM episodic_memory WHERE timestamp < ? AND importance < 0.3", cutoff)
    }
    
    // MARK: - Helpers
    private func memoryEntry(from row: Statement.Element) -> MemoryEntry? {
        guard let row = row as? [Binding?], row.count >= 8,
              let idStr = row[0] as? String,
              let typeStr = row[1] as? String,
              let content = row[2] as? String,
              let ts = row[4] as? Double else { return nil }
        
        let type = MemoryType(rawValue: typeStr) ?? .conversation
        let response = row[3] as? String
        let importance = Float(row[5] as? Double ?? 0.5)
        
        var tags: [String] = []
        var metadata: [String: String] = [:]
        
        if let tagsStr = row[6] as? String, let data = Data(base64Encoded: tagsStr) {
            tags = (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        if let metaStr = row[7] as? String, let data = Data(base64Encoded: metaStr) {
            metadata = (try? JSONDecoder().decode([String: String].self, from: data)) ?? []
        }
        
        return MemoryEntry(
            id: UUID(uuidString: idStr) ?? UUID(),
            type: type,
            content: content,
            response: response,
            timestamp: Date(timeIntervalSince1970: ts),
            importance: importance,
            tags: tags,
            metadata: metadata
        )
    }
}
