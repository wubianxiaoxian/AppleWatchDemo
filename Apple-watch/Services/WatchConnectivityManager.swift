import Foundation
import WatchConnectivity
import Combine

/// Manages communication between iOS app and Apple Watch
/// Handles real-time messaging, background transfers, and data synchronization
@MainActor
class WatchConnectivityManager: NSObject, ObservableObject {
    // MARK: - Published Properties

    @Published var isReachable: Bool = false
    @Published var isSessionActivated: Bool = false
    @Published var receivedThrows: [ThrowingMotion] = []
    @Published var receivedSession: ThrowingSession?
    @Published var connectionError: String?

    // MARK: - Private Properties

    private var session: WCSession?
    private var pendingTransfers: [String: Any] = [:]

    // Message keys for communication protocol
    private enum MessageKey {
        static let type = "type"
        static let payload = "payload"
        static let timestamp = "timestamp"
    }

    private enum MessageType: String {
        case throwDetected = "throw_detected"
        case sessionStarted = "session_started"
        case sessionEnded = "session_ended"
        case syncRequest = "sync_request"
        case settingsUpdate = "settings_update"
    }

    // MARK: - Singleton

    static let shared = WatchConnectivityManager()

    private override init() {
        super.init()
        setupSession()
    }

    // MARK: - Setup

    private func setupSession() {
        guard WCSession.isSupported() else {
            connectionError = "WatchConnectivity is not supported on this device"
            return
        }

        session = WCSession.default
        session?.delegate = self
        session?.activate()
    }

    // MARK: - Public Methods

    /// Send a throw motion event to the paired device
    func sendThrow(_ throwMotion: ThrowingMotion) {
        guard let session = session, session.isReachable else {
            // If not reachable, queue for background transfer
            queueForBackgroundTransfer(throwMotion)
            return
        }

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(throwMotion)

            let message: [String: Any] = [
                MessageKey.type: MessageType.throwDetected.rawValue,
                MessageKey.payload: data,
                MessageKey.timestamp: Date().timeIntervalSince1970
            ]

            // Send real-time message with reply handler
            session.sendMessage(message, replyHandler: { reply in
                print("✅ Throw data sent successfully")
            }, errorHandler: { error in
                Task { @MainActor in
                    self.connectionError = "Failed to send throw: \(error.localizedDescription)"
                    // Fall back to background transfer
                    self.queueForBackgroundTransfer(throwMotion)
                }
            })
        } catch {
            connectionError = "Failed to encode throw data: \(error.localizedDescription)"
        }
    }

    /// Send a complete throwing session to the paired device
    func sendSession(_ session: ThrowingSession) {
        guard let wcSession = self.session else { return }

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(session)

            let userInfo: [String: Any] = [
                MessageKey.type: MessageType.sessionEnded.rawValue,
                MessageKey.payload: data,
                MessageKey.timestamp: Date().timeIntervalSince1970
            ]

            // Use background transfer for large session data
            wcSession.transferUserInfo(userInfo)
            print("📤 Session queued for transfer: \(session.totalThrows) throws")
        } catch {
            connectionError = "Failed to encode session: \(error.localizedDescription)"
        }
    }

    /// Request data sync from the paired device
    func requestSync() {
        guard let session = session, session.activationState == .activated else {
            connectionError = "Watch session not activated"
            return
        }

        let message: [String: Any] = [
            MessageKey.type: MessageType.syncRequest.rawValue,
            MessageKey.timestamp: Date().timeIntervalSince1970
        ]

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: { error in
                Task { @MainActor in
                    self.connectionError = "Sync request failed: \(error.localizedDescription)"
                }
            })
        } else {
            // Use application context for offline sync requests
            try? session.updateApplicationContext(message)
        }
    }

    /// Send settings update to the paired device
    func sendSettings(_ settings: [String: Any]) {
        guard let session = session else { return }

        let message: [String: Any] = [
            MessageKey.type: MessageType.settingsUpdate.rawValue,
            MessageKey.payload: settings,
            MessageKey.timestamp: Date().timeIntervalSince1970
        ]

        // Use application context for settings (always latest value)
        do {
            try session.updateApplicationContext(message)
            print("⚙️ Settings updated")
        } catch {
            connectionError = "Failed to update settings: \(error.localizedDescription)"
        }
    }

    // MARK: - Private Methods

    private func queueForBackgroundTransfer(_ throwMotion: ThrowingMotion) {
        guard let session = session else { return }

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(throwMotion)

            let userInfo: [String: Any] = [
                MessageKey.type: MessageType.throwDetected.rawValue,
                MessageKey.payload: data,
                MessageKey.timestamp: Date().timeIntervalSince1970
            ]

            session.transferUserInfo(userInfo)
            print("📦 Throw queued for background transfer")
        } catch {
            connectionError = "Failed to queue throw: \(error.localizedDescription)"
        }
    }

    private func handleReceivedMessage(_ message: [String: Any]) {
        guard let typeString = message[MessageKey.type] as? String,
              let messageType = MessageType(rawValue: typeString) else {
            print("⚠️ Unknown message type received")
            return
        }

        switch messageType {
        case .throwDetected:
            handleThrowReceived(message)
        case .sessionEnded:
            handleSessionReceived(message)
        case .syncRequest:
            handleSyncRequest()
        case .settingsUpdate:
            handleSettingsUpdate(message)
        default:
            break
        }
    }

    private func handleThrowReceived(_ message: [String: Any]) {
        guard let payloadData = message[MessageKey.payload] as? Data else { return }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let throwMotion = try decoder.decode(ThrowingMotion.self, from: payloadData)
            receivedThrows.append(throwMotion)
            print("📥 Received throw: \(throwMotion.handedness.displayName)")
        } catch {
            connectionError = "Failed to decode throw: \(error.localizedDescription)"
        }
    }

    private func handleSessionReceived(_ message: [String: Any]) {
        guard let payloadData = message[MessageKey.payload] as? Data else { return }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let session = try decoder.decode(ThrowingSession.self, from: payloadData)
            receivedSession = session
            print("📥 Received session: \(session.totalThrows) throws")
        } catch {
            connectionError = "Failed to decode session: \(error.localizedDescription)"
        }
    }

    private func handleSyncRequest() {
        // Implement sync logic - send local data to requesting device
        print("🔄 Sync requested")
    }

    private func handleSettingsUpdate(_ message: [String: Any]) {
        // Implement settings update logic
        print("⚙️ Settings update received")
    }
}

// MARK: - WCSessionDelegate

extension WatchConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        if let error = error {
            connectionError = "Activation failed: \(error.localizedDescription)"
            isSessionActivated = false
        } else {
            isSessionActivated = activationState == .activated
            print("✅ WatchConnectivity activated: \(activationState.rawValue)")
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        isReachable = session.isReachable
        print("📡 Reachability changed: \(isReachable ? "Connected" : "Disconnected")")
    }

    // MARK: - Message Receiving

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            handleReceivedMessage(message)
        }
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        Task { @MainActor in
            handleReceivedMessage(message)
            replyHandler(["status": "received"])
        }
    }

    func session(_ session: WCSession,
                 didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in
            handleReceivedMessage(userInfo)
        }
    }

    func session(_ session: WCSession,
                 didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            handleReceivedMessage(applicationContext)
        }
    }

    // MARK: - iOS Only Methods

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {
        print("⏸ Session became inactive")
    }

    func sessionDidDeactivate(_ session: WCSession) {
        print("🛑 Session deactivated")
        // Reactivate session for iOS when switching between watches
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        print("⌚️ Watch state changed")
    }
    #endif
}
