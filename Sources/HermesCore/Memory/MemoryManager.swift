import Foundation
import SQLite

/// Sistema Cognitivo de Memória (CMS)
/// O coração do Hermes Mobile. Gerencia 4 camadas de memória:
/// 1. Conversation Buffer (curto prazo)
/// 2. Working Memory (objetivos atuais)
/// 3. Long Term Memory (SQLite)
/// 4. Semantic Memory (embeddings + banco vetorial)
public actor MemoryManager {
    public static let shared = MemoryManager()
    
    // MARK: - Componentes
    private let episodicStore = EpisodicMemoryStore()
    private let semanticStore = SemanticMemoryStore()
    private let proceduralStore = ProceduralMemoryStore()
    private let consolidationEngine = ConsolidationEngine()
    private let reflectionEngine = ReflectionEngine()
    
    private var conversationBuffer: [MemoryEntry] = []
    private var workingMemory: WorkingMemory = .init()
    
    private let MAX_BUFFER_SIZE = 30
    private let db: Connection?
    
    private init() {
        let path = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("hermes_memory.db")
            .path ?? ":memory:"
        
        self.db = try? Connection(path)
    }
    
    public func initialize() async throws {
        try createTables()
    }
    
    // MARK: - Store
    public func store(_ entry: MemoryEntry) async {
        // Sempre vai para o buffer
        conversationBuffer.append(entry)
        if conversationBuffer.count > MAX_BUFFER_SIZE {
            await consolidateBuffer()
        }
        
        // Armazena no banco permanente
        try? episodicStore.save(entry, db: db)
        
        // Atualiza working memory se for importante
        if entry.importance > 0.6 {
            await workingMemory.merge(entry: entry)
        }
    }
    
    public func getRelevantContext(for query: String) async -> MemoryContext {
        let recentConversations = conversationBuffer.suffix(5)
        let workingContext = await workingMemory.getContext()
        let semanticResults = await semanticStore.search(query: query, db: db, limit: 5)
        let episodicResults = await episodicStore.search(query: query, db: db, limit: 5)
        
        return MemoryContext(
            workingMemory: workingContext,
            recentConversations: recentConversations.map { $0.content },
            semanticMemory: semanticResults.map { $0.content },
            episodicMemory: episodicResults.map { $0.summary }
        )
    }
    
    public func search(_ query: String, limit: Int = 10) async -> [MemoryEntry] {
        var results: [MemoryEntry] = []
        
        // 1. Buffer
        let bufferHits = conversationBuffer.filter {
            $0.content.lowercased().contains(query.lowercased())
        }.suffix(limit)
        results.append(contentsOf: bufferHits)
        
        // 2. Banco semântico
        let semantic = await semanticStore.search(query: query, db: db, limit: limit)
        results.append(contentsOf: semantic)
        
        // 3. Banco episódico
        let episodic = await episodicStore.search(query: query, db: db, limit: limit)
        results.append(contentsOf: episodic)
        
        return Array(results.prefix(limit))
    }
    
    // MARK: - Consolidação
    public func consolidate() async {
        await consolidateBuffer()
        await consolidationEngine.run(
            episodicStore: episodicStore,
            semanticStore: semanticStore,
            proceduralStore: proceduralStore,
            db: db
        )
        await reflectionEngine.run(
            workingMemory: workingMemory,
            episodicStore: episodicStore,
            db: db
        )
    }
    
    private func consolidateBuffer() async {
        guard conversationBuffer.count > MAX_BUFFER_SIZE / 2 else { return }
        
        let overflow = conversationBuffer.dropLast(MAX_BUFFER_SIZE / 2)
        let summary = overflow.map { "[\($0.type.rawValue)] \($0.content.prefix(100))" }.joined(separator: "\n")
        
        let consolidated = MemoryEntry(
            id: UUID(),
            type: .consolidated,
            content: summary,
            response: nil,
            timestamp: Date(),
            importance: 0.3
        )
        
        try? episodicStore.save(consolidated, db: db)
        conversationBuffer = Array(conversationBuffer.suffix(MAX_BUFFER_SIZE / 2))
    }
    
    // MARK: - SQLite Tables
    private func createTables() throws {
        guard let db else { return }
        try episodicStore.createTable(db: db)
        try semanticStore.createTable(db: db)
        try proceduralStore.createTable(db: db)
    }
    
    // MARK: - Stats
    public func getStats() async -> MemoryStats {
        let bufferCount = conversationBuffer.count
        let dbCount = (try? db?.scalar("SELECT COUNT(*) FROM episodic_memory") ?? 0) ?? 0
        let semanticCount = (try? db?.scalar("SELECT COUNT(*) FROM semantic_memory") ?? 0) ?? 0
        
        return MemoryStats(
            bufferSize: bufferCount,
            episodicCount: dbCount,
            semanticCount: semanticCount,
            lastConsolidation: await consolidationEngine.lastRun,
            workingMemoryItems: await workingMemory.items.count
        )
    }
}

// MARK: - Supporting Types
public struct MemoryEntry: Sendable {
    public let id: UUID
    public let type: MemoryType
    public let content: String
    public let response: String?
    public let timestamp: Date
    public let importance: Float
    public let tags: [String]
    public let metadata: [String: String]
    
    public init(id: UUID, type: MemoryType, content: String, response: String? = nil,
                timestamp: Date = Date(), importance: Float = 0.5,
                tags: [String] = [], metadata: [String: String] = [:]) {
        self.id = id
        self.type = type
        self.content = content
        self.response = response
        self.timestamp = timestamp
        self.importance = importance
        self.tags = tags
        self.metadata = metadata
    }
    
    public var summary: String {
        content.prefix(150).appending(content.count > 150 ? "..." : "")
    }
}

public enum MemoryType: String, Codable, Sendable {
    case conversation
    case knowledge
    case project
    case person
    case preference
    case decision
    case experience
    case habit
    case consolidated
    case reflection
}

public struct MemoryContext: Sendable {
    public let workingMemory: WorkingMemoryInfo
    public let recentConversations: [String]
    public let semanticMemory: [String]
    public let episodicMemory: [String]
    
    public var isEmpty: Bool {
        workingMemory.isEmpty && recentConversations.isEmpty && semanticMemory.isEmpty && episodicMemory.isEmpty
    }
}

public struct MemoryStats: Sendable {
    public let bufferSize: Int
    public let episodicCount: Int
    public let semanticCount: Int
    public let lastConsolidation: Date?
    public let workingMemoryItems: Int
}

// MARK: - Working Memory
public actor WorkingMemory {
    public private(set) var items: [WorkingMemoryItem] = []
    
    public struct WorkingMemoryItem: Sendable {
        public let id: UUID
        public let category: String
        public let content: String
        public let importance: Float
        public let timestamp: Date
        
        public init(id: UUID = UUID(), category: String, content: String,
                    importance: Float = 0.5, timestamp: Date = Date()) {
            self.id = id
            self.category = category
            self.content = content
            self.importance = importance
            self.timestamp = timestamp
        }
    }
    
    public struct WorkingMemoryInfo: Sendable {
        public let currentGoal: String?
        public let activeProjects: [String]
        public let recentPeople: [String]
        public let priorities: [String]
        
        public var isEmpty: Bool {
            currentGoal == nil && activeProjects.isEmpty && recentPeople.isEmpty && priorities.isEmpty
        }
    }
    
    public func merge(entry: MemoryEntry) {
        let item = WorkingMemoryItem(
            category: entry.type.rawValue,
            content: entry.content,
            importance: entry.importance,
            timestamp: entry.timestamp
        )
        items.append(item)
        
        // Mantém só os mais importantes
        items.sort { $0.importance > $1.importance }
        if items.count > 20 {
            items = Array(items.prefix(20))
        }
    }
    
    public func getContext() -> WorkingMemoryInfo {
        let currentGoal = items.first(where: { $0.category == "project" })?.content
        let activeProjects = items.filter { $0.category == "project" }.map { $0.content }
        let recentPeople = items.filter { $0.category == "person" }.map { $0.content }
        let priorities = items.filter { $0.importance > 0.8 }.map { $0.content }
        
        return WorkingMemoryInfo(
            currentGoal: currentGoal,
            activeProjects: activeProjects,
            recentPeople: recentPeople,
            priorities: priorities
        )
    }
    
    public func setGoal(_ goal: String) {
        let item = WorkingMemoryItem(category: "project", content: goal, importance: 1.0)
        items.insert(item, at: 0)
    }
}
