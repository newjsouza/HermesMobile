import Foundation

/// Sistema de Segurança e Permissões — cada ferramenta solicita permissão individual
public actor SecurityManager {
    public static let shared = SecurityManager()
    
    public enum Permission: String, Sendable, CaseIterable {
        case none = "Nenhuma"
        case memory = "Memória"
        case network = "Internet"
        case microphone = "Microfone"
        case camera = "Câmera"
        case photos = "Fotos"
        case files = "Arquivos"
        case location = "Localização"
        case contacts = "Contatos"
        case calendar = "Calendário"
        case reminders = "Lembretes"
        case email = "Email"
        case health = "Saúde"
        case notifications = "Notificações"
        case music = "Música"
        
        public var requiresHardwareAccess: Bool {
            switch self {
            case .microphone, .camera, .location, .photos: return true
            default: return false
            }
        }
        
        public var systemPermission: String {
            switch self {
            case .microphone: return "microfone"
            case .camera: return "câmera"
            case .photos: return "fotos"
            case .location: return "localização"
            case .contacts: return "contatos"
            case .calendar: return "calendário"
            case .reminders: return "lembretes"
            case .network: return "rede"
            default: return ""
            }
        }
    }
    
    public struct PermissionStatus: Sendable {
        public let permission: Permission
        public let granted: Bool
        public let isSystemPermission: Bool
        public let grantDate: Date?
    }
    
    @Published public private(set) var grantedPermissions: Set<Permission> = [.memory, .none]
    @Published public private(set) var permissionHistory: [PermissionEvent] = []
    
    private var pendingRequests: [Permission: CheckedContinuation<Bool, Never>] = [:]
    
    private init() {}
    
    /// Verifica se uma permissão está concedida
    public func checkPermission(for permission: Permission) async -> Bool {
        if permission == .none { return true }
        
        if grantedPermissions.contains(permission) { return true }
        
        // Solicita permissão ao usuário
        return await requestPermission(permission)
    }
    
    /// Solicita uma permissão
    public func requestPermission(_ permission: Permission) async -> Bool {
        let uiBridge = await UIBridge.shared
        let granted = await uiBridge.requestPermission(permission)
        
        if granted {
            grantedPermissions.insert(permission)
            let event = PermissionEvent(
                permission: permission,
                granted: true,
                timestamp: Date()
            )
            permissionHistory.append(event)
        }
        
        return granted
    }
    
    /// Revoga uma permissão
    public func revokePermission(_ permission: Permission) {
        grantedPermissions.remove(permission)
        let event = PermissionEvent(
            permission: permission,
            granted: false,
            timestamp: Date()
        )
        permissionHistory.append(event)
    }
    
    /// Auto-revoga permissões não usadas por mais de N dias
    public func autoRevoke(days: Int = 30) {
        let cutoff = Date().addingTimeInterval(-TimeInterval(days * 86400))
        for event in permissionHistory where event.timestamp < cutoff {
            if event.granted {
                grantedPermissions.remove(event.permission)
            }
        }
    }
    
    /// Estado completo de permissões
    public func getStatus() -> [PermissionStatus] {
        Permission.allCases.map { permission in
            PermissionStatus(
                permission: permission,
                granted: grantedPermissions.contains(permission),
                isSystemPermission: permission.requiresHardwareAccess,
                grantDate: permissionHistory.last(where: { $0.permission == permission && $0.granted })?.timestamp
            )
        }
    }
}

// MARK: - Supporting Types
public struct PermissionEvent: Sendable, Identifiable {
    public let id = UUID()
    public let permission: SecurityManager.Permission
    public let granted: Bool
    public let timestamp: Date
}

/// Bridge entre o módulo de segurança e a UI para mostrar diálogos de permissão
public actor UIBridge {
    public static let shared = UIBridge()
    
    private var permissionCallbacks: [SecurityManager.Permission: (Bool) -> Void] = [:]
    
    public func requestPermission(_ permission: SecurityManager.Permission) async -> Bool {
        await withCheckedContinuation { continuation in
            permissionCallbacks[permission] = { granted in
                continuation.resume(returning: granted)
            }
            // A UI observe esta variável e chama o callback
            pendingPermission = permission
        }
    }
    
    @MainActor @Published public var pendingPermission: SecurityManager.Permission?
    
    @MainActor public func respondToPermission(granted: Bool) {
        guard let permission = pendingPermission else { return }
        pendingPermission = nil
        Task {
            await respond(permission: permission, granted: granted)
        }
    }
    
    private func respond(permission: SecurityManager.Permission, granted: Bool) {
        permissionCallbacks[permission]?(granted)
        permissionCallbacks.removeValue(forKey: permission)
    }
    
    public func hasPendingPermission() async -> SecurityManager.Permission? {
        pendingPermission
    }
}
