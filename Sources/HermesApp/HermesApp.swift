import SwiftUI
import HermesCore

@main
struct HermesApp: App {
    @StateObject private var appState = HermesAppState()
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    setupApp()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        Task { await appState.onActive() }
                    case .background:
                        Task { await appState.onBackground() }
                    default: break
                    }
                }
        }
    }
    
    private func setupApp() {
        Task {
            await appState.initialize()
        }
    }
}

// MARK: - App State
@MainActor
public class HermesAppState: ObservableObject {
    @Published var isInitialized = false
    @Published var runtimeState: HermesRuntime.State = .initializing
    @Published var currentConversationId: String?
    @Published var conversations: [ConversationSummary] = []
    @Published var showSettings = false
    @Published var showMemoryExplorer = false
    @Published var showDeveloperTools = false
    @Published var pendingPermission: SecurityManager.Permission?
    
    private let agent = HermesAgent.shared
    private var stateTask: Task<Void, Never>?
    
    deinit {
        stateTask?.cancel()
    }
    
    func initialize() async {
        // Observa mudanças de estado do runtime
        stateTask = Task { [weak self] in
            for await state in agent.runtime.stateStream {
                await MainActor.run {
                    self?.runtimeState = state
                }
            }
        }
        
        // Carrega conversas
        conversations = await agent.database.getConversations()
        isInitialized = true
        
        // Monitora permissões pendentes
        Task { [weak self] in
            while !Task.isCancelled {
                if let perm = await UIBridge.shared.hasPendingPermission() {
                    await MainActor.run { self?.pendingPermission = perm }
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }
    
    func onActive() async {
        // Restaura estado
    }
    
    func onBackground() async {
        // Se estiver carregando e em Wi-Fi, consolida
        await agent.nightlyConsolidation()
    }
    
    func createNewConversation() async {
        let id = try? await agent.database.createConversation()
        currentConversationId = id
        conversations = await agent.database.getConversations()
    }
    
    func loadConversation(_ id: String) {
        currentConversationId = id
    }
}

// MARK: - Content View
struct ContentView: View {
    @EnvironmentObject private var appState: HermesAppState
    
    var body: some View {
        ZStack {
            if !appState.isInitialized {
                SplashView()
            } else {
                MainTabView()
            }
            
            // Permission Dialog
            if let permission = appState.pendingPermission {
                PermissionDialogView(permission: permission)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Main Tab View
struct MainTabView: View {
    @EnvironmentObject private var appState: HermesAppState
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            ChatListView()
                .tabItem {
                    Label("Conversas", systemImage: "message.fill")
                }
                .tag(0)
            
            ChatView()
                .tabItem {
                    Label("Chat", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(1)
            
            MemoryExplorerView()
                .tabItem {
                    Label("Memória", systemImage: "brain.fill")
                }
                .tag(2)
            
            SettingsView()
                .tabItem {
                    Label("Ajustes", systemImage: "gear")
                }
                .tag(3)
        }
        .tint(.cyan)
    }
}

// MARK: - Splash View
struct SplashView: View {
    @State private var opacity: Double = 0
    @State private var scale: CGFloat = 0.8
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "person.fill")
                .font(.system(size: 80))
                .foregroundStyle(
                    LinearGradient(colors: [.cyan, .blue, .purple],
                                 startPoint: .topLeading,
                                 endPoint: .bottomTrailing)
                )
            
            Text("Hermes")
                .font(.system(size: 48, weight: .heavy, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [.cyan, .blue],
                                 startPoint: .leading,
                                 endPoint: .trailing)
                )
            
            Text("Seu Agente Pessoal de IA")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            ProgressView()
                .tint(.cyan)
                .padding(.top)
        }
        .opacity(opacity)
        .scaleEffect(scale)
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) {
                opacity = 1
                scale = 1
            }
        }
    }
}
