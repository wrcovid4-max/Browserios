import Foundation

/// Google Docs focus mode (the same script as Android): once you start typing, the Docs toolbars go away; ☰ brings them back.
enum DocsFocus {
    static func applies(to url: String) -> Bool {
        guard let c = URLComponents(string: url) else { return false }
        return c.host == "docs.google.com" && c.path.hasPrefix("/document")
    }

    static let script = #"(function(){if(window.__tbDocs)return;window.__tbDocs=true;var css=document.createElement('style');document.head.appendChild(css);var btn=document.createElement('div');btn.textContent='\u2630';btn.style.cssText='position:fixed;top:6px;right:6px;z-index:2147483647;background:rgba(32,33,36,.72);color:#fff;font:600 18px sans-serif;padding:8px 12px;border-radius:18px;display:none';document.documentElement.appendChild(btn);var hidden=false;function post(m){try{window.webkit.messageHandlers.tbShield.postMessage('docs|'+m);}catch(e){}}function hide(h){if(h===hidden)return;hidden=h;css.textContent=h?'#docs-chrome,#docs-header,#docs-toolbar-wrapper,#docs-menubars,#docs-titlebar-container,.docs-ruler-container,#docs-branding-container{display:none!important}.kix-appview-editor{top:0!important}':'';btn.style.display=h?'block':'none';setTimeout(function(){window.dispatchEvent(new Event('resize'));},60);post(h?'typing':'idle');}btn.addEventListener('click',function(){hide(false);});function onKey(e){if(e.ctrlKey||e.metaKey||e.altKey)return;var k=e.key;if(k&&(k.length===1||k==='Enter'||k==='Backspace'||k==='Delete'||k==='Process'||k==='Unidentified'))hide(true);}function wire(){var f=document.querySelector('.docs-texteventtarget-iframe');if(f&&f.contentDocument&&!f.__tb){f.__tb=1;['keydown','beforeinput','input'].forEach(function(t){f.contentDocument.addEventListener(t,function(e){if(t==='keydown')onKey(e);else hide(true);},true);});}}setInterval(wire,1500);wire();document.addEventListener('keydown',onKey,true);})()"#
}
