import SwiftUI
import HermesCore

// MARK: - Developer Tools
struct DeveloperView: View {
    @EnvironmentObject private var appState: HermesAppState
    @State private var logs: [String] = []
    @State private var showLogs = false
    
    var body: some View {
        List {
            Section {
                NavigationLink {
                    AgentInspectorView()
                } label: {
                    Label("Inspetor do Agente", systemImage: "eye")
                }
                
                NavigationLink {
                    RuntimeConsoleView()
                } label: {
                    Label("Console do Runtime", systemImage: "terminal")
                }
                
                NavigationLink {
                    ToolTesterView()
                } label: {
                    Label("Teste de Ferramentas", systemImage: "wrench.adjustable")
                }
            } header: {
                Label("Ferramentas", systemImage: "hammer")
            }
            
            Section {
                HStack {
                    Label("Modo Debug", systemImage: "ladybug")
                    Spacer()
                    Toggle("", isOn: .constant(false))
                        .tint(.cyan)
                }
                
                HStack {
                    Label("Log de Memória", systemImage: "brain")
                    Spacer()
                    Toggle("", isOn: .constant(true))
                        .tint(.cyan)
                }
                
                HStack {
                    Label("Streaming de Resposta", systemImage: "antenna.radiowaves.left.and.right")
                    Spacer()
                    Toggle("", isOn: .constant(true))
                        .tint(.cyan)
                }
            } header: {
                Label("Configurações de Dev", systemImage: "gearshape")
            }
            
            Section {
                Button {
                    Task {
                        await HermesAgent.shared.memory.consolidate()
                    }
                } label: {
                    Label("Forçar Consolidação", systemImage: "arrow.triangle.2.circlepath")
                }
                
                Button {
                    Task {
                        try? await HermesAgent.shared.inference.loadModel(
                            InferenceEngine.ModelConfig.available[0]
                        )
                    }
                } label: {
                    Label("Recarregar Modelo", systemImage: "arrow.counterclockwise")
                }
                
                Button(role: .destructive) {
                    Task {
                        // Clear all memory
                    }
                } label: {
                    Label("Limpar Toda Memória", systemImage: "trash")
                }
            } header: {
                Label("Ações", systemImage: "bolt")
            }
        }
        .navigationTitle("Desenvolvedor")
    }
}

// MARK: - Agent Inspector
struct AgentInspectorView: View {
    @State private var state: HermesRuntime.State = .idle
    @State private var memoryStats: MemoryStats?
    @State private var tools: [String: String] = [:]
    
    var body: some View {
        List {
            Section("Runtime") {
                Text("Estado: \(state.description)")
                Text("Modelo: \(HermesAgent.shared.inference.loadedModel?.name ?? "Nenhum")")
            }
            
            Section("Memória") {
                if let stats = memoryStats {
                    Text("Buffer: \(stats.bufferSize)")
                    Text("Episódica: \(stats.episodicCount)")
                    Text("Semântica: \(stats.semanticCount)")
                }
            }
            
            Section("Ferramentas (\(tools.count))") {
                ForEach(Array(tools.keys.sorted()), id: \.self) { key in
                    VStack(alignment: .leading) {
                        Text(key).font(.headline)
                        Text(tools[key] ?? "").font(.caption).foregroundColor(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Inspetor")
        .onAppear {
            Task {
                state = await HermesAgent.shared.runtime.state
                memoryStats = await HermesAgent.shared.memory.getStats()
                tools = await HermesAgent.shared.tools.getAllTools()
            }
        }
    }
}

// MARK: - Runtime Console
struct RuntimeConsoleView: View {
    @State private var consoleLines: [ConsoleLine] = [
        ConsoleLine(text: "[HermesRuntime] Inicializado", type: .info),
        ConsoleLine(text: "[MemoryManager] SQLite conectado", type: .info),
        ConsoleLine(text: "[ToolRegistry] 18 ferramentas registradas", type: .info),
    ]
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(consoleLines) { line in
                        HStack {
                            Circle()
                                .frame(width: 6, height: 6)
                                .foregroundColor(line.type.color)
                            Text(line.text)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.primary)
                        }
                    }
                }
                .padding()
            }
            .background(Color.black.opacity(0.05))
            .navigationTitle("Console")
        }
    }
    
    struct ConsoleLine: Identifiable {
        let id = UUID()
        let text: String
        let type: LineType
        
        enum LineType {
            case info, warning, error, debug
            
            var color: Color {
                switch self {
                case .info: return .cyan
                case .warning: return .orange
                case .error: return .red
                case .debug: return .gray
                }
            }
        }
    }
}

// MARK: - Tool Tester
struct ToolTesterView: View {
    @State private var selectedTool = "memory_search"
    @State private var paramInput = ""
    @State private var result = ""
    
    var body: some View {
        VStack(spacing: 16) {
            Picker("Ferramenta", selection: $selectedTool) {
                Text("memory_search").tag("memory_search")
                Text("web_search").tag("web_search")
                Text("translate").tag("translate")
                Text("summarize").tag("summarize")
            }
            .pickerStyle(.menu)
            
            TextField("Parâmetros (JSON)", text: $paramInput)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
            
            Button("Executar") {
                Task {
                    guard let tool = await HermesAgent.shared.tools.getTool(named: selectedTool) else {
                        result = "Ferramenta não encontrada"
                        return
                    }
                    let taskResult = await tool.execute(params: ["query": paramInput])
                    result = "Sucesso: \(taskResult.success)\nDados: \(taskResult.data ?? [:])"
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            
            ScrollView {
                Text(result)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .navigationTitle("Teste de Ferramentas")
    }
}

// MARK: - Diagnostics
struct DiagnosticsView: View {
    @State private var status: HealthStatus?
    
    var body: some View {
        List {
            if let status {
                Section("Status") {
                    HStack {
                        Text("Saudável")
                        Spacer()
                        Image(systemName: status.isHealthy ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(status.isHealthy ? .green : .red)
                    }
                    StatRow(icon: "cpu", label: "Modelo", value: status.modelName)
                    StatRow(icon: "brain", label: "Permissões", value: "\(status.permissionsGranted)")
                    StatRow(icon: "internaldrive", label: "Banco de Dados",
                           value: status.databaseAvailable ? "OK" : "ERRO")
                }
            }
        }
        .navigationTitle("Diagnósticos")
        .onAppear {
            Task {
                status = await HermesAgent.shared.healthCheck()
            }
        }
    }
}
