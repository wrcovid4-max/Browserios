#if os(iOS)
import CarPlay
final class CarPlayDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect controller: CPInterfaceController) {
        let rows = stories.prefix(CPListTemplate.maximumItemCount).map { s in
            let row = CPListItem(text: s.headline, detailText: s.source)
            row.handler = { [weak controller] _, done in
                let item = CPInformationItem(title: s.headline, detail: s.summary)
                controller?.pushTemplate(CPInformationTemplate(title: s.section, layout: .leading, items: [item], actions: []), animated: true, completion: nil)
                done()
            }
            return row
        }
        controller.setRootTemplate(CPListTemplate(title: "Daily Paper", sections: [CPListSection(items: rows)]), animated: false, completion: nil)
    }
}
#endif
