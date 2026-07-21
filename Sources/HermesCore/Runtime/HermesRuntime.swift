import Foundation
import AsyncAlgorithms

// MARK: - Hermes Runtime
/// O Runtime é o ciclo de vida central do Hermes Mobile.
/// Gerencia estados, tarefas e o fluxo de mensagens entre módulos.
public actor HermesRuntime {
    public static let shared = HermesRuntime()
    
    public enum State: Equatable {
        case initializing
        case loadingModel(progress: Double)
        case ready
        case listening
        case thinking
        case executingTool(tool: String)
        case generating
        case speaking
        case idle
        case error(HermesError)
        
        public var description: String {
            switch self {
            case .initializing: return "Inicializando..."
            case .loadingModel(let p): return "Carregando modelo (\(Int(p * 100))%)"
            case .ready: return "Pronto"
            case .listening: return "Ouvindo..."
            case .thinking: return "Pensando..."
            case .executingTool(let t): return "Executando \(t)..."
            case .generating: return "Gerando resposta..."
            case .speaking: return "Falando..."
            case .idle: return "Ocioso"
            case .error(let e): return "Erro: \(e.localizedDescription)"
            }
        }
    }
    
    @Published public private(set) var state: State = .initializing
    public let stateStream: AsyncChannel<State> = AsyncChannel()
    
    private let conversationManager = ConversationManager()
    private let planner = Planner()
    private let memoryManager = MemoryManager.shared
    private let inferenceEngine = InferenceEngine.shared
    private let toolRegistry = ToolRegistry.shared
    private let securityManager = SecurityManager.shared
    
    private var tasks: [UUID: Task<Void, Never>] = [:]
    
    private init() {
        Task { await initialize() }
    }
    
    private func initialize() async {
        state = .initializing
        await stateStream.send(state)
        
        do {
            try await memoryManager.initialize()
            state = .ready
            await stateStream.send(state)
        } catch {
            state = .error(.initializationFailed(error.localizedDescription))
            await stateStream.send(state)
        }
    }
    
    /// Processa uma mensagem de texto do usuário
    public func processMessage(_ text: String, attachments: [Attachment] = []) async -> AsyncStream<String> {
        state = .thinking
        await stateStream.send(state)
        
        return AsyncStream { continuation in
            Task {
                // 1. Conversation Manager normaliza e expande
                let intent = await conversationManager.processInput(text, attachments: attachments)
                
                // 2. Planner cria plano de execução
                let plan = await planner.createPlan(for: intent)
                state = .executingTool(tool: plan.tasks.first?.tool ?? "analyzing")
                await stateStream.send(state)
                
                // 3. Executa tarefas do plano
                for task in plan.tasks {
                    let result = await executeTask(task)
                    plan.addResult(result)
                }
                
                // 4. Inference Engine gera resposta
                state = .generating
                await stateStream.send(state)
                
                let response = try? await inferenceEngine.generateResponse(
                    context: intent,
                    plan: plan,
                    memory: await memoryManager.getRelevantContext(for: text)
                )
                
                // 5. Armazena na memória
                if let response {
                    let entry = MemoryEntry(
                        id: UUID(),
                        type: .conversation,
                        content: text,
                        response: response,
                        timestamp: Date(),
                        importance: calculateImportance(text, response)
                    )
                    await memoryManager.store(entry)
                }
                
                // 6. Entrega resposta em streaming
                if let response {
                    for chunk in response {
                        continuation.yield(String(chunk))
                    }
                } else {
                    continuation.yield("Desculpe, não consegui processar sua solicitação.")
                }
                
                state = .idle
                await stateStream.send(state)
                continuation.finish()
            }
        }
    }
    
    private func executeTask(_ task: PlanTask) async -> TaskResult {
        guard let tool = toolRegistry.getTool(named: task.tool) else {
            return .failure(error: "Ferramenta '\(task.tool)' não encontrada")
        }
        
        // Verifica permissões
        guard await securityManager.checkPermission(for: tool.requiredPermission) else {
            return .failure(error: "Permissão negada para: \(task.tool)")
        }
        
        state = .executingTool(tool: task.tool)
        await stateStream.send(state)
        
        return await tool.execute(params: task.parameters)
    }
    
    private func calculateImportance(_ input: String, _ response: String) -> Float {
        let length = input.count + response.count
        let hasKeywords = ["projeto", "importante", "urgente", "lembrar", "decisão",
                          "objetivo", "meta", "compromisso", "preferência"].contains { input.contains($0) }
        let base = min(Float(length) / 1000.0, 1.0)
        return hasKeywords ? min(base + 0.3, 1.0) : base
    }
}

// MARK: - Supporting Types
public struct Attachment: Codable, Sendable {
    public let id: UUID
    public let type: AttachmentType
    public let url: URL?
    public let data: Data?
    
    public init(id: UUID = UUID(), type: AttachmentType, url: URL? = nil, data: Data? = nil) {
        self.id = id
        self.type = type
        self.url = url
        self.data = data
    }
}

public enum AttachmentType: String, Codable, Sendable {
    case image, video, audio, document, pdf, location, contact
}

public enum HermesError: Error, LocalizedError, Sendable {
    case initializationFailed(String)
    case modelNotFound(String)
    case permissionDenied(String)
    case executionFailed(String)
    case memoryFull
    
    public var errorDescription: String? {
        switch self {
        case .initializationFailed(let d): return "Falha na inicialização: \(d)"
        case .modelNotFound(let m): return "Modelo não encontrado: \(m)"
        case .permissionDenied(let p): return "Permissão negada: \(p)"
        case .executionFailed(let e): return "Erro de execução: \(e)"
        case .memoryFull: return "Memória cheia. Execute consolidação."
        }
    }
}

public struct TaskResult: Sendable {
    public let success: Bool
    public let data: [String: Any]?
    public let error: String?
    
    public static func success(data: [String: Any]? = nil) -> TaskResult {
        TaskResult(success: true, data: data, error: nil)
    }
    
    public static func failure(error: String) -> TaskResult {
        TaskResult(success: false, data: nil, error: error)
    }
}
