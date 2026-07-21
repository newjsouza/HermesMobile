import Foundation
import MLX
import MLXLLM

/// Motor de Inferência Local — gerencia modelos LLM e executa inferência no dispositivo
public actor InferenceEngine {
    public static let shared = InferenceEngine()
    
    public enum ModelFamily: String, CaseIterable, Sendable {
        case qwen = "Qwen"
        case gemma = "Gemma"
        case phi = "Phi"
        case llama = "Llama"
        
        public var recommendedModels: [String] {
            switch self {
            case .qwen: return ["Qwen3-4B-Q4", "Qwen3-1.5B-Q4"]
            case .gemma: return ["Gemma3-4B-Q4", "Gemma3-2B-Q4"]
            case .phi: return ["Phi-4-mini-Q4", "Phi-3.5-mini-Q4"]
            case .llama: return ["Llama-3.2-3B-Q4", "Llama-3.2-1B-Q4"]
            }
        }
    }
    
    public struct ModelConfig: Sendable {
        public let id: String
        public let family: ModelFamily
        public let name: String
        public let path: String
        public let contextWindow: Int
        public let description: String
        
        public static let available: [ModelConfig] = [
            .init(id: "qwen3-4b", family: .qwen, name: "Qwen 3 4B Q4",
                  path: "mlx-community/Qwen3-4B-Q4_K_M", contextWindow: 32768,
                  description: "Excelente em português e raciocínio. Ideal para uso geral."),
            .init(id: "qwen3-1.5b", family: .qwen, name: "Qwen 3 1.5B Q4",
                  path: "mlx-community/Qwen3-1.5B-Q4_K_M", contextWindow: 32768,
                  description: "Leve e rápido. Bom para conversas casuais."),
            .init(id: "gemma3-4b", family: .gemma, name: "Gemma 3 4B Q4",
                  path: "mlx-community/Gemma-3-4B-Q4_K_M", contextWindow: 8192,
                  description: "Equilibrado entre performance e qualidade."),
            .init(id: "phi-4-mini", family: .phi, name: "Phi 4 Mini Q4",
                  path: "mlx-community/Phi-4-mini-Q4_K_M", contextWindow: 16384,
                  description: "Compacto e eficiente. Ideal para tarefas rápidas."),
        ]
    }
    
    @Published public private(set) var loadedModel: ModelConfig?
    @Published public private(set) var isLoading = false
    @Published public private(set) var loadingProgress: Float = 0
    
    private var modelContainer: ModelContainer?
    private var tokenizer: Tokenizer?
    
    private init() {}
    
    /// Carrega um modelo MLX
    public func loadModel(_ config: ModelConfig) async throws {
        isLoading = true
        loadingProgress = 0
        defer { isLoading = false }
        
        // MLX carrega o modelo do HF Hub ou cache local
        let (model, tokenizer) = try await LLM.load(
            config.path,
            progressHandler: { [weak self] progress in
                Task { @MainActor [weak self] in
                    self?.loadingProgress = Float(progress)
                }
            }
        )
        
        self.modelContainer = model
        self.tokenizer = tokenizer
        self.loadedModel = config
        loadingProgress = 1.0
    }
    
    /// Gera uma resposta em streaming
    public func generateResponse(context: ConversationManager.Intent,
                                  plan: Planner.Plan,
                                  memory: MemoryContext) async throws -> AsyncStream<String> {
        guard let modelContainer, let tokenizer else {
            throw HermesError.modelNotFound("Nenhum modelo carregado")
        }
        
        let prompt = buildPrompt(context: context, plan: plan, memory: memory)
        
        return AsyncStream { continuation in
            Task {
                let messages = [["role": "user", "content": prompt]]
                
                let result = try await modelContainer.generate(
                    messages: messages,
                    tokenizer: tokenizer,
                    maxTokens: 2048,
                    temperature: 0.7
                )
                
                for await token in result {
                    continuation.yield(token)
                }
                continuation.finish()
            }
        }
    }
    
    /// Processa uma query de embedding
    public func generateEmbedding(for text: String) async throws -> [Float] {
        guard let modelContainer else {
            throw HermesError.modelNotFound("Nenhum modelo carregado")
        }
        
        return try await modelContainer.embed(text: text)
    }
    
    // MARK: - Prompt Builder
    private func buildPrompt(context: ConversationManager.Intent,
                             plan: Planner.Plan,
                             memory: MemoryContext) -> String {
        var prompt = """
        Você é o Hermes — um assistente de IA pessoal que vive no iPhone de Johnathan.
        
        ## Personalidade
        - Responde em português brasileiro de forma natural e direta
        - É proativo e atento aos objetivos do usuário
        - Mantém tom de conversa, não de documentação
        - Quando relevante, usa o contexto da memória para enriquecer a resposta
        
        """
        
        // Working Memory
        if !memory.workingMemory.isEmpty {
            prompt += "\n## Contexto Atual\n"
            if let goal = memory.workingMemory.currentGoal {
                prompt += "Objetivo atual: \(goal)\n"
            }
            if !memory.workingMemory.activeProjects.isEmpty {
                prompt += "Projetos ativos: \(memory.workingMemory.activeProjects.joined(separator: ", "))\n"
            }
        }
        
        // Memória recente
        if !memory.recentConversations.isEmpty {
            prompt += "\n## Conversas Recentes\n"
            for conv in memory.recentConversations.suffix(3) {
                prompt += "- \(conv.prefix(200))\n"
            }
        }
        
        // Memória semântica
        if !memory.semanticMemory.isEmpty {
            prompt += "\n## Conhecimento Relevante\n"
            for mem in memory.semanticMemory.prefix(3) {
                prompt += "- \(mem.prefix(200))\n"
            }
        }
        
        // Plano de execução
        if !plan.tasks.isEmpty {
            prompt += "\n## Plano de Tarefas\n"
            for task in plan.tasks {
                prompt += "- [\(task.tool)] \(task.description)\n"
            }
        }
        
        // Mensagem do usuário
        prompt += "\n\n## Mensagem do Usuário\n\(context.normalizedText)\n"
        
        return prompt
    }
}

// MARK: - Model Container (placeholder para MLX)
// Nota: MLX Swift é a biblioteca da Apple para ML em Apple Silicon
// Os tipos reais são fornecidos pelo pacote mlx-swift
public struct ModelContainer {
    public let model: Any
    public let configuration: InferenceEngine.ModelConfig
    
    public func generate(messages: [[String: String]], tokenizer: Tokenizer,
                         maxTokens: Int, temperature: Float) async throws -> AsyncStream<String> {
        // Implementação real usaria MLXSwift.generate()
        // Placeholder para compilação
        AsyncStream { continuation in
            Task {
                continuation.yield("")
                continuation.finish()
            }
        }
    }
    
    public func embed(text: String) async throws -> [Float] {
        // Placeholder
        []
    }
}

public struct Tokenizer {
    public func encode(_ text: String) -> [Int] { [] }
    public func decode(_ tokens: [Int]) -> String { "" }
}
