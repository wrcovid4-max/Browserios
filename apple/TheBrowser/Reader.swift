import SwiftUI
import WebKit
import AVFoundation

struct ReaderArticle: Codable, Hashable {
    var title: String
    var html: String
    var text: String
    var baseUrl: String
    var article: Bool? = nil   // the page says it is an article (missing in copies saved earlier)
    var wordCount: Int { text.split(whereSeparator: { $0.isWhitespace }).count }
    var minutes: Int { max(1, Int((Double(wordCount) / 230).rounded())) }
}

enum Reader {
    /// Heuristic article extraction run inside the page. Returns a JSON string.
    static let extractJS = #"""
(function(){
  function score(el){
    var s=0, ps=el.querySelectorAll('p');
    for (var i=0;i<ps.length;i++){ var t=(ps[i].innerText||'').trim(); if(t.length>60) s+=Math.min(t.length,300); }
    return s;
  }
  var best=document.querySelector('article'), bs=best?score(best):0;
  if(!best||bs<300){
    var c=document.querySelectorAll('main,[role=main],section,div'); best=document.body; bs=0;
    for (var i=0;i<c.length;i++){ var sc=score(c[i]); if(sc>bs){bs=sc;best=c[i];} }
  }
  var n=best.cloneNode(true);
  var drop='script,style,noscript,iframe,form,nav,aside,footer,header,button,input,select,textarea,svg,canvas,video,audio,object,embed,[role=navigation],[aria-hidden=true]';
  n.querySelectorAll(drop).forEach(function(e){e.remove();});
  n.querySelectorAll('*').forEach(function(e){
    Array.prototype.slice.call(e.attributes).forEach(function(a){
      var k=a.name.toLowerCase();
      if(k.indexOf('on')===0||k==='style'||k==='class'||k==='id') e.removeAttribute(a.name);
    });
  });
  n.querySelectorAll('img').forEach(function(im){
    var src=im.currentSrc||im.src; if(src) im.setAttribute('src',src);
    im.removeAttribute('srcset'); im.removeAttribute('loading');
  });
  n.querySelectorAll('a').forEach(function(a){ if(a.href) a.setAttribute('href',a.href); });
  var h1=document.querySelector('h1');
  var og=document.querySelector('meta[property="og:type"]');
  var marked=(og&&og.content==='article')||document.querySelectorAll('article').length===1;
  document.querySelectorAll('script[type="application/ld+json"]').forEach(function(j){
    if(/"(NewsArticle|Article|BlogPosting|TechArticle|ScholarlyArticle|ReportageNewsArticle)"/.test(j.textContent)) marked=true;
  });
  return JSON.stringify({title:(h1&&h1.innerText.trim())||document.title,html:n.innerHTML,text:(best.innerText||'').trim(),baseUrl:location.href,article:!!marked&&score(best)>=600});
})()
"""#

    static func parse(_ raw: String) -> ReaderArticle? {
        guard let d = raw.data(using: .utf8), let a = try? JSONDecoder().decode(ReaderArticle.self, from: d), a.wordCount >= 20 else { return nil }
        return a
    }

    /// Automatic Reader view opens only real articles: the page says it is one, it is long enough, and it isn't a front page.
    static func worthAutoOpening(_ url: String, _ a: ReaderArticle) -> Bool {
        guard url.hasPrefix("http://") || url.hasPrefix("https://"), let c = URLComponents(string: url) else { return false }
        if (c.path.isEmpty || c.path == "/") && c.query == nil { return false }
        return a.article == true && a.wordCount >= 250
    }

    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }

    static func html(_ a: ReaderArticle, _ s: Settings) -> String {
        let (bg, fg, link): (String, String, String) = {
            switch s.readerTheme {
            case "dark": return ("#16161a", "#e6e6ea", "#9d8cff")
            case "sepia": return ("#f4ecd8", "#433422", "#8a4b08")
            case "night": return ("#000000", "#b8b8bd", "#8fa2ff")   // true black, softened text
            default: return ("#ffffff", "#1c1c1e", "#4a3fd1")
            }
        }()
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src https: http: data:; style-src 'unsafe-inline'">
        <style>
        body{margin:0;padding:\(s.readerMarginPx)px;background:\(bg);color:\(fg);font:\(s.readerFontPx)px/\(s.readerLineHeight) \(ReaderStyle.fontCss(s.features.readerFont));max-width:42em;margin-left:auto;margin-right:auto;word-wrap:break-word;\(ReaderStyle.justifyCss(s.features.readerJustify))}
        h1{font-size:1.5em;line-height:1.25}a{color:\(link)}img{max-width:100%;height:auto}
        .meta{opacity:.65;font:0.7em sans-serif;margin-bottom:1.2em}pre,code{white-space:pre-wrap}
        blockquote{border-left:3px solid \(link);margin-left:0;padding-left:1em;opacity:.9}
        </style></head><body><h1>\(esc(a.title))</h1><div class="meta">\(a.minutes) min read · \(a.wordCount) words</div>
        \(a.html)</body></html>
        """
    }
}

/// Reader web view: scripts are OFF, so extracted HTML can never run code.
struct ReaderWebView {
    let html: String
    let baseURL: URL?
    static func make() -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.defaultWebpagePreferences.allowsContentJavaScript = false
        return WKWebView(frame: .zero, configuration: cfg)
    }
}

#if canImport(UIKit)
struct ReaderWebRepresentable: UIViewRepresentable {
    let html: String; let baseURL: URL?
    func makeUIView(context: Context) -> WKWebView { ReaderWebView.make() }
    func updateUIView(_ v: WKWebView, context: Context) { v.loadHTMLString(html, baseURL: baseURL) }
}
#else
struct ReaderWebRepresentable: NSViewRepresentable {
    let html: String; let baseURL: URL?
    func makeNSView(context: Context) -> WKWebView { ReaderWebView.make() }
    func updateNSView(_ v: WKWebView, context: Context) { v.loadHTMLString(html, baseURL: baseURL) }
}
#endif

struct ReaderView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let article: ReaderArticle
    @State private var speaker = AVSpeechSynthesizer()
    @State private var speaking = false

    var body: some View {
        let s = store.state.settings
        NavigationStack {
            ReaderWebRepresentable(html: Reader.html(article, s), baseURL: URL(string: article.baseUrl))
                .navigationTitle("\(article.minutes) min read")
                #if canImport(UIKit)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Done") { speaker.stopSpeaking(at: .immediate); dismiss() } }
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button(s.features.autoReader ? "Auto ✓" : "Auto off") { store.state.settings.features.autoReader.toggle() }
                            .accessibilityLabel("Open articles in Reader view automatically")
                            .accessibilityValue(s.features.autoReader ? "On" : "Off")
                        Button { store.state.settings.readerFontPx = max(12, s.readerFontPx - 2) } label: { Text("A−") }
                        Button { store.state.settings.readerFontPx = min(32, s.readerFontPx + 2) } label: { Text("A+") }
                        Button { store.state.settings.readerLineHeight = s.readerLineHeight >= 2 ? 1.4 : s.readerLineHeight + 0.2 } label: { Image(systemName: "arrow.up.and.down.text.horizontal") }
                        Button { store.state.settings.readerMarginPx = s.readerMarginPx >= 48 ? 8 : s.readerMarginPx + 16 } label: { Image(systemName: "arrow.left.and.right") }
                        Button { store.state.settings.readerTheme = ReaderStyle.nextTheme(s.readerTheme) } label: { Image(systemName: "circle.lefthalf.filled") }
                        Button {
                            if speaking { speaker.stopSpeaking(at: .immediate); speaking = false }
                            else { speaker.speak(AVSpeechUtterance(string: article.text)); speaking = true }
                        } label: { Image(systemName: speaking ? "stop.fill" : "speaker.wave.2") }
                    }
                }
        }
        .frame(minWidth: 420, minHeight: 480)
        .onDisappear { speaker.stopSpeaking(at: .immediate) }
    }
}