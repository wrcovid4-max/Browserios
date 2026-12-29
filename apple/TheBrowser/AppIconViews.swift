import SwiftUI

/// The alternate icons. Names match the asset catalogue (AppIcon-<name> appiconsets, IconPreview-<name> imagesets).
struct IconChoice: Identifiable, Hashable { let id: String; let label: String }
enum AppIcons {
    static let all: [IconChoice] = [
        ("YellowBlue", "Solar Wave"), ("BlackTwinkles", "Stardust"), ("OffwhiteHplus", "Ivory Plus"), ("OffwhiteHminus", "Ivory Minus"), ("Green", "Emerald Rush"),
        ("Christmas", "Jingle Glow"), ("GoogleDesign", "Material Pop"), ("Disco", "Disco Fever"), ("Skeuomorphic", "Retro Touch"), ("DarkHplus", "Shadow Plus"), ("DarkHminus", "Shadow Minus"),
        ("DarkYellowBlue", "Night Voltage"), ("GoogleMerged", "Colour Fusion"), ("Sky", "Sky Drift"), ("Autumn", "Golden Fall"), ("Orange", "Citrus Blast"),
        ("TealGlitter", "Aqua Sparkle"), ("StarryBlueGlow", "Blue Galaxy"), ("NebulaGoldGlow", "Gold Nebula"), ("Titanium", "Titan"), ("Purple", "Royal Violet"),
        ("CosmicOrange", "Mars Blaze"), ("Valentine", "Cupid"), ("Pink", "Bubblegum"), ("Heart", "Heartbeat"),
    ].map { IconChoice(id: $0.0, label: $0.1) }
    static let defaultChoice = IconChoice(id: "Default", label: "The Original")
    static var every: [IconChoice] { [defaultChoice] + all }
    static func previewName(_ c: IconChoice) -> String { c.id == "Default" ? "HydrogenMark" : "IconPreview-" + c.id }
    #if canImport(UIKit)
    static var current: String { UIApplication.shared.alternateIconName.map { $0.replacingOccurrences(of: "AppIcon-", with: "") } ?? "Default" }
    #else
    static var current: String { "Default" }
    #endif
}

private let tagHex = ["#E5484D", "#F08A1C", "#F5C400", "#1E9E55", "#1F9BE0", "#6C5CE7", "#D6409F", "#8E8E93"]
private func tagColour(_ hex: String?) -> Color? {
    guard let h = hex, h.count == 7, let v = UInt32(h.dropFirst(), radix: 16) else { return nil }
    return Color(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
}

/// Settings → Appearance → App Icon: preview, a scrollable gallery, press-and-hold to rename or colour-tag, and an explicit Apply button.
struct AppIconView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var applied = AppIcons.current
    @State private var picked = AppIcons.current
    @State private var editing: IconChoice?
    @State private var failed = false
    private func name(_ c: IconChoice) -> String { IconLabels.name(store.state.settings.features, c.id, c.label) }
    var body: some View {
        let f = store.state.settings.features
        let pickedChoice = AppIcons.every.first { $0.id == picked } ?? AppIcons.defaultChoice
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 10) {
                    Image(AppIcons.previewName(pickedChoice)).resizable().scaledToFit().frame(width: 112, height: 112).clipShape(RoundedRectangle(cornerRadius: 26))
                    Text(name(pickedChoice)).font(.headline)
                    Text(picked == applied ? "This is your current icon" : "Preview. Currently in use: \(name(AppIcons.every.first { $0.id == applied } ?? AppIcons.defaultChoice))").font(.footnote).foregroundColor(.secondary)
                    Text("Tap to preview. Press and hold to rename or colour-tag.").font(.caption).foregroundColor(.secondary)
                }.padding()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                    ForEach(AppIcons.every) { c in
                        let tag = tagColour(f.iconColours[c.id])
                        VStack(spacing: 6) {
                            ZStack(alignment: .topTrailing) {
                                Image(AppIcons.previewName(c)).resizable().scaledToFit().frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 15))
                                if let tag { Circle().fill(tag).frame(width: 14, height: 14).overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2)) }
                                if c.id == applied { Image(systemName: "checkmark.circle.fill").foregroundColor(.accentColor).background(Circle().fill(Color(.systemBackground))).offset(x: 4, y: 40) }
                            }
                            Text(name(c)).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                        }
                        .padding(8).frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 16).stroke(c.id == picked ? Color.accentColor : (tag ?? Color.gray.opacity(0.3)), lineWidth: c.id == picked ? 2 : 1))
                        .contentShape(Rectangle()).onTapGesture { picked = c.id }
                        .contextMenu { Button("Rename or colour…") { editing = c } }
                    }
                }.padding(.horizontal)
            }
            Button { apply() } label: { Text(picked == applied ? "In use" : "Apply “\(name(pickedChoice))”").frame(maxWidth: .infinity) }
                .appButton(prominent: true).controlSize(.large).disabled(picked == applied).padding()
        }
        .navigationTitle("App Icon")
        .sheet(item: $editing) { IconRenameSheet(choice: $0) }
        .alert("Couldn't change the icon", isPresented: $failed) { Button("OK") {} }
    }
    private func apply() {
        #if canImport(UIKit)
        guard UIApplication.shared.supportsAlternateIcons else { failed = true; return }
        let n: String? = picked == "Default" ? nil : "AppIcon-" + picked
        UIApplication.shared.setAlternateIconName(n) { err in DispatchQueue.main.async { if err == nil { applied = picked; store.banner = "Icon changed." } else { failed = true } } }
        #endif
    }
}

struct IconRenameSheet: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let choice: IconChoice
    @State private var name = ""
    @State private var colour: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField(choice.label, text: $name).onChange(of: name) { if $0.count > 24 { name = String($0.prefix(24)) } } }
                Section {
                    ScrollView(.horizontal) { HStack(spacing: 10) {
                        ForEach(tagHex, id: \.self) { h in Circle().fill(tagColour(h) ?? .gray).frame(width: 34, height: 34).overlay(Circle().stroke(Color.primary, lineWidth: colour == h ? 3 : 0)).onTapGesture { colour = h } }
                        Button("None") { colour = nil }
                    } }
                } header: { Text("Colour tag") } footer: { Text("Names and colours are for this gallery. The Home Screen label always says “Hydrogen”.") }
                Section { Button("Reset", role: .destructive) { store.state.settings.features = IconLabels.reset(store.state.settings.features, choice.id); dismiss() } }
            }
            .navigationTitle("Rename “\(choice.label)”")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") {
                    var f = IconLabels.rename(store.state.settings.features, choice.id, name); f = IconLabels.recolour(f, choice.id, colour); store.state.settings.features = f; dismiss() } }
            }
            .onAppear { name = store.state.settings.features.iconNames[choice.id] ?? ""; colour = store.state.settings.features.iconColours[choice.id] }
        }
    }
}
