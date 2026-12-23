#if os(iOS)
import CarPlay
final class CarPlayDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController) {
        let groups = stories.map(\.group).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let sections = groups.map { group in CPListSection(items: stories.filter { $0.group == group }.map { s in
            let row = CPListItem(text: s.headline, detailText: s.source)
            row.handler = { [weak controller] _, done in
                let item = CPInformationItem(title: s.headline, detail: s.summary)
                controller?.pushTemplate(CPInformationTemplate(title: s.section, layout: .leading, items: [item], actions: []), animated: true, completion: nil)
                done()
            }
            return row
        }, header: group.capitalized, sectionIndexTitle: nil) }
        controller.setRootTemplate(CPListTemplate(title: "Daily Paper", sections: sections), animated: false, completion: nil)
    }
}
#endif
