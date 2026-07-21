import Foundation

/// Networking — Gerencia chamadas de rede do Hermes
public actor NetworkingManager {
    public static let shared = NetworkingManager()
    
    public enum NetworkMode: String, Sendable {
        case offline
        case wifi
        case cellular
    }
    
    @Published public private(set) var mode: NetworkMode = .offline
    
    private let session: URLSession
    private let decoder = JSONDecoder()
    
    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }
    
    public func updateMode(_ newMode: NetworkMode) {
        mode = newMode
    }
    
    public func fetch<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        let (data, _) = try await session.data(from: url)
        return try decoder.decode(type, from: data)
    }
    
    public func fetchData(from url: URL) async throws -> Data {
        let (data, _) = try await session.data(from: url)
        return data
    }
    
    public func isAvailable() async -> Bool {
        mode != .offline
    }
}

/// Skills — Módulo de habilidades extensíveis
public struct Skill: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let description: String
    public let category: String
    public let promptTemplate: String?
    public let toolsRequired: [String]
    public let permissionsRequired: [SecurityManager.Permission]
    public let enabled: Bool
    
    public init(id: String = UUID().uuidString, name: String, description: String,
                category: String = "general", promptTemplate: String? = nil,
                toolsRequired: [String] = [], permissionsRequired: [SecurityManager.Permission] = [],
                enabled: Bool = true) {
        self.id = id
        self.name = name
        self.description = description
        self.category = category
        self.promptTemplate = promptTemplate
        self.toolsRequired = toolsRequired
        self.permissionsRequired = permissionsRequired
        self.enabled = enabled
    }
}

public actor SkillManager {
    public static let shared = SkillManager()
    
    private var skills: [String: Skill] = [:]
    
    public func register(_ skill: Skill) {
        skills[skill.id] = skill
    }
    
    public func getSkill(_ id: String) -> Skill? { skills[id] }
    public func getAllSkills() -> [Skill] { Array(skills.values) }
    
    public func getSkillsForCategory(_ category: String) -> [Skill] {
        skills.values.filter { $0.category == category && $0.enabled }
    }
}
