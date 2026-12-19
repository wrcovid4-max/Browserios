import Foundation
import LocalAuthentication
import Security
import WebKit

// MARK: - Shield settings (same names/semantics as Android)

struct ShieldToggles: Codable, Hashable {
    var trackers = true, ads = true, social = true, thirdPartyCookies = true
    var fpCanvas = true, fpWebgl = true, fpAudio = true, fpFonts = false, fpApis = false
    var stripParams = true, bounce = true, consent = false, cosmeticAds = false
    var referrer = "strict-origin-when-cross-origin"
    static let standard = ShieldToggles()
    static let aggressive = ShieldToggles(fpFonts: true, fpApis: true, consent: true, cosmeticAds: true, referrer: "same-origin")
}

struct ShieldSettings: Codable, Hashable {
    var enabled = true
    var level = "standard"            // standard | aggressive | custom
    var custom = ShieldToggles.standard
    var httpsMode = "first"           // off | first | strict
    var webRtc = "default"            // default | relay | off
    var gpc = true
    var dnt = true
    var siteOff: [String] = []
    func effective() -> ShieldToggles { level == "aggressive" ? .aggressive : (level == "custom" ? custom : .standard) }
}

enum ShieldEvent: String, CaseIterable {
    case paramStripped, bounceUnwrapped, httpsUpgrade, certError, lookalike, suspiciousRedirect
    case fpCanvas, fpWebgl, fpAudio, fpFonts, fpApi, webrtc, consentHidden, adsHidden, dangerousDownload
    var label: String {
        switch self {
        case .paramStripped: return "Tracking parameters removed"
        case .bounceUnwrapped: return "Tracking redirects skipped"
        case .httpsUpgrade: return "Connections upgraded to HTTPS"
        case .certError: return "Certificate errors stopped"
        case .lookalike: return "Lookalike domains flagged"
        case .suspiciousRedirect: return "Suspicious redirect chains flagged"
        case .fpCanvas: return "Canvas fingerprinting altered"
        case .fpWebgl: return "WebGL fingerprinting altered"
        case .fpAudio: return "Audio fingerprinting altered"
        case .fpFonts: return "Font fingerprinting altered"
        case .fpApi: return "Browser-API fingerprinting altered"
        case .webrtc: return "WebRTC IP exposure limited"
        case .consentHidden: return "Cookie banners hidden"
        case .adsHidden: return "Ad slots hidden"
        case .dangerousDownload: return "Risky downloads warned"
        }
    }
}

/// Real counters only. WebKit does not report which requests a content-rule list blocked, so
/// "trackers/ads blocked" cannot be counted on Apple platforms and is never shown as a number.
struct ProtectionStats: Codable {
    var since = nowMillis()
    var total: [String: Int64] = [:]
    var days: [String: [String: Int64]] = [:]
    static func today() -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date()) }
    mutating func record(_ e: ShieldEvent) {
        total[e.rawValue, default: 0] += 1
        days[Self.today(), default: [:]][e.rawValue, default: 0] += 1
        if days.count > 90 { for k in days.keys.sorted().prefix(days.count - 90) { days[k] = nil } }
    }
    func today(_ e: ShieldEvent) -> Int64 { days[Self.today()]?[e.rawValue] ?? 0 }
}

struct PageShield { var counts: [ShieldEvent: Int] = [:]; var upgraded = false }

struct SecurityBlock: Identifiable {
    let id = UUID()
    let kind: String      // cert | https_only | lookalike | redirect | download
    let url: String
    let host: String
    let title: String
    let explanation: String
    let details: [String]
    let proceed: (() -> Void)?   // nil = bypass not allowed
}

// MARK: - URL cleaning, lookalike detection

enum UrlCleaner {
    static let params: Set<String> = ["utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "utm_id", "utm_name", "fbclid", "gclid", "gclsrc", "dclid", "gbraid", "wbraid", "msclkid", "mc_eid", "mc_cid", "igshid", "yclid", "_hsenc", "_hsmi", "mkt_tok", "ttclid", "twclid", "vero_id", "ref_src", "ref_url", "oly_enc_id", "oly_anon_id", "_openstat", "s_cid", "icid"]

    static func clean(_ url: URL) -> URL? {
        guard var c = URLComponents(url: url, resolvingAgainstBaseURL: false), let items = c.queryItems, !items.isEmpty else { return nil }
        let kept = items.filter { !params.contains($0.name.lowercased()) }
        if kept.count == items.count { return nil }
        c.queryItems = kept.isEmpty ? nil : kept
        return c.url
    }

    private static let redirectors: [(host: String, path: String, params: [String])] = [
        ("l.facebook.com", "/l.php", ["u"]), ("lm.facebook.com", "/l.php", ["u"]), ("l.instagram.com", "/", ["u"]),
        ("www.google.com", "/url", ["q", "url"]), ("google.com", "/url", ["q", "url"]), ("out.reddit.com", "/", ["url"]),
        ("www.youtube.com", "/redirect", ["q"]), ("slack-redir.net", "/link", ["url"]), ("steamcommunity.com", "/linkfilter", ["u", "url"]),
    ]

    static func unwrap(_ url: URL) -> URL? {
        guard let host = url.host?.lowercased(), let r = redirectors.first(where: { $0.host == host && url.path.hasPrefix($0.path) }),
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        for p in r.params {
            if let v = items.first(where: { $0.name == p })?.value, let dest = URL(string: v), ["http", "https"].contains(dest.scheme) { return dest }
        }
        return nil
    }
}

enum UrlSafety {
    private static let brands = ["google", "youtube", "facebook", "instagram", "whatsapp", "twitter", "linkedin", "microsoft", "outlook", "office", "apple", "icloud", "amazon", "paypal", "netflix", "github", "dropbox", "adobe", "ebay", "yahoo", "wikipedia", "reddit", "spotify", "binance", "coinbase", "tiktok", "telegram", "discord", "steam", "chase", "wellsfargo", "bankofamerica", "hbl", "meezan", "easypaisa", "jazzcash", "alfalah", "daraz", "foodpanda", "anthropic", "openai"]
    private static let confusable: [Character: Character] = ["а": "a", "е": "e", "о": "o", "р": "p", "с": "c", "х": "x", "у": "y", "і": "i", "ј": "j", "ѕ": "s", "ο": "o", "ν": "v", "α": "a", "ρ": "p", "τ": "t", "ι": "i", "κ": "k", "ı": "i", "0": "o", "1": "l", "5": "s"]
    private static let twoLevel: Set<String> = ["co.uk", "org.uk", "ac.uk", "gov.uk", "com.au", "net.au", "org.au", "co.in", "co.jp", "com.br", "co.za", "com.cn", "com.tr", "co.nz", "com.sg", "com.hk", "com.pk", "net.pk", "org.pk", "edu.pk", "gov.pk", "com.mx"]

    static func registrable(_ host: String) -> String {
        let p = host.lowercased().split(separator: ".").map(String.init)
        if p.count <= 2 { return host.lowercased() }
        let l2 = p.suffix(2).joined(separator: ".")
        return twoLevel.contains(l2) && p.count >= 3 ? p.suffix(3).joined(separator: ".") : l2
    }

    private static func lev(_ a: [Character], _ b: [Character]) -> Int {
        var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { d[i][0] = i }; for j in 0...b.count { d[0][j] = j }
        if a.isEmpty || b.isEmpty { return max(a.count, b.count) }
        for i in 1...a.count { for j in 1...b.count { d[i][j] = min(d[i-1][j] + 1, d[i][j-1] + 1, d[i-1][j-1] + (a[i-1] == b[j-1] ? 0 : 1)) } }
        return d[a.count][b.count]
    }

    /// Returns human-readable warnings for punycode, mixed scripts and brand look-alikes.
    static func analyse(host: String) -> [String] {
        var out: [String] = []
        let unicode = host.split(separator: ".").map { String($0).hasPrefix("xn--") ? (String($0).removingPercentEncoding ?? String($0)) : String($0) }.joined(separator: ".")
        if host.split(separator: ".").contains(where: { $0.hasPrefix("xn--") }) { out.append("This address uses international characters, which attackers use to imitate real sites.") }
        let scripts = Set(unicode.unicodeScalars.filter { CharacterSet.letters.contains($0) }.map { s -> String in
            switch s.value { case 0x0400...0x04FF: return "cyrillic"; case 0x0370...0x03FF: return "greek"; case 0x0530...0x058F: return "armenian"; case 0x0600...0x06FF: return "arabic"; case 0...0x024F: return "latin"; default: return "other" } })
        if scripts.count > 1 { out.append("The address mixes writing systems (\(scripts.sorted().joined(separator: ", "))), a common sign of an imitation site.") }
        let label = registrable(unicode).split(separator: ".").first.map(String.init) ?? ""
        let sk = String(label.lowercased().map { confusable[$0] ?? $0 }).replacingOccurrences(of: "-", with: "")
        for b in brands {
            if label == b { break }
            if sk == b || (b.count >= 7 && sk.count >= 7 && lev(Array(sk), Array(b)) == 1) { out.append("“\(unicode)” looks like “\(b)”. Check the address before entering anything."); break }
        }
        return out
    }

    static let risky: Set<String> = ["apk", "exe", "msi", "bat", "cmd", "scr", "com", "pif", "jar", "vbs", "js", "wsf", "ps1", "dmg", "pkg", "app", "sh", "lnk", "iso", "reg", "hta", "command", "workflow"]
    static func riskyDownload(name: String, url: String) -> [String] {
        var out: [String] = []
        let parts = name.lowercased().split(separator: ".").map(String.init)
        let ext = parts.last ?? ""
        if risky.contains(ext) { out.append("“.\(ext)” files can run code on your device.") }
        if parts.count > 2, ["pdf", "doc", "docx", "jpg", "png", "txt"].contains(parts[parts.count - 2]), risky.contains(ext) { out.append("The name pretends to be a document but is really an app file.") }
        if url.hasPrefix("http://") { out.append("The download is not encrypted (HTTP).") }
        return out
    }
}

// MARK: - Page scripts (identical logic to Android; report to native only when an API result was altered)

enum ShieldScripts {
    static func pageScript(_ t: ShieldToggles, s: ShieldSettings, seed: String) -> String {
        func q(_ x: String) -> String { (try? String(data: JSONSerialization.data(withJSONObject: [x], options: []), encoding: .utf8)).flatMap { String($0.dropFirst().dropLast()) } ?? "\"\"" }
        let off = s.siteOff.map { q($0) }.joined(separator: ",")
        let cfg = "{\"seed\":\(q(seed)),\"off\":[\(off)],\"canvas\":\(t.fpCanvas),\"webgl\":\(t.fpWebgl),\"audio\":\(t.fpAudio),\"fonts\":\(t.fpFonts),\"apis\":\(t.fpApis),\"gpc\":\(s.gpc),\"dnt\":\(s.dnt),\"rtc\":\(q(s.webRtc)),\"ref\":\(q(t.referrer)),\"consent\":\(t.consent),\"cosmetic\":\(t.cosmeticAds)}"
        return template.replacingOccurrences(of: "__CONFIG__", with: cfg)
    }

    /// "Do not sell or share my data": just the Global Privacy Control signal, used when the tracker shield is switched off.
    static func gpcScript(_ s: ShieldSettings) -> String {
        func quote(_ h: String) -> String {
            guard let d = try? JSONSerialization.data(withJSONObject: [h], options: []), let j = String(data: d, encoding: .utf8) else { return "\"\"" }
            return String(j.dropFirst().dropLast())
        }
        let off = s.siteOff.map(quote).joined(separator: ",")
        return "(function(){try{var off=[\(off)];if(off.indexOf(location.hostname)>=0)return;Object.defineProperty(Navigator.prototype,'globalPrivacyControl',{get:function(){return true;},configurable:true});}catch(e){}})();"
    }

    /// Default text zoom for every site (percent). Runs at page start and again once the page has been parsed.
    static func zoomScript(_ percent: Int) -> String {
        let p = min(max(percent, 50), 300)
        return "(function(){function f(){try{var e=document.documentElement;if(e){e.style.webkitTextSizeAdjust='\(p)%';e.style.textSizeAdjust='\(p)%';}}catch(x){}}f();document.addEventListener('DOMContentLoaded',f);})();"
    }

    /// Reads the page's colour: the theme-color meta tag, else the page background. Returns "" when the page has none.
    static let pageColorScript = """
    (function(){try{var m=document.querySelector('meta[name="theme-color"]');var c=m&&m.content;var t=function(x){return !x||x==='transparent'||x==='rgba(0, 0, 0, 0)'};if(t(c)){c=getComputedStyle(document.body||document.documentElement).backgroundColor}if(t(c)){c=getComputedStyle(document.documentElement).backgroundColor}return t(c)?'':c}catch(e){return ''}})()
    """

    static let credentialScript = #"""
    (function(){try{ if(window.top!==window) return;
    function send(f){try{var pw=f.querySelector('input[type=password]'); if(!pw||!pw.value) return;
     var u=f.querySelector('input[type=email],input[autocomplete=username],input[name*=user i],input[name*=login i],input[type=text]');
     window.webkit.messageHandlers.tbShield.postMessage('cred|'+JSON.stringify({origin:location.origin,user:u?u.value:'',pass:pw.value}));}catch(e){}}
    document.addEventListener('submit',function(e){send(e.target)},true);
    document.addEventListener('click',function(e){var b=e.target&&e.target.closest&&e.target.closest('button,input[type=submit]'); if(b&&b.form) send(b.form)},true);
    }catch(e){}})();
    """#

    static func fill(user: String, pass: String) -> String {
        func q(_ x: String) -> String { (try? String(data: JSONSerialization.data(withJSONObject: [x]), encoding: .utf8)).flatMap { String($0.dropFirst().dropLast()) } ?? "\"\"" }
        return """
        (function(){try{
        function set(el,v){var d=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value');d.set.call(el,v);el.dispatchEvent(new Event('input',{bubbles:true}));el.dispatchEvent(new Event('change',{bubbles:true}));}
        var pw=[].slice.call(document.querySelectorAll('input[type=password]')).filter(function(e){return e.offsetParent!==null})[0]; if(!pw) return 'nofield';
        var scope=pw.form||document; var us=[].slice.call(scope.querySelectorAll('input[type=email],input[autocomplete=username],input[type=text]')).filter(function(e){return e.offsetParent!==null});
        var u=us.filter(function(e){return e.compareDocumentPosition(pw)&Node.DOCUMENT_POSITION_FOLLOWING}).pop()||us[0];
        if(u&&\(q(user))) set(u,\(q(user))); set(pw,\(q(pass))); return 'ok';}catch(e){return 'error'}})()
        """
    }

    private static let template = #"""
    (function(){try{
    var C=__CONFIG__; var H=location.hostname; if(C.off.indexOf(H)>=0) return;
    function post(k){try{window.webkit.messageHandlers.tbShield.postMessage('ev|'+k);}catch(e){}}
    var done={}; function once(k){if(!done[k]){done[k]=1;post(k);}}
    function hash(s){var x=2166136261;for(var i=0;i<s.length;i++){x^=s.charCodeAt(i);x=Math.imul(x,16777619);}return x>>>0;}
    var st=hash(C.seed+'|'+H); function rnd(){st=(Math.imul(st,1664525)+1013904223)>>>0;return st/4294967296;}
    function def(o,p,g){try{Object.defineProperty(o,p,{get:g,configurable:true});}catch(e){}}
    if(C.gpc){def(Navigator.prototype,'globalPrivacyControl',function(){return true;});}
    if(C.dnt){def(Navigator.prototype,'doNotTrack',function(){return '1';});}
    if(C.canvas){
     var gid=CanvasRenderingContext2D.prototype.getImageData;
     var noisy=function(im){var d=im.data;for(var i=0;i<d.length;i+=4){if(rnd()<0.02){d[i]=(d[i]+(rnd()<0.5?1:-1))&255;}}return im;};
     CanvasRenderingContext2D.prototype.getImageData=function(){var r=gid.apply(this,arguments);once('fpCanvas');return noisy(r);};
     var copy=function(cv){var c=document.createElement('canvas');c.width=cv.width;c.height=cv.height;var x=c.getContext('2d');x.drawImage(cv,0,0);var im=gid.call(x,0,0,c.width||1,c.height||1);noisy(im);x.putImageData(im,0,0);return c;};
     var tdu=HTMLCanvasElement.prototype.toDataURL;
     HTMLCanvasElement.prototype.toDataURL=function(){try{if(this.width*this.height>4000000)return tdu.apply(this,arguments);var c=copy(this);once('fpCanvas');return tdu.apply(c,arguments);}catch(e){return tdu.apply(this,arguments);}};
     var tb=HTMLCanvasElement.prototype.toBlob;
     HTMLCanvasElement.prototype.toBlob=function(){try{if(this.width*this.height>4000000)return tb.apply(this,arguments);var c=copy(this);once('fpCanvas');return tb.apply(c,arguments);}catch(e){return tb.apply(this,arguments);}};
    }
    if(C.webgl){
     [window.WebGLRenderingContext,window.WebGL2RenderingContext].forEach(function(G){ if(!G) return;
      var gp=G.prototype.getParameter;
      G.prototype.getParameter=function(p){if(p===37445){once('fpWebgl');return 'Apple Inc.';} if(p===37446){once('fpWebgl');return 'Apple GPU';} return gp.apply(this,arguments);};
      var rp=G.prototype.readPixels;
      G.prototype.readPixels=function(){var r=rp.apply(this,arguments);try{var b=arguments[6];if(b&&b.length){for(var i=0;i<b.length;i+=4){if(rnd()<0.02){b[i]=(b[i]+1)&255;}}once('fpWebgl');}}catch(e){}return r;};
     });
    }
    if(C.audio){
     if(window.AnalyserNode){['getFloatFrequencyData','getFloatTimeDomainData'].forEach(function(m){var o=AnalyserNode.prototype[m];AnalyserNode.prototype[m]=function(a){o.apply(this,arguments);try{for(var i=0;i<a.length;i++){a[i]+=(rnd()-0.5)*1e-5;}once('fpAudio');}catch(e){}};});}
     if(window.AudioBuffer){var gc=AudioBuffer.prototype.getChannelData;var seen=new WeakSet();
      AudioBuffer.prototype.getChannelData=function(){var d=gc.apply(this,arguments);try{if(!seen.has(d)){seen.add(d);for(var i=0;i<d.length;i+=50){d[i]+=(rnd()-0.5)*1e-7;}once('fpAudio');}}catch(e){}return d;};}
    }
    if(C.fonts){
     try{if(document.fonts){document.fonts.check=function(){once('fpFonts');return true;};}}catch(e){}
     try{var mt=CanvasRenderingContext2D.prototype.measureText;CanvasRenderingContext2D.prototype.measureText=function(){var m=mt.apply(this,arguments);once('fpFonts');return {width:m.width+(rnd()-0.5)*0.02,actualBoundingBoxLeft:m.actualBoundingBoxLeft,actualBoundingBoxRight:m.actualBoundingBoxRight,actualBoundingBoxAscent:m.actualBoundingBoxAscent,actualBoundingBoxDescent:m.actualBoundingBoxDescent};};}catch(e){}
    }
    if(C.apis){
     def(Navigator.prototype,'hardwareConcurrency',function(){once('fpApi');return 4;});
     def(Navigator.prototype,'deviceMemory',function(){once('fpApi');return 8;});
     def(Navigator.prototype,'languages',function(){once('fpApi');return Object.freeze([navigator.language]);});
    }
    if(C.rtc!=='default'){var Orig=window.RTCPeerConnection;
     if(Orig){ if(C.rtc==='off'){window.RTCPeerConnection=undefined;window.webkitRTCPeerConnection=undefined;once('webrtc');}
      else{var P=function(cfg,c){cfg=cfg||{};cfg.iceTransportPolicy='relay';return new Orig(cfg,c);};P.prototype=Orig.prototype;P.generateCertificate=Orig.generateCertificate;window.RTCPeerConnection=P;window.webkitRTCPeerConnection=P;once('webrtc');}}}
    function onHead(fn){if(document.head){fn(document.head);return;}var mo=new MutationObserver(function(){if(document.head){mo.disconnect();fn(document.head);}});mo.observe(document.documentElement,{childList:true});}
    if(C.ref&&C.ref!=='default'){onHead(function(h){var m=document.createElement('meta');m.name='referrer';m.content=C.ref;h.insertBefore(m,h.firstChild);});}
    var CONSENT='#onetrust-banner-sdk,#onetrust-consent-sdk,#CybotCookiebotDialog,#CybotCookiebotDialogBodyUnderlay,.qc-cmp2-container,#truste-consent-track,.cc-window,.cc-banner,#cookie-law-info-bar,#didomi-host,.fc-consent-root,#usercentrics-root,.osano-cm-window,#cookiescript_injected,.cmplz-cookiebanner,#cookie-notice,.cookie-consent,#gdpr-cookie-message,div[id^=sp_message_container],#cmpbox,#cmpwrapper,.iubenda-cs-container';
    var ADS='ins.adsbygoogle,.adsbygoogle,[id^=google_ads_iframe],[id^=div-gpt-ad],.ad-banner,.ad-container,.advert,[aria-label=Advertisement],[data-ad-slot],.sponsored-ad';
    function hideStyle(sel,key){onHead(function(h){var s=document.createElement('style');s.textContent=sel+'{display:none!important}';h.appendChild(s);});
     function chk(){try{if(document.querySelector(sel)){once(key);}}catch(e){}}
     document.addEventListener('DOMContentLoaded',chk);window.addEventListener('load',function(){setTimeout(chk,800);});}
    if(C.consent){hideStyle(CONSENT,'consentHidden');onHead(function(h){var s=document.createElement('style');s.textContent='html,body{overflow:auto!important;position:static!important}';h.appendChild(s);});}
    if(C.cosmetic){hideStyle(ADS,'adsHidden');}
    }catch(e){}})();
    """#
}

// MARK: - Content rule list (ads, trackers, social, third-party cookies, HTTPS upgrade)

enum ContentRules {
    static let adHosts = ["adservice.google.com", "googlesyndication.com", "ads.yahoo.com", "advertising.com", "adform.net", "adsafeprotected.com", "serving-sys.com", "smartadserver.com", "teads.tv", "media.net", "revcontent.com", "mgid.com", "zedo.com", "adcolony.com", "applovin.com", "inmobi.com", "indexww.com", "33across.com", "bidswitch.net", "contextweb.com", "lijit.com", "sovrn.com", "spotx.tv", "adroll.com", "amazon-adsystem.com", "popads.net", "propellerads.com", "exoclick.com", "juicyads.com", "trafficjunky.net", "adsterra.com"]
    static let socialHosts = ["connect.facebook.net", "facebook.net", "pixel.facebook.com", "platform.twitter.com", "syndication.twitter.com", "platform.linkedin.com", "snap.licdn.com", "assets.pinterest.com", "ct.pinterest.com", "analytics.tiktok.com", "sc-static.net", "tr.snapchat.com", "platform.instagram.com", "widgets.sharethis.com", "addthis.com", "disqus.com"]

    private static func rule(_ host: String, _ action: [String: Any]) -> [String: Any] {
        ["trigger": ["url-filter": "^https?://([^/]+\\.)?\(host.replacingOccurrences(of: ".", with: "\\."))[:/]", "load-type": ["third-party"]], "action": action]
    }

    static func json(_ t: ToggleSet, https: Bool) -> String {
        var rules: [[String: Any]] = []
        if t.trackers { rules += TrackerRules.hosts.map { rule($0, ["type": "block"]) } }
        if t.ads { rules += adHosts.map { rule($0, ["type": "block"]) } }
        if t.social { rules += socialHosts.map { rule($0, ["type": "block"]) } }
        if t.thirdPartyCookies { rules.append(["trigger": ["url-filter": ".*", "load-type": ["third-party"]], "action": ["type": "block-cookies"]]) }
        if https { rules.append(["trigger": ["url-filter": "^http://(?!localhost|127\\.|10\\.|192\\.168\\.)[^/]+", "resource-type": ["image", "style-sheet", "script", "font", "raw", "media", "svg-document"]], "action": ["type": "make-https"]]) }
        let data = (try? JSONSerialization.data(withJSONObject: rules)) ?? Data("[]".utf8)
        return String(data: data, encoding: .utf8) ?? "[]"
    }
    struct ToggleSet { var trackers: Bool; var ads: Bool; var social: Bool; var thirdPartyCookies: Bool }
}

// MARK: - Credential vault (Keychain + Face ID / Touch ID / device passcode)

struct Credential: Codable, Identifiable, Hashable {
    var id: String; var origin: String; var username: String; var password: String; var note = ""; var created: Int64 = 0; var updated: Int64 = 0
}

enum Vault {
    private static let service = "com.thebrowser.vault"

    /// Authenticates with biometrics, falling back to the device passcode. If the device has no passcode nothing can be protected, so this reports false.
    static func authenticate(reason: String) async -> Bool {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { return false }
        return (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    static var isAvailable: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    private static func base(_ account: String? = nil) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        if let account { q[kSecAttrAccount as String] = account }
        return q
    }

    /// Items are device-only and unlocked-only; reading them in the app additionally requires the authentication above.
    static func save(_ c: Credential) {
        var item = c; item.updated = nowMillis(); if item.created == 0 { item.created = item.updated }
        guard let data = try? JSONEncoder().encode(item) else { return }
        SecItemDelete(base(c.id) as CFDictionary)
        var add = base(c.id)
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        add[kSecAttrLabel as String] = c.origin           // origin is searchable without decrypting passwords
        add[kSecAttrSynchronizable as String] = false     // never silently synced
        SecItemAdd(add as CFDictionary, nil)
    }

    static func all() -> [Credential] {
        var q = base(); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitAll
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let arr = out as? [Data] else { return [] }
        return arr.compactMap { try? JSONDecoder().decode(Credential.self, from: $0) }
    }

    static func hasCredential(for origin: String) -> Bool {
        var q = base(); q[kSecAttrLabel as String] = origin; q[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(q as CFDictionary, nil) == errSecSuccess
    }

    static func delete(_ id: String) { SecItemDelete(base(id) as CFDictionary) }
    static func wipe() { SecItemDelete(base() as CFDictionary) }

    static func strength(_ pw: String) -> Int {
        let common: Set<String> = ["password", "123456", "12345678", "qwerty", "abc123", "111111", "letmein", "welcome", "admin", "iloveyou", "pakistan"]
        if pw.isEmpty || common.contains(pw.lowercased()) { return 0 }
        var pool = 0
        if pw.contains(where: { $0.isLowercase }) { pool += 26 }; if pw.contains(where: { $0.isUppercase }) { pool += 26 }
        if pw.contains(where: { $0.isNumber }) { pool += 10 }; if pw.contains(where: { !$0.isLetter && !$0.isNumber }) { pool += 32 }
        let bits = Double(pw.count) * log2(Double(max(pool, 1)))
        return bits < 28 ? 0 : bits < 40 ? 1 : bits < 60 ? 2 : bits < 80 ? 3 : 4
    }

    static func generate(length: Int = 20) -> String {
        let pools = ["abcdefghijkmnopqrstuvwxyz", "ABCDEFGHJKLMNPQRSTUVWXYZ", "23456789", "!@#$%^&*-_=+?"]
        var chars = (0..<max(12, length)).map { _ in pools.randomElement()!.randomElement()! }
        for (i, p) in pools.enumerated() { chars[i] = p.randomElement()! }
        return String(chars.shuffled())
    }
}