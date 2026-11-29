import SwiftUI
import Network

struct NetSpeedSettings: Codable, Hashable {
    var mode = "off"                 // off | measured  (iOS/macOS expose no Wi-Fi link-rate API to apps)
    var testUrl = "https://speed.cloudflare.com/__down?bytes=2000000"
    var intervalSeconds = 60
    var wifiOnly = true
}

/// Toolbar speed chip. Off by default. Measures download throughput to the test server (not your ISP plan).
@MainActor
final class NetSpeedMonitor: ObservableObject {
    @Published var label: String?
    @Published var detail = ""
    private var task: Task<Void, Never>?
    private let monitor = NWPathMonitor()
    private var onWifi = false

    init() { monitor.pathUpdateHandler = { [weak self] p in Task { @MainActor in self?.onWifi = p.usesInterfaceType(.wifi) || p.usesInterfaceType(.wiredEthernet) } }; monitor.start(queue: .global()) }

    static func format(_ mbps: Double) -> String { mbps >= 100 ? "\(Int(mbps)) Mbps" : mbps >= 10 ? String(format: "%.0f Mbps", mbps) : mbps >= 0.1 ? String(format: "%.1f Mbps", mbps) : "<0.1 Mbps" }

    func apply(_ s: NetSpeedSettings) {
        task?.cancel()
        guard s.mode != "off" else { label = nil; return }
        task = Task { while !Task.isCancelled { await refresh(s); try? await Task.sleep(nanoseconds: UInt64(max(15, min(600, s.intervalSeconds))) * 1_000_000_000) } }
    }

    func retest(_ s: NetSpeedSettings) { Task { await refresh(s) } }

    private func refresh(_ s: NetSpeedSettings) async {
        if s.wifiOnly && !onWifi { label = "not Wi-Fi"; detail = "Speed shown only on Wi-Fi (setting)"; return }
        guard s.testUrl.hasPrefix("https://"), let url = URL(string: s.testUrl) else { label = "—"; detail = "The test URL must use HTTPS."; return }
        label = label ?? "…"
        var req = URLRequest(url: url); req.cachePolicy = .reloadIgnoringLocalCacheData; req.timeoutInterval = 8
        let t0 = Date()
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let secs = max(Date().timeIntervalSince(t0), 0.001)
            let mbps = Double(data.count) * 8 / 1_000_000 / secs
            label = "↓ " + Self.format(mbps); detail = "Measured to the test server: \(Self.format(mbps)), \(data.count / 1024) KB in \(String(format: "%.1f", secs)) s"
        } catch { label = "—"; detail = "Test failed: \(error.localizedDescription)" }
    }
}