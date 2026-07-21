import SwiftUI
import HermesCore

// MARK: - Settings View
struct SettingsView: View {
    @EnvironmentObject private var appState: HermesAppState
    @State private var healthStatus: HealthStatus?
    
    var body: some View {
        NavigationStack {
            List {
                // System Status
                Section {
                    HStack {
                        Label("Estado", systemImage: "circle.fill")
                            .foregroundColor(healthStatus?.isHealthy == true ? .green : .red)
                        Spacer()
                        Text(appState.runtimeState.description)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Label("Sistema", systemImage: "server.rack")
                }
                
                // Model Section
                Section {
                    NavigationLink {
                        ModelSettingsView()
                    } label: {
                        HStack {
                            Label("Modelo de IA", systemImage: "cpu")
                            Spacer()
                            Text(healthStatus?.modelName ?? "Nenhum")
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Label("Modelo", systemImage: "brain")
                }
                
                // Memory Section
                Section {
                    if let stats = healthStatus?.memoryStats {
                        StatRow(icon: "bubble.left.and.bubble.right", label: "Buffer de Conversa",
                               value: "\(stats.bufferSize)")
                        StatRow(icon: "tray.full", label: "Memórias Episódicas",
                               value: "\(stats.episodicCount)")
                        StatRow(icon: "books.vertical", label: "Memórias Semânticas",
                               value: "\(stats.semanticCount)")
                        StatRow(icon: "brain", label: "Working Memory",
                               value: "\(stats.workingMemoryItems) itens")
                    }
                    
                    Button {
                        Task {
                            await HermesAgent.shared.memory.consolidate()
                            healthStatus = await HermesAgent.shared.healthCheck()
                        }
                    } label: {
                        Label("Consolidar Memória", systemImage: "arrow.triangle.2.circlepath")
                    }
                } header: {
                    Label("Memória", systemImage: "square.stack.3d.up.fill")
                }
                
                // Permissions Section
                Section {
                    ForEach(SecurityManager.Permission.allCases, id: \.self) { perm in
                        if perm != .none {
                            PermissionRow(permission: perm)
                        }
                    }
                } header: {
                    Label("Permissões", systemImage: "hand.raised.fill")
                }
                
                // Developer Section
                Section {
                    NavigationLink {
                        DeveloperView()
                    } label: {
                        Label("Ferramentas de Desenvolvedor", systemImage: "hammer.fill")
                    }
                    
                    NavigationLink {
                        DiagnosticsView()
                    } label: {
                        Label("Diagnósticos", systemImage: "stethoscope")
                    }
                } header: {
                    Label("Desenvolvedor", systemImage: "gearshape.2")
                }
                
                // Data Section
                Section {
                    Button(role: .destructive) {
                        // Exportar dados
                    } label: {
                        Label("Exportar meus dados", systemImage: "square.and.arrow.down")
                    }
                    
                    Button(role: .destructive) {
                        // Limpar tudo
                    } label: {
                        Label("Limpar todos os dados", systemImage: "trash")
                    }
                } header: {
                    Label("Dados", systemImage: "doc.text.magnifyingglass")
                }
            }
            .navigationTitle("Ajustes")
            .onAppear {
                Task {
                    healthStatus = await HermesAgent.shared.healthCheck()
                }
            }
        }
    }
}

// MARK: - Model Settings
struct ModelSettingsView: View {
    @State private var installedModels: [InferenceEngine.ModelConfig] = []
    
    var body: some View {
        List {
            ForEach(InferenceEngine.ModelConfig.available, id: \.id) { model in
                Button {
                    Task {
                        try? await HermesAgent.shared.loadModel(model)
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.name)
                                .font(.headline)
                            Text(model.description)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("Contexto: \(model.contextWindow) tokens")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "icloud.and.arrow.down")
                            .foregroundColor(.cyan)
                    }
                }
            }
        }
        .navigationTitle("Modelos de IA")
    }
}

// MARK: - Permission Row
struct PermissionRow: View {
    let permission: SecurityManager.Permission
    
    @State private var isGranted = false
    
    var body: some View {
        HStack {
            Label(permission.rawValue, systemImage: permissionIcon)
                .foregroundColor(isGranted ? .primary : .secondary)
            
            Spacer()
            
            if permission.requiresHardwareAccess {
                Toggle("", isOn: $isGranted)
                    .tint(.cyan)
                    .onChange(of: isGranted) { _, newValue in
                        Task {
                            if newValue {
                                _ = await SecurityManager.shared.requestPermission(permission)
                            } else {
                                SecurityManager.shared.revokePermission(permission)
                            }
                        }
                    }
            } else {
                Image(systemName: isGranted ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isGranted ? .green : .secondary)
            }
        }
        .onAppear {
            isGranted = Task {
                await SecurityManager.shared.checkPermission(for: permission)
            }.result
        }
    }
    
    private var permissionIcon: String {
        switch permission {
        case .none: return "square"
        case .memory: return "brain"
        case .network: return "wifi"
        case .microphone: return "mic"
        case .camera: return "camera"
        case .photos: return "photo"
        case .files: return "folder"
        case .location: return "location"
        case .contacts: return "person.crop.circle"
        case .calendar: return "calendar"
        case .reminders: return "bell"
        case .email: return "envelope"
        case .health: return "heart"
        case .notifications: return "bell.badge"
        case .music: return "music.note"
        }
    }
}

// MARK: - Permission Dialog
struct PermissionDialogView: View {
    let permission: SecurityManager.Permission
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                Image(systemName: permissionIcon(for: permission))
                    .font(.system(size: 48))
                    .foregroundColor(.cyan)
                
                Text("Permitir acesso?")
                    .font(.title2).bold()
                
                Text("O Hermes precisa de acesso ao \(permission.rawValue.lowercased()) para esta ação.")
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 16) {
                    Button("Negar") {
                        Task { await UIBridge.shared.respondToPermission(granted: false) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    
                    Button("Permitir") {
                        Task { await UIBridge.shared.respondToPermission(granted: true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                }
            }
            .padding(24)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(40)
        }
    }
    
    private func permissionIcon(for perm: SecurityManager.Permission) -> String {
        switch perm {
        case .microphone: return "mic.fill"
        case .camera: return "camera.fill"
        case .photos: return "photo.fill"
        case .location: return "location.fill"
        case .contacts: return "person.crop.circle.fill"
        case .calendar: return "calendar.badge.plus"
        case .reminders: return "bell.badge.fill"
        case .network: return "wifi"
        default: return "questionmark"
        }
    }
}

// MARK: - Stat Row
struct StatRow: View {
    let icon: String
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Label(label, systemImage: icon)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
                .monospacedDigit()
        }
    }
}
