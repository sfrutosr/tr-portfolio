import Foundation
import UserNotifications

/// Gestor 100 % local de notificaciones nativas de macOS (`UserNotifications`).
/// Protegido de forma segura cuando se ejecuta sin bundle `.app` (ej. `swift run`) para evitar excepciones de `UNUserNotificationCenter`.
@MainActor
final class LocalNotificationService {
    static let shared = LocalNotificationService()

    private init() {}

    /// `UNUserNotificationCenter` solo está disponible cuando el proceso corre dentro de un bundle `.app` válido.
    var isAvailableInCurrentProcess: Bool {
        guard let bid = Bundle.main.bundleIdentifier, !bid.isEmpty else { return false }
        return Bundle.main.bundleURL.pathExtension == "app"
    }

    /// Solicita permiso al usuario la primera vez que activa una alerta local.
    func requestAuthorizationIfNeeded() async -> Bool {
        guard isAvailableInCurrentProcess else { return false }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    /// Envía una notificación local discreta si el usuario ha concedido permiso.
    func post(identifier: String, title: String, subtitle: String? = nil, body: String) async {
        guard isAvailableInCurrentProcess else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = title
        if let subtitle, !subtitle.isEmpty {
            content.subtitle = subtitle
        }
        content.body = body
        content.sound = .default

        let req = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await center.add(req)
    }
}
