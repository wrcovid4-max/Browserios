import SwiftUI

/// Android parity: the Daily Hydrogen paper's background, font and text size.
struct PaperLook {
    let paper, ink, up, down: Color

    private static func colour(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
    private static func make(_ paper: UInt32, _ ink: UInt32, _ up: UInt32, _ down: UInt32) -> PaperLook {
        PaperLook(paper: colour(paper), ink: colour(ink), up: colour(up), down: colour(down))
    }

    static let names = ["Cream", "White", "Sepia", "Mint", "Sky", "Dark"]
    static let fonts = ["Newspaper", "Simple", "Typewriter", "Handwritten"]
    static let sizes = ["Small", "Normal", "Large", "Extra large"]

    static var current: PaperLook {
        switch UserDefaults.standard.string(forKey: "paperLook") {
        case "White": make(0xFFFFFF, 0x111111, 0x1B6E2D, 0xA32018)
        case "Sepia": make(0xE8D5B5, 0x3B2A1A, 0x2F5D2A, 0x8B2A1F)
        case "Mint": make(0xDDEFE3, 0x10291B, 0x1F6B35, 0x9A2C1F)
        case "Sky": make(0xDCEBF7, 0x10223A, 0x1F6B35, 0x9A2C1F)
        case "Dark": make(0x17171A, 0xE9E6DD, 0x7FD08A, 0xFF9C8F)
        default: make(0xF2ECDA, 0x1C1A16, 0x2D5A2D, 0x8B2A1F)
        }
    }

    private static var fontName: String { UserDefaults.standard.string(forKey: "paperFont") ?? "Newspaper" }
    private static var scale: CGFloat {
        switch UserDefaults.standard.string(forKey: "paperSize") {
        case "Small": 0.9
        case "Large": 1.15
        case "Extra large": 1.3
        default: 1
        }
    }
    private static var synced: Bool { UserDefaults.standard.bool(forKey: "paperSyncFont") }
    private static var design: Font.Design {
        if synced { return AppFont.design(UserDefaults.standard.string(forKey: AppFont.key) ?? "default") ?? .default }
        return switch fontName {
        case "Simple": .default
        case "Typewriter": .monospaced
        default: .serif
        }
    }

    static func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        fontName == "Handwritten" && !synced
            ? .custom("SnellRoundhand", size: size * scale).weight(weight)
            : .system(size: size * scale, weight: weight, design: design)
    }

    static func font(_ style: Font.TextStyle) -> Font {
        if (synced || fontName != "Handwritten") && scale == 1 { return .system(style, design: design) }
        let points: CGFloat = switch style {
        case .title: 28
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        default: 17
        }
        return font(size: points)
    }
}

/// Pickers with a live preview; example text, not a real story.
struct PaperCustomiseSection: View {
    @AppStorage("paperLook") private var look = "Cream"
    @AppStorage("paperFont") private var fontName = "Newspaper"
    @AppStorage("paperSize") private var size = "Normal"
    @AppStorage("paperSyncFont") private var syncFont = false
    @AppStorage(AppFont.key) private var appFont = "default"

    var body: some View {
        Section("Customise the paper") {
            Picker("Background", selection: $look) { ForEach(PaperLook.names, id: \.self) { Text($0) } }
            Toggle("Same font as Hydrogen", isOn: $syncFont)
            Picker("Font", selection: $fontName) { ForEach(PaperLook.fonts, id: \.self) { Text($0) } }.disabled(syncFont)
            Picker("Text size", selection: $size) { ForEach(PaperLook.sizes, id: \.self) { Text($0) } }
            VStack(alignment: .leading, spacing: 6) {
                Text("This is an example headline").font(PaperLook.font(size: 20, weight: .bold))
                Text("This sample text shows how a story summary will look.").font(PaperLook.font(size: 15))
            }
            .foregroundStyle(PaperLook.current.ink)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PaperLook.current.paper, in: RoundedRectangle(cornerRadius: 12))
            .fontDesign(nil)
            .id(look + fontName + size + appFont + String(syncFont))
        }
    }
}
