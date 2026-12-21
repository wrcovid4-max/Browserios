import SwiftUI
import WebKit

struct DownloadEntry: Identifiable {
    let id = UUID()
    var fileName: String
    var status: String          // running | paused | done | failed | cancelled
    var fraction: Double = 0
    var fileURL: URL?
    var error: String?
    var resumeData: Data?
    var download: WKDownload?
    var isPrivate = false
}

struct DownloadWarningInfo: Identifiable {
    let id = UUID()
    let fileName: String
    let findings: [String]
    let proceed: () -> Void
    let cancel: () -> Void
}

/// Downloads with progress, pause and resume (WKDownload resume data), saved to the Downloads folder
/// (macOS) or the app's Downloads folder, visible in the Files app (iOS/iPadOS).
@MainActor
final class DownloadCenter: ObservableObject {
    @Published var items: [DownloadEntry] = []
    @Published var warning: DownloadWarningInfo?
    var onRisky: (() -> Void)?
    var onDone: ((Bool) -> Void)?   // true when the finished download was a private one
    private var observations: [UUID: NSKeyValueObservation] = [:]

    private var folder: URL {
        #if os(macOS)
        return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        #else
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
        #endif
    }

    private func uniqueURL(_ name: String) -> URL {
        var url = folder.appendingPathComponent(name)
        var n = 1
        let base = url.deletingPathExtension().lastPathComponent, ext = url.pathExtension
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent(ext.isEmpty ? "\(base) (\(n))" : "\(base) (\(n)).\(ext)"); n += 1
        }
        return url
    }

    /// Wire a session so its downloads land here.
    func attach(to session: WebSession, isPrivate: Bool = false) {
        session.onDownload = { [weak self, weak session] d in
            guard let self, let session else { return }
            let entry = DownloadEntry(fileName: d.originalRequest?.url?.lastPathComponent ?? "download", status: "running", download: d, isPrivate: isPrivate)
            self.items.insert(entry, at: 0)
            let id = entry.id
            self.observations[id] = d.progress.observe(\.fractionCompleted, options: [.new]) { [weak self] p, _ in
                Task { @MainActor in self?.update(id) { $0.fraction = p.fractionCompleted } }
            }
            session.downloadDestination = { [weak self] dl, suggested, done in
                guard let self else { done(nil); return }
                let url = self.uniqueURL(suggested)
                let go = {
                    Task { @MainActor in self.update(id) { $0.fileName = url.lastPathComponent; $0.fileURL = url } }
                    done(url)
                }
                // Risky file types are held until the user decides (the download has not started yet).
                let findings = UrlSafety.riskyDownload(name: suggested, url: dl.originalRequest?.url?.absoluteString ?? "")
                if findings.isEmpty { go() }
                else {
                    Task { @MainActor in
                        self.onRisky?()
                        self.warning = DownloadWarningInfo(fileName: suggested, findings: findings,
                            proceed: { self.warning = nil; go() },
                            cancel: { self.warning = nil; done(nil); self.update(id) { $0.status = "cancelled" } })
                    }
                }
            }
            session.downloadFinished = { [weak self] _, error, resume in
                Task { @MainActor in
                    self?.update(id) {
                        if let error { $0.status = $0.status == "paused" ? "paused" : "failed"; $0.error = error.localizedDescription; $0.resumeData = resume }
                        else { $0.status = "done"; $0.fraction = 1 }
                        $0.download = nil
                    }
                    self?.observations[id] = nil
                    if error == nil { self?.onDone?(self?.items.first(where: { $0.id == id })?.isPrivate ?? false) }
                }
            }
        }
    }

    private func update(_ id: UUID, _ f: (inout DownloadEntry) -> Void) {
        if let i = items.firstIndex(where: { $0.id == id }) { f(&items[i]) }
    }

    func pause(_ id: UUID) {
        guard let d = items.first(where: { $0.id == id })?.download else { return }
        update(id) { $0.status = "paused" }
        d.cancel { [weak self] data in Task { @MainActor in self?.update(id) { $0.resumeData = data; $0.download = nil } } }
    }

    func resume(_ id: UUID, using session: WebSession?) {
        guard let session, let data = items.first(where: { $0.id == id })?.resumeData else { return }
        update(id) { $0.status = "running"; $0.error = nil }
        session.webView.resumeDownload(fromResumeData: data) { [weak self] d in
            Task { @MainActor in
                guard let self else { return }
                d.delegate = session
                self.update(id) { $0.download = d }
                self.observations[id] = d.progress.observe(\.fractionCompleted, options: [.new]) { [weak self] p, _ in
                    Task { @MainActor in self?.update(id) { $0.fraction = p.fractionCompleted } }
                }
            }
        }
    }

    func cancel(_ id: UUID) {
        items.first(where: { $0.id == id })?.download?.cancel(nil)
        update(id) { $0.status = "cancelled"; $0.download = nil }
    }

    func remove(_ id: UUID) { cancel(id); items.removeAll { $0.id == id } }
    func clearPrivate() { items.filter { $0.isPrivate }.forEach { cancel($0.id) }; items.removeAll { $0.isPrivate } }
}