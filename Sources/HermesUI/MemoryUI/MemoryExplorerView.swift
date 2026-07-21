import SwiftUI
import HermesCore

// MARK: - Memory Explorer
struct MemoryExplorerView: View {
    @State private var searchText = ""
    @State private var memoryResults: [MemoryEntry] = []
    @State private var isSearching = false
    
    var body: some View {
        NavigationStack {
            VStack {
                if searchText.isEmpty {
                    MemoryOverview()
                } else {
                    List {
                        ForEach(memoryResults, id: \.id) { entry in
                            MemoryEntryRow(entry: entry)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .searchable(text: $searchText, prompt: "Pesquisar na memória...")
            .onSubmit(of: .search) {
                Task {
                    isSearching = true
                    memoryResults = await HermesAgent.shared.memory.search(searchText)
                    isSearching = false
                }
            }
            .navigationTitle("Memória")
            .overlay {
                if isSearching {
                    ProgressView()
                }
            }
        }
    }
}

// MARK: - Memory Overview
struct MemoryOverview: View {
    @State private var stats: MemoryStats?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Working Memory
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Working Memory", systemImage: "brain.head.profile")
                            .font(.headline)
                        
                        if let stats {
                            Text("\(stats.workingMemoryItems) itens ativos")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("Objetivos, projetos e pessoas relevantes no momento.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                // Episodic Memory
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Memória Episódica", systemImage: "clock.arrow.circlepath")
                            .font(.headline)
                        
                        if let stats {
                            Text("\(stats.episodicCount) registros")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("Conversas, eventos e experiências passadas.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                // Semantic Memory
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Memória Semântica", systemImage: "books.vertical")
                            .font(.headline)
                        
                        if let stats {
                            Text("\(stats.semanticCount) conceitos")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("Conhecimentos, definições e relações entre conceitos.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                // Consolidation
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Consolidação", systemImage: "arrow.triangle.2.circlepath")
                            .font(.headline)
                        
                        if let stats, let lastConsolidation = stats.lastConsolidation {
                            Text("Última: \(lastConsolidation, style: .relative)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            Text("Nunca consolidado")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Button("Consolidar Agora") {
                            Task {
                                await HermesAgent.shared.memory.consolidate()
                                stats = await HermesAgent.shared.memory.getStats()
                            }
                        }
                        .buttonStyle(.bordered)
                        .tint(.cyan)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                // Buffer
                if let stats {
                    GroupBox {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Buffer de Conversa", systemImage: "bubble.left.and.bubble.right")
                                .font(.headline)
                            Text("\(stats.bufferSize) mensagens no buffer ativo")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            ProgressView(value: Float(stats.bufferSize) / 30.0)
                                .tint(.cyan)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding()
        }
        .onAppear {
            Task {
                stats = await HermesAgent.shared.memory.getStats()
            }
        }
    }
}

// MARK: - Memory Entry Row
struct MemoryEntryRow: View {
    let entry: MemoryEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.type.rawValue.capitalized)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(typeColor.opacity(0.2))
                    .clipShape(Capsule())
                
                Spacer()
                
                Text(entry.timestamp, style: .date)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Text(entry.summary)
                .font(.subheadline)
                .lineLimit(3)
            
            HStack {
                if entry.importance > 0.7 {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.caption)
                }
                Text("Importância: \(Int(entry.importance * 100))%")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
    
    private var typeColor: Color {
        switch entry.type {
        case .conversation: return .blue
        case .knowledge: return .green
        case .project: return .orange
        case .person: return .purple
        case .preference: return .pink
        case .decision: return .red
        case .experience: return .teal
        case .habit: return .yellow
        case .consolidated: return .gray
        case .reflection: return .indigo
        }
    }
}
