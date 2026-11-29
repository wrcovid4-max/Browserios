import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct PDFFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    var data: Data
    init(_ d: Data) { data = d }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct PDFPayload: Identifiable { let id = UUID(); let data: Data; let name: String; let isPrivate: Bool }

/// Viewing, markup, forms, signing and page changes use Apple's PDFKit. Edits live in the open document;
/// "Save a copy" writes a new file and never changes the original.
@MainActor
final class PDFModel: ObservableObject {
    let document: PDFDocument
    weak var view: PDFView?
    @Published var tool = "view"        // view | ink | sign | text
    @Published var status: String?
    @Published var version = 0          // bump to refresh the UI after page changes
    init?(data: Data) { guard let d = PDFDocument(data: data) else { return nil }; document = d }

    private var page: PDFPage? { view?.currentPage }

    func markup(_ type: PDFAnnotationSubtype, color: PlatformColor) {
        guard let sel = view?.currentSelection else { status = "Select some text first."; return }
        for line in sel.selectionsByLine() {
            for p in line.pages {
                let b = line.bounds(for: p)
                let a = PDFAnnotation(bounds: b, forType: type, withProperties: nil)
                a.color = color
                a.quadrilateralPoints = [NSValue(cgPoint: CGPoint(x: 0, y: b.height)), NSValue(cgPoint: CGPoint(x: b.width, y: b.height)), NSValue(cgPoint: .zero), NSValue(cgPoint: CGPoint(x: b.width, y: 0))]
                p.addAnnotation(a)
            }
        }
        view?.clearSelection(); version += 1
    }

    func addText(_ text: String) {
        guard let p = page, !text.isEmpty else { return }
        let b = p.bounds(for: .mediaBox)
        let a = PDFAnnotation(bounds: CGRect(x: b.midX - 100, y: b.midY, width: 220, height: 32), forType: .freeText, withProperties: nil)
        a.contents = text; a.font = .systemFont(ofSize: 14); a.fontColor = .black; a.color = .clear
        p.addAnnotation(a); version += 1; status = "Text added. Drag it with the select tool of your PDF app if you need to move it; Hydrogen places it mid-page."
    }

    /// Converts a finished stroke (points in the PDF view's coordinate space) into an ink annotation on the page under it.
    func addInk(points: [CGPoint], color: PlatformColor, width: CGFloat) {
        guard let v = view, points.count > 1, let first = points.first, let p = v.page(for: first, nearest: true) else { return }
        let pts = points.map { v.convert($0, to: p) }
        let path = BezierPath()
        path.move(to: pts[0]); pts.dropFirst().forEach { path.addLine(to: $0) }
        let box = path.bounds.insetBy(dx: -width, dy: -width)
        let a = PDFAnnotation(bounds: box, forType: .ink, withProperties: nil)
        a.color = color; let border = PDFBorder(); border.lineWidth = width; a.border = border
        let local = BezierPath(); local.move(to: CGPoint(x: pts[0].x - box.minX, y: pts[0].y - box.minY)); pts.dropFirst().forEach { local.addLine(to: CGPoint(x: $0.x - box.minX, y: $0.y - box.minY)) }
        a.add(local); p.addAnnotation(a); version += 1
    }

    func rotateCurrent() { page?.rotation = (page!.rotation + 90) % 360; version += 1 }
    func deleteCurrent() {
        guard document.pageCount > 1, let p = page else { status = "A PDF needs at least one page."; return }
        document.removePage(at: document.index(for: p)); version += 1
    }
    func moveCurrent(_ delta: Int) {
        guard let p = page else { return }
        let i = document.index(for: p), j = i + delta
        guard j >= 0, j < document.pageCount else { return }
        document.exchangePage(at: i, withPageAt: j); version += 1
    }
    func append(_ other: Data) {
        guard let o = PDFDocument(data: other) else { status = "Couldn't read that PDF."; return }
        for i in 0..<o.pageCount { if let p = o.page(at: i)?.copy() as? PDFPage { document.insert(p, at: document.pageCount) } }
        version += 1; status = "Added \(o.pageCount) page(s) at the end."
    }
    func search(_ q: String) {
        guard q.count > 1 else { return }
        let r = document.findString(q, withOptions: .caseInsensitive)
        view?.highlightedSelections = r
        if let f = r.first { view?.go(to: f) }
        status = r.isEmpty ? "No matches (scanned pages have no text layer)." : "\(r.count) match(es)."
    }
    var bytes: Data { document.dataRepresentation() ?? Data() }
}

#if canImport(UIKit)
typealias PlatformColor = UIColor
typealias BezierPath = UIBezierPath
struct PDFKitRepresentable: UIViewRepresentable {
    let model: PDFModel
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView(); v.document = model.document; v.autoScales = true; v.displayMode = .singlePageContinuous; v.displaysPageBreaks = true
        model.view = v; return v
    }
    func updateUIView(_ v: PDFView, uiView: Void = ()) {}
    func updateUIView(_ uiView: PDFView, context: Context) { _ = model.version }
}
#else
typealias PlatformColor = NSColor
typealias BezierPath = NSBezierPath
struct PDFKitRepresentable: NSViewRepresentable {
    let model: PDFModel
    func makeNSView(context: Context) -> PDFView {
        let v = PDFView(); v.document = model.document; v.autoScales = true; v.displayMode = .singlePageContinuous; v.displaysPageBreaks = true
        model.view = v; return v
    }
    func updateNSView(_ v: PDFView, context: Context) { _ = model.version }
}
#endif

struct PDFEditorView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let payload: PDFPayload
    @StateObject private var holder = Holder()
    @State private var search = ""
    @State private var searching = false
    @State private var textPrompt = false
    @State private var text = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var stroke: [CGPoint] = []

    final class Holder: ObservableObject { var model: PDFModel? }

    var body: some View {
        if let model = holder.model ?? PDFModel(data: payload.data) {
            let _ = { holder.model = model }()
            EditorBody(model: model, payload: payload)
        } else {
            VStack { Text("This file isn't a readable PDF."); Button("Close") { dismiss() } }.padding()
        }
    }
}

private struct EditorBody: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: PDFModel
    let payload: PDFPayload
    @State private var searchText = ""
    @State private var searching = false
    @State private var textPrompt = false
    @State private var text = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var stroke: [CGPoint] = []

    var body: some View {
        NavigationStack {
            ZStack {
                PDFKitRepresentable(model: model)
                #if canImport(UIKit)
                if model.tool == "ink" || model.tool == "sign" {
                    Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { stroke.append($0.location) }.onEnded { _ in
                        model.addInk(points: stroke, color: model.tool == "sign" ? UIColor(red: 0.1, green: 0.25, blue: 0.63, alpha: 1) : .red, width: model.tool == "sign" ? 1.5 : 2.5); stroke = [] })
                    Canvas { ctx, _ in if stroke.count > 1 { var p = Path(); p.addLines(stroke); ctx.stroke(p, with: .color(.red), lineWidth: 2.5) } }.allowsHitTesting(false)
                }
                #endif
            }
            .navigationTitle(payload.name)
            #if canImport(UIKit)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    if let s = model.status { Text(s).font(.caption).padding(.horizontal) }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            Button("Highlight") { model.markup(.highlight, color: PlatformColor.yellow.withAlphaComponent(0.5)) }
                            Button("Underline") { model.markup(.underline, color: .red) }
                            Button("Strike") { model.markup(.strikeOut, color: .red) }
                            Button("Text") { textPrompt = true }
                            #if canImport(UIKit)
                            Button(model.tool == "ink" ? "Pen ✓" : "Pen") { model.tool = model.tool == "ink" ? "view" : "ink" }
                            Button(model.tool == "sign" ? "Sign ✓" : "Sign") { model.tool = model.tool == "sign" ? "view" : "sign" }
                            #endif
                            Button("Rotate") { model.rotateCurrent() }
                            Button("Page ↑") { model.moveCurrent(-1) }; Button("Page ↓") { model.moveCurrent(1) }
                            Button("Delete page", role: .destructive) { model.deleteCurrent() }
                            Button("Add PDF…") { importing = true }
                        }.buttonStyle(.bordered).padding(.horizontal)
                    }
                    Text("Forms: tap a field to fill it. Edits are saved into a copy; the original is never changed.").font(.caption2).foregroundColor(.secondary)
                }.padding(.vertical, 6).background(.ultraThinMaterial)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { searching = true } label: { Image(systemName: "magnifyingglass") }
                    Button { printPDF() } label: { Image(systemName: "printer") }
                    Button { exporting = true } label: { Image(systemName: "square.and.arrow.down") }
                }
            }
            .alert("Search PDF", isPresented: $searching) { TextField("Text to find", text: $searchText); Button("Search") { model.search(searchText) }; Button("Cancel", role: .cancel) {} }
            .alert("Add text", isPresented: $textPrompt) { TextField("Text", text: $text); Button("Add") { model.addText(text); text = "" }; Button("Cancel", role: .cancel) {} }
            .fileExporter(isPresented: $exporting, document: PDFFile(model.bytes), contentType: .pdf, defaultFilename: "edited-\(payload.name)") { r in model.status = { if case .success = r { return "Saved a copy. The original is unchanged." } else { return "Couldn't save." } }() }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { r in
                if case .success(let u) = r { let s = u.startAccessingSecurityScopedResource(); defer { if s { u.stopAccessingSecurityScopedResource() } }; if let d = try? Data(contentsOf: u) { model.append(d) } }
            }
        }.frame(minWidth: 520, minHeight: 560)
    }

    private func printPDF() {
        #if os(iOS)
        let c = UIPrintInteractionController.shared; let info = UIPrintInfo(dictionary: nil); info.jobName = payload.name; info.outputType = .general
        c.printInfo = info; c.printingItem = model.bytes; c.present(animated: true)
        #elseif os(macOS)
        model.view?.print(with: NSPrintInfo.shared, autoRotate: true)
        #endif
    }
}