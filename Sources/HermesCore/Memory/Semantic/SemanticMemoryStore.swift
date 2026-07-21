import Foundation
import SQLite

// MARK: - Semantic Memory (Conhecimentos, Conceitos, Relações)
public actor SemanticMemoryStore {
    
    public func createTable(db: Connection?) throws {
        guard let db else { return }
        try db.run("""
            CREATE TABLE IF NOT EXISTS semantic_memory (
                id TEXT PRIMARY KEY,
                concept TEXT NOT NULL,
                definition TEXT NOT NULL,
                category TEXT NOT NULL DEFAULT 'general',
                embedding BLOB,
                relations TEXT,
                source TEXT,
                confidence REAL DEFAULT 1.0,
                timestamp REAL NOT NULL,
                access_count INTEGER DEFAULT 0
            )
        """)
        try db.run("CREATE INDEX IF NOT EXISTS idx_semantic_concept ON semantic_memory(concept)")
        try db.run("CREATE INDEX IF NOT EXISTS idx_semantic_category ON semantic_memory(category)")
    }
    
    public func store(concept: String, definition: String, category: String = "general",
                      relations: [String] = [], source: String? = nil, db: Connection?) throws {
        guard let db else { return }
        
        let stmt = try db.prepare("""
            INSERT OR REPLACE INTO semantic_memory (id, concept, definition, category, relations, source, timestamp)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """)
        try stmt.run(
            UUID().uuidString,
            concept.lowercased(),
            definition,
            category,
            try JSONEncoder().encode(relations).base64EncodedString(),
            source,
            Date().timeIntervalSince1970
        )
    }
    
    public func search(query: String, db: Connection?, limit: Int = 10) async -> [MemoryEntry] {
        guard let db else { return [] }
        var results: [MemoryEntry] = []
        
        do {
            let stmt = try db.prepare("""
                SELECT id, concept, definition, category, timestamp, confidence
                FROM semantic_memory
                WHERE concept LIKE ? OR definition LIKE ?
                ORDER BY confidence DESC, access_count DESC
                LIMIT ?
            """)
            
            let pattern = "%\(query.lowercased())%"
            for row in try stmt.run(pattern, pattern, limit) {
                guard let row = row as? [Binding?], row.count >= 6,
                      let idStr = row[0] as? String,
                      let concept = row[1] as? String,
                      let definition = row[2] as? String,
                      let category = row[3] as? String,
                      let ts = row[4] as? Double else { continue }
                
                let entry = MemoryEntry(
                    id: UUID(uuidString: idStr) ?? UUID(),
                    type: .knowledge,
                    content: "\(concept): \(definition)",
                    timestamp: Date(timeIntervalSince1970: ts),
                    importance: Float(row[5] as? Double ?? 0.5),
                    tags: [category]
                )
                results.append(entry)
            }
        } catch { }
        
        return results
    }
    
    public func incrementAccess(concept: String, db: Connection?) throws {
        guard let db else { return }
        try db.run("UPDATE semantic_memory SET access_count = access_count + 1 WHERE concept = ?", concept.lowercased())
    }
}

// MARK: - Procedural Memory (Como fazer — Skills, Padrões, Fluxos)
public actor ProceduralMemoryStore {
    
    public func createTable(db: Connection?) throws {
        guard let db else { return }
        try db.run("""
            CREATE TABLE IF NOT EXISTS procedural_memory (
                id TEXT PRIMARY KEY,
                skill_name TEXT NOT NULL UNIQUE,
                description TEXT NOT NULL,
                steps TEXT NOT NULL,
                trigger_phrases TEXT,
                tools_required TEXT,
                category TEXT DEFAULT 'general',
                version INTEGER DEFAULT 1,
                timestamp REAL NOT NULL
            )
        """)
    }
    
    public func store(skill: ProceduralSkill, db: Connection?) throws {
        guard let db else { return }
        let stmt = try db.prepare("""
            INSERT OR REPLACE INTO procedural_memory
            (id, skill_name, description, steps, trigger_phrases, tools_required, category, version, timestamp)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """)
        try stmt.run(
            skill.id.uuidString,
            skill.name,
            skill.description,
            try JSONEncoder().encode(skill.steps).base64EncodedString(),
            try JSONEncoder().encode(skill.triggerPhrases).base64EncodedString(),
            try JSONEncoder().encode(skill.toolsRequired).base64EncodedString(),
            skill.category,
            skill.version,
            Date().timeIntervalSince1970
        )
    }
    
    public func findSkill(for input: String, db: Connection?) async -> ProceduralSkill? {
        guard let db else { return nil }
        
        do {
            let stmt = try db.prepare("""
                SELECT id, skill_name, description, steps, trigger_phrases, tools_required, category, version
                FROM procedural_memory
            """)
            
            for row in try stmt.run() {
                guard let row = row as? [Binding?], row.count >= 8,
                      let idStr = row[0] as? String,
                      let name = row[1] as? String else { continue }
                
                var triggerPhrases: [String] = []
                if let tpStr = row[4] as? String, let data = Data(base64Encoded: tpStr) {
                    triggerPhrases = (try? JSONDecoder().decode([String].self, from: data)) ?? []
                }
                
                if triggerPhrases.contains(where: { input.lowercased().contains($0.lowercased()) }) {
                    let description = row[2] as? String ?? ""
                    var steps: [String] = []
                    if let stepsStr = row[3] as? String, let data = Data(base64Encoded: stepsStr) {
                        steps = (try? JSONDecoder().decode([String].self, from: data)) ?? []
                    }
                    var tools: [String] = []
                    if let tlStr = row[5] as? String, let data = Data(base64Encoded: tlStr) {
                        tools = (try? JSONDecoder().decode([String].self, from: data)) ?? []
                    }
                    
                    return ProceduralSkill(
                        id: UUID(uuidString: idStr) ?? UUID(),
                        name: name,
                        description: description,
                        steps: steps,
                        triggerPhrases: triggerPhrases,
                        toolsRequired: tools,
                        category: row[6] as? String ?? "general",
                        version: row[7] as? Int ?? 1
                    )
                }
            }
        } catch { }
        
        return nil
    }
}

public struct ProceduralSkill: Codable, Sendable {
    public let id: UUID
    public let name: String
    public let description: String
    public let steps: [String]
    public let triggerPhrases: [String]
    public let toolsRequired: [String]
    public let category: String
    public let version: Int
}
