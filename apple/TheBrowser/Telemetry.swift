import SwiftUI
#if os(iOS)
import MetricKit
#endif

/// Opt-in, counted on the device, never sent (there is no server). Only fixed words and numbers are stored:
/// no addresses, searches, page text or identifiers. The same rules as on Android.
struct TelemetryData: Codable, Equatable {
    var enabled: Set<String> = []                       // categories the person switched on
    var counts: [String: [String: Int]] = [:]           // category → event → times
    var crashSince: Date?                               // nothing from before this is counted
}

enum Telemetry {
    static let categories: [(id: String, title: String, about: String)] = [
        ("crash", "Crash reports", "The kind of crash iOS reports. Never a message, an address or page text."),
        ("usage", "Feature use", "How often menu commands are used."),
        ("performance", "Performance", "How long pages take to load, in rough groups."),
    ]

    static func setEnabled(_ d: TelemetryData, _ category: String, _ on: Bool, now: Date = Date()) -> TelemetryData {
        var out = d
        if on { out.enabled.insert(category); if category == "crash" { out.crashSince = now } }
        else { out.enabled.remove(category); out.counts[category] = nil; if category == "crash" { out.crashSince = nil } } // switching off also deletes it
        return out
    }

    static func record(_ d: TelemetryData, _ category: String, _ event: String) -> TelemetryData {
        guard d.enabled.contains(category) else { return d }
        let name = String(event.filter { ($0.isASCII && $0.isLetter) || "_.&$ :-".contains($0) }.trimmingCharacters(in: .whitespaces).prefix(160))
        var map = d.counts[category] ?? [:]
        guard !name.isEmpty, map[name] != nil || map.count < 200 else { return d }
        map[name, default: 0] += 1
        var out = d; out.counts[category] = map
        return out
    }

    static func loadBucket(_ seconds: Double) -> String {
        seconds < 1 ? "under one second" : seconds < 3 ? "one to three seconds" : seconds < 10 ? "three to ten seconds" : "over ten seconds"
    }
}

@MainActor final class TelemetryStore: ObservableObject {
    static let shared = TelemetryStore()
    private static let key = "telemetry"
    @Published private(set) var data: TelemetryData

    private init() {
        data = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(TelemetryData.self, from: $0) } ?? TelemetryData()
    }

    func change(_ f: (TelemetryData) -> TelemetryData) {
        let next = f(data)
        guard next != data else { return }
        data = next
        if let d = try? JSONEncoder().encode(next) { UserDefaults.standard.set(d, forKey: Self.key) }
    }

    func record(_ category: String, _ event: String) { change { Telemetry.record($0, category, event) } }
}

#if os(iOS)
/// Apple's own crash diagnostics; nothing third-party. Counted only if crash reports are switched on.
final class CrashReports: NSObject, MXMetricManagerSubscriber {
    static let shared = CrashReports()
    func start() { MXMetricManager.shared.add(self) }
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let names = [4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 8: "SIGFPE", 9: "SIGKILL", 10: "SIGBUS", 11: "SIGSEGV"]
        let found = payloads.flatMap { p in (p.crashDiagnostics ?? []).map { (at: p.timeStampEnd, name: "Crash: " + (names[$0.signal?.intValue ?? 0] ?? "other signal")) } }
        Task { @MainActor in
            for crash in found {
                if let since = TelemetryStore.shared.data.crashSince, crash.at >= since { TelemetryStore.shared.record("crash", crash.name) }
            }
        }
    }
}
#endif

/// Settings → Privacy → Telemetry.
struct TelemetrySection: View {
    @ObservedObject private var telemetry = TelemetryStore.shared
    @State private var viewing = false

    var body: some View {
        Section {
            ForEach(Telemetry.categories, id: \.id) { c in
                Toggle(isOn: Binding(get: { telemetry.data.enabled.contains(c.id) }, set: { on in telemetry.change { Telemetry.setEnabled($0, c.id, on) } })) {
                    VStack(alignment: .leading) { Text(c.title); Text(c.about).font(.caption).foregroundStyle(.secondary) }
                }
            }
            Button("View the data") { viewing = true }
            Button("Clear", role: .destructive) { telemetry.change { var d = $0; d.counts = [:]; return d } }
        } header: { Text("Telemetry") } footer: {
            Text("All off unless you turn it on. Counts stay on this device: nothing is sent, because there is no Hydrogen server. It never records addresses, history, searches, passwords, cookies, page contents, an ID for you or your device, or anything from private tabs. Switching a category off deletes its counts.")
        }
        .sheet(isPresented: $viewing) {
            NavigationStack {
                List {
                    if telemetry.data.counts.isEmpty { Text("Nothing has been recorded.") }
                    ForEach(Telemetry.categories, id: \.id) { c in
                        if let map = telemetry.data.counts[c.id] {
                            Section(c.title) { ForEach(map.sorted { $0.value > $1.value }, id: \.key) { e in LabeledContent(e.key, value: "\(e.value)") } }
                        }
                    }
                }
                .navigationTitle("Telemetry data")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { viewing = false } } }
            }.frame(minWidth: 380, minHeight: 420)
        }
    }
}
