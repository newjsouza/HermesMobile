import Foundation

/// Gerenciador de Conversação - normaliza e expande intenções do usuário
public actor ConversationManager {
    public struct Intent: Sendable {
        public let rawText: String
        public let normalizedText: String
        public let type: IntentType
        public let entities: [String: String]
        public let attachments: [Attachment]
        public let timestamp: Date
        
        public init(rawText: String, normalizedText: String, type: IntentType,
                    entities: [String: String] = [:], attachments: [Attachment] = [],
                    timestamp: Date = Date()) {
            self.rawText = rawText
            self.normalizedText = normalizedText
            self.type = type
            self.entities = entities
            self.attachments = attachments
            self.timestamp = timestamp
        }
    }
    
    public enum IntentType: String, Sendable {
        case question, command, memoryRecall, planning, casual, attachment
    }
    
    private let contextHistory: ContextHistory
    private let MAX_HISTORY_SIZE = 50
    
    public init() {
        self.contextHistory = ContextHistory()
    }
    
    public func processInput(_ text: String, attachments: [Attachment] = []) async -> Intent {
        let normalized = normalize(text)
        let type = classifyIntent(normalized, hasAttachments: !attachments.isEmpty)
        let entities = extractEntities(from: normalized)
        
        await contextHistory.add(message: .user(text: normalized, type: type))
        await trimHistory()
        
        return Intent(
            rawText: text,
            normalizedText: normalized,
            type: type,
            entities: entities,
            attachments: attachments
        )
    }
    
    private func normalize(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Normaliza pontuação
        result = result.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        // Expande abreviações comuns
        let expansions = [
            "vc": "você", "tb": "também", "pq": "por que",
            "q": "que", "ñ": "não", "td": "tudo",
            "blz": "beleza", "obg": "obrigado", "pfv": "por favor"
        ]
        for (abbr, full) in expansions {
            result = result.replacingOccurrences(of: "\\b\(abbr)\\b", with: full, options: .regularExpression)
        }
        return result
    }
    
    private func classifyIntent(_ text: String, hasAttachments: Bool) -> IntentType {
        if hasAttachments { return .attachment }
        let questionWords = ["como", "o que", "qual", "quando", "onde", "por que",
                           "quem", "quanto", "para que", "será que", "me explique"]
        if questionWords.contains(where: { text.lowercased().hasPrefix($0) }) || text.hasSuffix("?") {
            return .question
        }
        let commandWords = ["crie", "faça", "gere", "execute", "abra", "mande",
                          "envie", "agende", "lembre", "adicione", "cancele"]
        if commandWords.contains(where: { text.lowercased().hasPrefix($0) }) {
            return .command
        }
        let memoryWords = ["lembra", "quem é", "o que sabe sobre", "onde está",
                         "meu projeto", "minha meta", "meu objetivo"]
        if memoryWords.contains(where: { text.lowercased().contains($0) }) {
            return .memoryRecall
        }
        let planWords = ["quero", "preciso", "vou", "planejar", "organizar"]
        if planWords.contains(where: { text.lowercased().hasPrefix($0) }) {
            return .planning
        }
        return .casual
    }
    
    private func extractEntities(from text: String) -> [String: String] {
        var entities: [String: String] = [:]
        
        // Datas
        let datePatterns = [
            "\\b(hoje|amanhã|depois de amanhã|ontem)\\b",
            "\\b(segunda|terça|quarta|quinta|sexta|sábado|domingo)\\b",
            "\\b\\d{1,2}/\\d{1,2}(/\\d{2,4})?\\b"
        ]
        for pattern in datePatterns {
            if let match = text.range(of: pattern, options: .regularExpression) {
                entities["data"] = String(text[match])
                break
            }
        }
        
        // Horas
        if let match = text.range(of: "\\b\\d{1,2}:\\d{2}\\b", options: .regularExpression) {
            entities["hora"] = String(text[match])
        }
        
        // URLs
        if let match = text.range(of: "https?://[^\\s]+", options: .regularExpression) {
            entities["url"] = String(text[match])
        }
        
        return entities
    }
    
    private func trimHistory() async {
        if await contextHistory.count > MAX_HISTORY_SIZE {
            await contextHistory.trim(to: MAX_HISTORY_SIZE)
        }
    }
    
    public func getContext() async -> ContextHistory {
        return contextHistory
    }
}

// MARK: - Context History
public actor ContextHistory {
    public private(set) var messages: [ContextMessage] = []
    
    public var count: Int { messages.count }
    
    public func add(message: ContextMessage) {
        messages.append(message)
    }
    
    public func trim(to limit: Int) {
        if messages.count > limit {
            messages = Array(messages.suffix(limit))
        }
    }
    
    public func recent(_ count: Int = 10) -> [ContextMessage] {
        Array(messages.suffix(count))
    }
    
    public func getSummary() -> String {
        let recent = recent(5)
        return recent.map { msg in
            "[\(msg.type.rawValue)] \(msg.text.prefix(100))"
        }.joined(separator: "\n")
    }
}

public enum ContextMessage: Sendable {
    case user(text: String, type: ConversationManager.IntentType)
    case assistant(text: String)
    case system(text: String)
    case tool(name: String, result: String)
    
    public var text: String {
        switch self {
        case .user(let t, _): return t
        case .assistant(let t): return t
        case .system(let t): return t
        case .tool(_, let r): return r
        }
    }
    
    public var type: String {
        switch self {
        case .user: return "user"
        case .assistant: return "assistant"
        case .system: return "system"
        case .tool: return "tool"
        }
    }
}
