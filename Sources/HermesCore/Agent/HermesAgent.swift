import Foundation

/// Agente Central — compõe Runtime, Memória, Planejador e Ferramentas em uma interface unificada
public final class HermesAgent: @unchecked Sendable {
    public static let shared = HermesAgent()
    
    public let runtime = HermesRuntime.shared
    public let memory = MemoryManager.shared
    public let planner = Planner()
    public let tools = ToolRegistry.shared
    public let security = SecurityManager.shared
    public let voice = VoiceEngine.shared
    public let vision = VisionEngine.shared
    public let inference = InferenceEngine.shared
    public let database = DatabaseManager.shared
    
    private let conversationManager = ConversationManager()
    
    private init() {}
    
    /// Ponto de entrada principal — processa uma mensagem do usuário
    public func process(_ text: String, attachments: [Attachment] = []) async -> AsyncStream<String> {
        await runtime.processMessage(text, attachments: attachments)
    }
    
    /// Inicia uma conversa por voz
    public func startVoiceConversation() async throws {
        try await voice.startListening()
    }
    
    /// Para a conversa por voz
    public func stopVoiceConversation() {
        voice.stopListening()
    }
    
    /// Executa consolidação noturna
    public func nightlyConsolidation() async {
        await memory.consolidate()
        security.autoRevoke(days: 30)
    }
    
    /// Carrega um modelo LLM
    public func loadModel(_ config: InferenceEngine.ModelConfig) async throws {
        try await inference.loadModel(config)
    }
    
    /// Verifica status do sistema
    public func healthCheck() async -> HealthStatus {
        HealthStatus(
            modelLoaded: await inference.loadedModel != nil,
            modelName: await inference.loadedModel?.name ?? "Nenhum",
            memoryStats: await memory.getStats(),
            voiceState: await voice.state,
            permissionsGranted: security.grantedPermissions.count,
            databaseAvailable: true
        )
    }
    
    /// Exporta dados do usuário (GDPR)
    public func exportUserData() async -> Data {
        // Coleta todas as memórias, conversas, preferências
        Data()
    }
    
    /// Limpa todos os dados
    public func wipeAllData() async {
        // Implementar limpeza completa
    }
}

// MARK: - Health Status
public struct HealthStatus: Sendable {
    public let modelLoaded: Bool
    public let modelName: String
    public let memoryStats: MemoryStats
    public let voiceState: VoiceEngine.VoiceState
    public let permissionsGranted: Int
    public let databaseAvailable: Bool
    
    public var isHealthy: Bool {
        databaseAvailable
    }
}

// MARK: - Agent Errors
public enum AgentError: Error, LocalizedError {
    case noModelLoaded
    case permissionDenied(String)
    case processingFailed(String)
    case databaseError(String)
    
    public var errorDescription: String? {
        switch self {
        case .noModelLoaded: return "Nenhum modelo de IA carregado. Vá em Ajustes > Modelo e baixe um modelo."
        case .permissionDenied(let p): return "Permissão negada: \(p). Vá em Ajustes > Permissões para liberar."
        case .processingFailed(let e): return "Erro ao processar: \(e)"
        case .databaseError(let e): return "Erro no banco de dados: \(e)"
        }
    }
}
