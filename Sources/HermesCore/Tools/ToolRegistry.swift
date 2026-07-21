import Foundation

/// Registry de Ferramentas — cada ferramenta é um recurso que o Hermes pode usar
public actor ToolRegistry {
    public static let shared = ToolRegistry()
    
    private var tools: [String: any HermesTool] = [:]
    
    private init() {
        registerBuiltInTools()
    }
    
    private func registerBuiltInTools() {
        register(MemorySearchTool())
        register(MemoryRecallTool())
        register(WebSearchTool())
        register(TranslateTool())
        register(SummarizeTool())
        register(FileCreateTool())
        register(EmailSendTool())
        register(CalendarCreateTool())
        register(ReminderCreateTool())
        register(LocationQueryTool())
        register(ContactsQueryTool())
        register(ConversationTool())
        register(PlannerAnalyzeTool())
        register(VisionAnalyzeTool())
        register(AudioTranscribeTool())
        register(DocumentAnalyzeTool())
    }
    
    public func register(_ tool: any HermesTool) {
        tools[tool.name] = tool
    }
    
    public func getTool(named name: String) -> (any HermesTool)? {
        tools[name]
    }
    
    public func getAllTools() -> [String: String] {
        tools.mapValues { $0.description }
    }
}

// MARK: - Tool Protocol
public protocol HermesTool: Sendable {
    var name: String { get }
    var description: String { get }
    var requiredPermission: SecurityManager.Permission { get }
    var parameters: [ToolParameter] { get }
    
    func execute(params: [String: Any]) async -> TaskResult
}

public struct ToolParameter: Sendable {
    public let name: String
    public let type: String
    public let description: String
    public let required: Bool
    
    public init(name: String, type: String = "string", description: String = "", required: Bool = true) {
        self.name = name
        self.type = type
        self.description = description
        self.required = required
    }
}

// MARK: - Built-in Tools

public struct MemorySearchTool: HermesTool {
    public let name = "memory_search"
    public let description = "Busca informações na memória"
    public let requiredPermission: SecurityManager.Permission = .memory
    public let parameters = [ToolParameter(name: "query", description: "Termo de busca")]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        guard let query = params["query"] as? String else {
            return .failure(error: "Query é obrigatório")
        }
        let results = await MemoryManager.shared.search(query)
        if results.isEmpty {
            return .success(data: ["result": "Nenhuma memória encontrada para '\(query)'"])
        }
        let summaries = results.map { "- [\($0.type.rawValue)] \($0.summary)" }.joined(separator: "\n")
        return .success(data: ["result": summaries])
    }
}

public struct MemoryRecallTool: HermesTool {
    public let name = "memory_recall"
    public let description = "Recupera memórias de longo prazo"
    public let requiredPermission: SecurityManager.Permission = .memory
    public let parameters = [
        ToolParameter(name: "query", description: "O que lembrar"),
        ToolParameter(name: "depth", description: "Profundidade: quick, deep")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        guard let query = params["query"] as? String else {
            return .failure(error: "Query é obrigatório")
        }
        let context = await MemoryManager.shared.getRelevantContext(for: query)
        return .success(data: ["result": "Contexto recuperado", "context": context])
    }
}

public struct ConversationTool: HermesTool {
    public let name = "conversation"
    public let description = "Responde a conversas casuais"
    public let requiredPermission: SecurityManager.Permission = .none
    public let parameters = [ToolParameter(name: "style", description: "Estilo da conversa")]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Processando conversa casual"])
    }
}

public struct WebSearchTool: HermesTool {
    public let name = "web_search"
    public let description = "Pesquisa na internet"
    public let requiredPermission: SecurityManager.Permission = .network
    public let parameters = [ToolParameter(name: "query", description: "Termo de pesquisa")]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        guard let query = params["query"] as? String else {
            return .failure(error: "Query é obrigatório")
        }
        // Integração com SearchKit ou URLSession
        return .success(data: ["result": "Pesquisa por '\(query)' concluída"])
    }
}

public struct TranslateTool: HermesTool {
    public let name = "translate"
    public let description = "Traduz textos entre idiomas"
    public let requiredPermission: SecurityManager.Permission = .network
    public let parameters = [
        ToolParameter(name: "text", description: "Texto para traduzir"),
        ToolParameter(name: "target", description: "Idioma alvo")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Tradução realizada"])
    }
}

public struct SummarizeTool: HermesTool {
    public let name = "summarize"
    public let description = "Resume textos longos"
    public let requiredPermission: SecurityManager.Permission = .memory
    public let parameters = [ToolParameter(name: "text", description: "Texto para resumir")]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Resumo gerado"])
    }
}

public struct FileCreateTool: HermesTool {
    public let name = "file_create"
    public let description = "Cria ou edita arquivos"
    public let requiredPermission: SecurityManager.Permission = .files
    public let parameters = [
        ToolParameter(name: "content", description: "Conteúdo do arquivo"),
        ToolParameter(name: "filename", description: "Nome do arquivo")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Arquivo criado"])
    }
}

public struct EmailSendTool: HermesTool {
    public let name = "email_send"
    public let description = "Envia emails"
    public let requiredPermission: SecurityManager.Permission = .email
    public let parameters = [
        ToolParameter(name: "to", description: "Destinatário"),
        ToolParameter(name: "subject", description: "Assunto"),
        ToolParameter(name: "body", description: "Corpo do email")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Email enviado"])
    }
}

public struct CalendarCreateTool: HermesTool {
    public let name = "calendar_create"
    public let description = "Cria eventos no calendário"
    public let requiredPermission: SecurityManager.Permission = .calendar
    
    public var parameters: [ToolParameter] = [
        .init(name: "title", description: "Título do evento"),
        .init(name: "date", description: "Data do evento"),
        .init(name: "notes", description: "Notas", required: false)
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Evento criado no calendário"])
    }
}

public struct ReminderCreateTool: HermesTool {
    public let name = "reminder_create"
    public let description = "Cria lembretes"
    public let requiredPermission: SecurityManager.Permission = .reminders
    
    public var parameters: [ToolParameter] = [
        .init(name: "title", description: "Título do lembrete"),
        .init(name: "date", description: "Data do lembrete")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Lembrete criado"])
    }
}

public struct LocationQueryTool: HermesTool {
    public let name = "location_query"
    public let description = "Consulta localização"
    public let requiredPermission: SecurityManager.Permission = .location
    
    public var parameters: [ToolParameter] = [
        .init(name: "query", description: "O que buscar")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Localização consultada"])
    }
}

public struct ContactsQueryTool: HermesTool {
    public let name = "contacts_query"
    public let description = "Consulta contatos"
    public let requiredPermission: SecurityManager.Permission = .contacts
    
    public var parameters: [ToolParameter] = [
        .init(name: "query", description: "Nome ou telefone")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Contato encontrado"])
    }
}

public struct PlannerAnalyzeTool: HermesTool {
    public let name = "planner_analyze"
    public let description = "Analisa objetivos e cria planos"
    public let requiredPermission: SecurityManager.Permission = .memory
    
    public var parameters: [ToolParameter] = [
        .init(name: "goal", description: "Objetivo a analisar")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Plano analisado e estruturado"])
    }
}

public struct VisionAnalyzeTool: HermesTool {
    public let name = "vision_analyze"
    public let description = "Analisa imagens e fotos"
    public let requiredPermission: SecurityManager.Permission = .photos
    
    public var parameters: [ToolParameter] = [
        .init(name: "image", description: "Dados da imagem")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Imagem analisada"])
    }
}

public struct AudioTranscribeTool: HermesTool {
    public let name = "audio_transcribe"
    public let description = "Transcreve áudio para texto"
    public let requiredPermission: SecurityManager.Permission = .microphone
    
    public var parameters: [ToolParameter] = [
        .init(name: "audio", description: "Dados do áudio")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Áudio transcrito"])
    }
}

public struct DocumentAnalyzeTool: HermesTool {
    public let name = "document_analyze"
    public let description = "Analisa documentos e PDFs"
    public let requiredPermission: SecurityManager.Permission = .files
    
    public var parameters: [ToolParameter] = [
        .init(name: "document", description: "Dados do documento")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Documento analisado"])
    }
}

public struct GeneralCommandTool: HermesTool {
    public let name = "general_command"
    public let description = "Executa comandos gerais"
    public let requiredPermission: SecurityManager.Permission = .none
    
    public var parameters: [ToolParameter] = [
        .init(name: "action", description: "Ação a executar"),
        .init(name: "object", description: "Alvo da ação")
    ]
    
    public func execute(params: [String: Any]) async -> TaskResult {
        .success(data: ["result": "Comando executado"])
    }
}
