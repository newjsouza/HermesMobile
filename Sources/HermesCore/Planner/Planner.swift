import Foundation

/// Planner - o cérebro do agente. Transforma intenções em planos executáveis.
public actor Planner {
    
    public struct Plan: Sendable {
        public let id: UUID
        public let intent: ConversationManager.Intent
        public private(set) var tasks: [PlanTask]
        public private(set) var results: [TaskResult]
        public let createdAt: Date
        
        public init(id: UUID = UUID(), intent: ConversationManager.Intent,
                    tasks: [PlanTask] = [], createdAt: Date = Date()) {
            self.id = id
            self.intent = intent
            self.tasks = tasks
            self.results = []
            self.createdAt = createdAt
        }
        
        public mutating func addResult(_ result: TaskResult) {
            results.append(result)
        }
        
        public var summary: String {
            "Plan(\(id.uuidString.prefix(8))): \(tasks.count) tasks"
        }
    }
    
    public func createPlan(for intent: ConversationManager.Intent) async -> Plan {
        let tasks = await decomposeIntent(intent)
        let prioritized = await prioritizeTasks(tasks)
        return Plan(intent: intent, tasks: prioritized)
    }
    
    private func decomposeIntent(_ intent: ConversationManager.Intent) async -> [PlanTask] {
        var tasks: [PlanTask] = []
        
        switch intent.type {
        case .question:
            tasks.append(PlanTask(
                tool: "memory_search",
                parameters: ["query": intent.normalizedText],
                description: "Buscar na memória informações relevantes"
            ))
            
        case .command:
            tasks.append(PlanTask(
                tool: identifyTool(for: intent.normalizedText),
                parameters: extractParameters(from: intent.normalizedText),
                description: "Executar comando do usuário"
            ))
            
        case .memoryRecall:
            tasks.append(PlanTask(
                tool: "memory_recall",
                parameters: ["query": intent.normalizedText, "depth": "deep"],
                description: "Recuperar memórias de longo prazo"
            ))
            
        case .planning:
            tasks.append(PlanTask(
                tool: "memory_search",
                parameters: ["query": intent.normalizedText],
                description: "Verificar contextos relacionados"
            ))
            tasks.append(PlanTask(
                tool: "planner_analyze",
                parameters: ["goal": intent.normalizedText],
                description: "Analisar e estruturar plano"
            ))
            
        case .attachment:
            for attachment in intent.attachments {
                tasks.append(PlanTask(
                    tool: attachmentTool(for: attachment.type),
                    parameters: ["attachment_id": attachment.id.uuidString],
                    description: "Processar anexo \(attachment.type.rawValue)"
                ))
            }
            
        case .casual:
            tasks.append(PlanTask(
                tool: "conversation",
                parameters: ["style": "casual"],
                description: "Responder conversa casual"
            ))
        }
        
        return tasks
    }
    
    private func prioritizeTasks(_ tasks: [PlanTask]) async -> [PlanTask] {
        // Por enquanto, mantém ordem original
        // Futuro: ordenar por dependências e prioridade
        return tasks
    }
    
    private func identifyTool(for text: String) -> String {
        let toolMap: [(String, String)] = [
            ("crie arquiv", "file_create"),
            ("mande email", "email_send"),
            ("envie mensagem", "message_send"),
            ("agende", "calendar_create"),
            ("lembre", "reminder_create"),
            ("adicione contat", "contacts_add"),
            ("toque música", "music_play"),
            ("abra", "app_open"),
            ("pesquis", "web_search"),
            ("traduz", "translate"),
            ("resum", "summarize"),
        ]
        for (keyword, tool) in toolMap {
            if text.lowercased().contains(keyword) {
                return tool
            }
        }
        return "general_command"
    }
    
    private func extractParameters(from text: String) -> [String: String] {
        var params: [String: String] = [:]
        // Extrai o objeto da ação (primeiro substantivo depois do verbo)
        let words = text.split(separator: " ").map(String.init)
        if words.count > 1 {
            params["action"] = words[0]
            params["object"] = words.dropFirst().joined(separator: " ")
        }
        return params
    }
    
    private func attachmentTool(for type: AttachmentType) -> String {
        switch type {
        case .image: return "vision_analyze"
        case .video: return "video_analyze"
        case .audio: return "audio_transcribe"
        case .document, .pdf: return "document_analyze"
        case .location: return "location_query"
        case .contact: return "contacts_query"
        }
    }
}

// MARK: - PlanTask
public struct PlanTask: Sendable {
    public let id: UUID
    public let tool: String
    public let parameters: [String: Any]
    public let description: String
    public let priority: Int
    
    public init(id: UUID = UUID(), tool: String, parameters: [String: Any] = [:],
                description: String = "", priority: Int = 5) {
        self.id = id
        self.tool = tool
        self.parameters = parameters
        self.description = description
        self.priority = priority
    }
}
