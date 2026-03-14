import Foundation
import Network
import Observation

/// Monitors network connectivity using NWPathMonitor.
/// Published via @Observable so SwiftUI views can react to connectivity changes.
@Observable
@MainActor
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    var isConnected: Bool = true
    var connectionType: ConnectionType = .wifi

    enum ConnectionType {
        case wifi, cellular, unknown, none
    }

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.sehatsetu.networkmonitor")

    private init() {
        startMonitoring()
    }

    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.isConnected = path.status == .satisfied
                if path.usesInterfaceType(.wifi) {
                    self?.connectionType = .wifi
                } else if path.usesInterfaceType(.cellular) {
                    self?.connectionType = .cellular
                } else if path.status == .satisfied {
                    self?.connectionType = .unknown
                } else {
                    self?.connectionType = .none
                }
            }
        }
        monitor.start(queue: queue)
    }

    func stopMonitoring() {
        monitor.cancel()
    }

    deinit {
        monitor.cancel()
    }
}
