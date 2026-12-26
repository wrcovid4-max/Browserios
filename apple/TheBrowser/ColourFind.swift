import UIKit
import WebKit

/// Android parity: find in page with a chosen highlight colour.
extension WebSession {
    @MainActor func findInColour() {
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        let alert = UIAlertController(title: "Find in colour", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Word or phrase" }
        for (name, colour) in [("Yellow", "#ffe066"), ("Green", "#8ce99a"), ("Pink", "#faa2c1")] {
            alert.addAction(UIAlertAction(title: name, style: .default) { [weak self, weak alert] _ in
                self?.highlight(alert?.textFields?.first?.text ?? "", colour: colour)
            })
        }
        alert.addAction(UIAlertAction(title: "Clear highlights", style: .cancel) { [weak self] _ in
            self?.highlight("", colour: "")
        })
        top?.present(alert, animated: true)
    }

    @MainActor func highlight(_ text: String, colour: String) {
        let script = """
        if (!window.CSS || !CSS.highlights) return;
        CSS.highlights.delete('hydrogen');
        const old = document.getElementById('hydrogen-find');
        if (old) old.remove();
        const needle = query.toLowerCase();
        if (!needle) return;
        const style = document.createElement('style');
        style.id = 'hydrogen-find';
        style.textContent = '::highlight(hydrogen){background-color:' + colour + ';color:#000}';
        document.head.appendChild(style);
        const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
        const ranges = [];
        let node;
        while ((node = walker.nextNode()) && ranges.length < 500) {
          const content = node.data.toLowerCase();
          let i = content.indexOf(needle);
          while (i >= 0 && i + needle.length <= node.data.length) {
            const range = new Range();
            range.setStart(node, i);
            range.setEnd(node, i + needle.length);
            ranges.push(range);
            i = content.indexOf(needle, i + needle.length);
          }
        }
        CSS.highlights.set('hydrogen', new Highlight(...ranges));
        if (ranges[0]) ranges[0].startContainer.parentElement.scrollIntoView({ block: 'center' });
        """
        webView.callAsyncJavaScript(script, arguments: ["query": text, "colour": colour], in: nil, in: .page, completionHandler: nil)
    }
}
