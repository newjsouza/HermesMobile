import SwiftUI
import HermesCore

// MARK: - Chat List
struct ChatListView: View {
    @EnvironmentObject private var appState: HermesAppState
    @State private var searchText = ""
    
    var body: some View {
        NavigationStack {
            List {
                if filteredConversations.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary.opacity(0.5))
                        Text("Nenhuma conversa ainda")
                            .foregroundColor(.secondary)
                        Text("Toque no + para começar")
                            .font(.caption)
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                    .listRowBackground(Color.clear)
                }
                
                ForEach(filteredConversations) { conv in
                    Button {
                        appState.loadConversation(conv.id)
                    } label: {
                        ConversationRow(conversation: conv)
                    }
                    .listRowBackground(Color(.systemGray6).opacity(0.5))
                }
                .onDelete(perform: deleteConversations)
            }
            .searchable(text: $searchText, prompt: "Pesquisar conversas...")
            .navigationTitle("Conversas")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await appState.createNewConversation() }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .refreshable {
                Task {
                    appState.conversations = await HermesAgent.shared.database.getConversations()
                }
            }
        }
    }
    
    private var filteredConversations: [ConversationSummary] {
        if searchText.isEmpty { return appState.conversations }
        return appState.conversations.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }
    
    private func deleteConversations(at offsets: IndexSet) {
        Task {
            for index in offsets {
                let conv = filteredConversations[index]
                try? await HermesAgent.shared.database.deleteConversation(id: conv.id)
            }
            appState.conversations = await HermesAgent.shared.database.getConversations()
        }
    }
}

struct ConversationRow: View {
    let conversation: ConversationSummary
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(conversation.title)
                .font(.headline)
                .lineLimit(1)
            
            HStack(spacing: 8) {
                Text(conversation.updatedAt, style: .relative)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("•")
                    .foregroundColor(.secondary)
                
                Text("\(conversation.messageCount) mensagens")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Chat View
struct ChatView: View {
    @EnvironmentObject private var appState: HermesAppState
    @State private var messages: [ChatMessage] = []
    @State private var inputText = ""
    @State private var isProcessing = false
    @State private var showAttachmentPicker = false
    @FocusState private var isInputFocused: Bool
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Status Bar
                HStack {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(appState.runtimeState.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color(.systemGray6).opacity(0.3))
                
                // Messages
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if messages.isEmpty && !isProcessing {
                                WelcomeView()
                            }
                            
                            ForEach(messages) { msg in
                                MessageBubble(message: msg)
                                    .id(msg.id)
                            }
                            
                            if isProcessing {
                                TypingIndicator()
                                    .id("typing")
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _, _ in
                        withAnimation {
                            proxy.scrollTo("typing", anchor: .bottom)
                        }
                    }
                }
                
                // Input Bar
                VStack(spacing: 0) {
                    Divider()
                    HStack(spacing: 12) {
                        Button {
                            showAttachmentPicker = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.cyan)
                        }
                        
                        TextField("Digite sua mensagem...", text: $inputText)
                            .textFieldStyle(.plain)
                            .focused($isInputFocused)
                            .disabled(isProcessing)
                        
                        Button {
                            Task { await sendMessage() }
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(inputText.isEmpty ? .gray : .cyan)
                        }
                        .disabled(inputText.isEmpty || isProcessing)
                        
                        Button {
                            Task { await startVoice() }
                        } label: {
                            Image(systemName: "waveform")
                                .font(.title2)
                                .foregroundColor(.cyan)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                }
            }
            .navigationTitle("Hermes")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAttachmentPicker) {
                AttachmentPickerView { attachments in
                    Task { await sendMessage(attachments: attachments) }
                }
            }
        }
    }
    
    private var statusColor: Color {
        switch appState.runtimeState {
        case .idle, .ready: return .green
        case .thinking, .generating: return .orange
        case .listening, .speaking: return .blue
        case .executingTool: return .purple
        case .loadingModel: return .yellow
        case .initializing: return .gray
        case .error: return .red
        }
    }
    
    private func sendMessage(attachments: [Attachment] = []) async {
        guard !inputText.isEmpty || !attachments.isEmpty else { return }
        
        let text = inputText
        inputText = ""
        isProcessing = true
        
        let userMsg = ChatMessage(id: UUID(), role: .user, content: text, timestamp: Date())
        messages.append(userMsg)
        
        do {
            let stream = await HermesAgent.shared.process(text, attachments: attachments)
            var responseText = ""
            let aiMsg = ChatMessage(id: UUID(), role: .assistant, content: "", timestamp: Date())
            messages.append(aiMsg)
            
            for await chunk in stream {
                responseText += chunk
                if let idx = messages.firstIndex(where: { $0.id == aiMsg.id }) {
                    messages[idx].content = responseText
                }
            }
        } catch {
            messages.append(ChatMessage(id: UUID(), role: .system, content: "Erro: \(error.localizedDescription)", timestamp: Date()))
        }
        
        isProcessing = false
    }
    
    private func startVoice() async {
        do {
            try await HermesAgent.shared.startVoiceConversation()
        } catch {
            messages.append(ChatMessage(id: UUID(), role: .system,
                                       content: "Não foi possível iniciar voz: \(error.localizedDescription)",
                                       timestamp: Date()))
        }
    }
}

// MARK: - Welcome View
struct WelcomeView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.fill")
                .font(.system(size: 60))
                .foregroundStyle(
                    LinearGradient(colors: [.cyan, .blue, .purple],
                                 startPoint: .topLeading,
                                 endPoint: .bottomTrailing)
                )
            
            Text("Olá, Johnathan.")
                .font(.title).bold()
            
            Text("Como posso ajudar hoje?")
                .foregroundColor(.secondary)
            
            VStack(spacing: 12) {
                SuggestionButton(icon: "calendar", text: "Agende um compromisso")
                SuggestionButton(icon: "brain", text: "O que você sabe sobre mim?")
                SuggestionButton(icon: "location", text: "Onde fica o restaurante?")
                SuggestionButton(icon: "doc.text", text: "Resuma minhas últimas conversas")
            }
            .padding(.top)
        }
        .padding()
    }
}

struct SuggestionButton: View {
    let icon: String
    let text: String
    
    var body: some View {
        Button {
            // Inserir texto no input
        } label: {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.cyan)
                Text(text)
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding()
            .background(Color(.systemGray6).opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Message Bubble
struct MessageBubble: View {
    let message: ChatMessage
    
    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 60) }
            
            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .padding(12)
                    .background(message.role == .user ? Color.cyan.opacity(0.2) :
                                  message.role == .system ? Color.red.opacity(0.1) :
                                  Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                
                Text(message.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            if message.role == .assistant || message.role == .system { Spacer(minLength: 60) }
        }
    }
}

// MARK: - Typing Indicator
struct TypingIndicator: View {
    @State private var animationOffset: CGFloat = 0
    
    var body: some View {
        HStack {
            HStack(spacing: 4) {
                ForEach(0..<3) { i in
                    Circle()
                        .frame(width: 8, height: 8)
                        .foregroundColor(.gray)
                        .offset(y: animationOffset)
                        .animation(
                            Animation.easeInOut(duration: 0.5)
                                .repeatForever()
                                .delay(Double(i) * 0.15),
                            value: animationOffset
                        )
                }
            }
            .padding(12)
            .background(Color(.systemGray5))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            
            Spacer()
        }
        .onAppear {
            animationOffset = -5
        }
    }
}

// MARK: - Attachment Picker
struct AttachmentPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: ([Attachment]) -> Void
    
    var body: some View {
        NavigationStack {
            List {
                AttachmentRow(icon: "camera.fill", title: "Câmera", color: .gray)
                AttachmentRow(icon: "photo.fill", title: "Fotos", color: .green)
                AttachmentRow(icon: "video.fill", title: "Vídeos", color: .red)
                AttachmentRow(icon: "doc.fill", title: "Documentos", color: .blue)
                AttachmentRow(icon: "waveform", title: "Áudio", color: .orange)
                AttachmentRow(icon: "location.fill", title: "Localização", color: .purple)
                AttachmentRow(icon: "person.crop.circle", title: "Contato", color: .yellow)
            }
            .navigationTitle("Anexar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
    }
}

struct AttachmentRow: View {
    let icon: String
    let title: String
    let color: Color
    
    var body: some View {
        Button {
            // Implementação real abriria o seletor nativo
        } label: {
            Label(title, systemImage: icon)
                .foregroundColor(color)
        }
    }
}

// MARK: - Chat Message Model
public struct ChatMessage: Identifiable, Sendable {
    public let id: UUID
    public let role: MessageRole
    public var content: String
    public let timestamp: Date
    
    public init(id: UUID, role: MessageRole, content: String, timestamp: Date) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
    }
}

public enum MessageRole: String, Sendable {
    case user
    case assistant
    case system
}
