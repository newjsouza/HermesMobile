import Foundation

/// Motor de Consolidação — executa em background quando o iPhone está carregando/bloqueado
public actor ConsolidationEngine {
    public private(set) var lastRun: Date?
    public private(set) var isRunning = false
    
    public func run(episodicStore: EpisodicMemoryStore,
                    semanticStore: SemanticMemoryStore,
                    proceduralStore: ProceduralMemoryStore,
                    db: Connection?) async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        
        do {
            // 1. Limpar memórias episódicas antigas e de baixa importância
            try episodicStore.delete(olderThan: 90, db: db)
            
            // 2. Remover redundâncias (agenda futura)
            
            // 3. Atualizar timestamps de acesso
            lastRun = Date()
            
        } catch {
            print("Consolidation error: \(error)")
        }
    }
}

/// Motor de Reflexão — detecta padrões, decisões contraditórias, projetos parados
public actor ReflectionEngine {
    public private(set) var lastRun: Date?
    private var observations: [ReflectionObservation] = []
    
    public struct ReflectionObservation: Sendable {
        public let id: UUID
        public let type: ObservationType
        public let description: String
        public let timestamp: Date
        public let relevance: Float
        
        public enum ObservationType: String, Sendable {
            case pattern
            case contradiction
            case stalledProject
            case changedPriority
            case milestone
            case weeklySummary
        }
    }
    
    public func run(workingMemory: WorkingMemory,
                    episodicStore: EpisodicMemoryStore,
                    db: Connection?) async {
        
        let recentEntries = await episodicStore.recent(limit: 50, db: db)
        
        // Detectar projetos parados
        let projectEntries = recentEntries.filter { $0.type == .project }
        if projectEntries.count > 3 {
            let lastProject = projectEntries.first!
            if Date().timeIntervalSince(lastProject.timestamp) > 7 * 86400 {
                let obs = ReflectionObservation(
                    id: UUID(),
                    type: .stalledProject,
                    description: "Projeto '\(lastProject.content.prefix(50))' sem atualização há mais de 7 dias",
                    timestamp: Date(),
                    relevance: 0.7
                )
                observations.append(obs)
            }
        }
        
        // Limitar observações
        if observations.count > 100 {
            observations = Array(observations.suffix(50))
        }
        
        lastRun = Date()
    }
    
    public func getObservations(limit: Int = 5) -> [ReflectionObservation] {
        Array(observations.suffix(limit))
    }
}
