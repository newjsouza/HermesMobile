import Foundation
import SQLite

/// Database Manager — Gerencia conexões SQLite
public actor DatabaseManager {
    public static let shared = DatabaseManager()
    
    public private(set) var db: Connection?
    
    private init() {
        setupDatabase()
    }
    
    private func setupDatabase() {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let documentsPath = paths.first else { return }
        
        let dbPath = documentsPath.appendingPathComponent("hermes.db").path
        db = try? Connection(dbPath)
        
        createTables()
    }
    
    private func createTables() {
        guard let db else { return }
        
        try? db.run("""
            CREATE TABLE IF NOT EXISTS conversations (
                id TEXT PRIMARY KEY,
                title TEXT,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL,
                message_count INTEGER DEFAULT 0,
                model_used TEXT,
                is_archived INTEGER DEFAULT 0
            )
        """)
        
        try? db.run("""
            CREATE TABLE IF NOT EXISTS messages (
                id TEXT PRIMARY KEY,
                conversation_id TEXT NOT NULL,
                role TEXT NOT NULL,
                content TEXT NOT NULL,
                timestamp REAL NOT NULL,
                tokens_used INTEGER DEFAULT 0,
                attachments TEXT,
                metadata TEXT,
                FOREIGN KEY (conversation_id) REFERENCES conversations(id)
            )
        """)
        
        try? db.run("""
            CREATE TABLE IF NOT EXISTS skills (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL UNIQUE,
                description TEXT NOT NULL,
                category TEXT DEFAULT 'general',
                enabled INTEGER DEFAULT 1,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            )
        """)
        
        try? db.run("CREATE INDEX IF NOT EXISTS idx_messages_conv ON messages(conversation_id, timestamp)")
        try? db.run("CREATE INDEX IF NOT EXISTS idx_conversations_updated ON conversations(updated_at DESC)")
    }
    
    // MARK: - Conversas
    public func createConversation(title: String? = nil) async throws -> String {
        guard let db else { throw HermesError.executionFailed("Database not available") }
        let id = UUID().uuidString
        let now = Date().timeIntervalSince1970
        
        try db.run("INSERT INTO conversations (id, title, created_at, updated_at) VALUES (?, ?, ?, ?)",
                    id, title ?? "Nova conversa", now, now)
        return id
    }
    
    public func saveMessage(conversationId: String, role: String, content: String) async throws {
        guard let db else { throw HermesError.executionFailed("Database not available") }
        let id = UUID().uuidString
        let now = Date().timeIntervalSince1970
        
        try db.run("INSERT INTO messages (id, conversation_id, role, content, timestamp) VALUES (?, ?, ?, ?, ?)",
                    id, conversationId, role, content, now)
        try db.run("UPDATE conversations SET updated_at = ?, message_count = message_count + 1 WHERE id = ?",
                    now, conversationId)
    }
    
    public func getConversations(limit: Int = 50) async -> [ConversationSummary] {
        guard let db else { return [] }
        var results: [ConversationSummary] = []
        
        do {
            for row in try db.prepare("SELECT id, title, created_at, updated_at, message_count FROM conversations ORDER BY updated_at DESC LIMIT ?", limit) {
                guard let row = row as? [Binding?], row.count >= 5,
                      let id = row[0] as? String else { continue }
                
                results.append(ConversationSummary(
                    id: id,
                    title: row[1] as? String ?? "Sem título",
                    createdAt: Date(timeIntervalSince1970: row[2] as? Double ?? 0),
                    updatedAt: Date(timeIntervalSince1970: row[3] as? Double ?? 0),
                    messageCount: row[4] as? Int ?? 0
                ))
            }
        } catch { }
        
        return results
    }
    
    public func getMessages(conversationId: String, limit: Int = 100) async -> [MessageRecord] {
        guard let db else { return [] }
        var results: [MessageRecord] = []
        
        do {
            for row in try db.prepare("""
                SELECT id, role, content, timestamp, tokens_used
                FROM messages WHERE conversation_id = ?
                ORDER BY timestamp ASC LIMIT ?
            """, conversationId, limit) {
                guard let row = row as? [Binding?], row.count >= 5,
                      let id = row[0] as? String,
                      let role = row[1] as? String,
                      let content = row[2] as? String else { continue }
                
                results.append(MessageRecord(
                    id: id,
                    role: role,
                    content: content,
                    timestamp: Date(timeIntervalSince1970: row[3] as? Double ?? 0),
                    tokensUsed: row[4] as? Int
                ))
            }
        } catch { }
        
        return results
    }
    
    public func searchMessages(query: String, limit: Int = 20) async -> [MessageRecord] {
        guard let db else { return [] }
        var results: [MessageRecord] = []
        
        do {
            let pattern = "%\(query)%"
            for row in try db.prepare("""
                SELECT id, role, content, timestamp, tokens_used
                FROM messages WHERE content LIKE ?
                ORDER BY timestamp DESC LIMIT ?
            """, pattern, limit) {
                guard let row = row as? [Binding?], row.count >= 5,
                      let id = row[0] as? String,
                      let role = row[1] as? String,
                      let content = row[2] as? String else { continue }
                
                results.append(MessageRecord(
                    id: id,
                    role: role,
                    content: content,
                    timestamp: Date(timeIntervalSince1970: row[3] as? Double ?? 0),
                    tokensUsed: row[4] as? Int
                ))
            }
        } catch { }
        
        return results
    }
    
    public func deleteConversation(id: String) async throws {
        guard let db else { throw HermesError.executionFailed("Database not available") }
        try db.run("DELETE FROM messages WHERE conversation_id = ?", id)
        try db.run("DELETE FROM conversations WHERE id = ?", id)
    }
}

// MARK: - Record Types
public struct ConversationSummary: Sendable, Identifiable {
    public let id: String
    public let title: String
    public let createdAt: Date
    public let updatedAt: Date
    public let messageCount: Int
}

public struct MessageRecord: Sendable, Identifiable {
    public let id: String
    public let role: String
    public let content: String
    public let timestamp: Date
    public let tokensUsed: Int?
}

// MARK: - Embeddings
public actor EmbeddingStore {
    public static let shared = EmbeddingStore()
    
    private var embeddings: [[Float]] = []
    private var texts: [String] = []
    
    public func add(text: String, embedding: [Float]) {
        texts.append(text)
        embeddings.append(embedding)
    }
    
    public func search(queryEmbedding: [Float], topK: Int = 5) -> [(String, Float)] {
        guard !embeddings.isEmpty else { return [] }
        
        let scores = embeddings.map { cosineSimilarity(queryEmbedding, $0) }
        let indexed = scores.enumerated().sorted { $0.element > $1.element }
        
        return indexed.prefix(topK).map { (texts[$0.offset], $0.element) }
    }
    
    private func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        let dotProduct = zip(a, b).map(*).reduce(0, +)
        let normA = sqrt(a.map { $0 * $0 }.reduce(0, +))
        let normB = sqrt(b.map { $0 * $0 }.reduce(0, +))
        guard normA > 0, normB > 0 else { return 0 }
        return dotProduct / (normA * normB)
    }
}
