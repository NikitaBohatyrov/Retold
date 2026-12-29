import Domain
import Foundation

/// Writes a book as one HTML file that opens in any browser, with pages to swipe. It loads nothing from the network
/// and holds no recording, id or time.
public nonisolated struct WebExporter: Sendable {
    public init() {}

    public func export(_ book: Book, photo: Data?, to folder: URL = .temporaryDirectory) throws -> URL {
        let url = folder.appending(path: FileName.make(book.title, extension: "html"))
        try Data(html(book, photo: photo).utf8).write(to: url, options: .atomic)
        return url
    }

    func html(_ book: Book, photo: Data?) -> String {
        let image = photo.map { "<img alt=\"\" src=\"data:image/jpeg;base64,\($0.base64EncodedString())\">" } ?? ""
        let chapters = book.acts.filter { !$0.passages.isEmpty }.map { act in
            let paragraphs = act.passages.flatMap { $0.text.split(whereSeparator: \.isNewline) }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                .map { "<p>\(escaped($0))</p>" }
            return "<section><h2>\(escaped(act.title))</h2>\n\(paragraphs.joined(separator: "\n"))</section>"
        }
        return """
        <!doctype html>
        <html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <meta http-equiv="Content-Security-Policy"
          content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
        <title>\(escaped(book.title))</title>
        <style>\(Self.css(cloth: book.cover))</style></head>
        <body><main id="book"><header><div>\(image)<h1>\(escaped(book.title))</h1>\
        <address>\(escaped(book.author))</address></div></header>
        \(chapters.joined(separator: "\n"))
        </main><script>\(Self.script)</script></body></html>
        """
    }

    private func escaped(_ text: String) -> String {
        text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
            .replacing("\"", with: "&quot;")
    }

    private static func css(cloth: CoverStyle) -> String {
        let color = switch cloth {
        case .oxblood: "#7b2436"
        case .marigold: "#a97218"
        case .moss: "#4f5b3a"
        case .dusk: "#33415c"
        case .walnut: "#4a3329"
        }
        return """
        :root{--paper:#f8f5ef;--ink:#2e211c;--side:max(28px,calc(50vw - 17em))}
        @media(prefers-color-scheme:dark){:root{--paper:#1f1a18;--ink:#ede4da}}
        *{box-sizing:border-box}html,body{margin:0;height:100%;overflow:hidden;background:var(--paper);color:var(--ink)}
        body{font:1.15rem/1.6 ui-serif,"New York",Georgia,serif;touch-action:pan-y}
        main{height:100dvh;padding:48px var(--side);columns:auto calc(100vw - 2*var(--side));
          column-gap:calc(2*var(--side));transition:transform .35s ease;outline:none}
        @media(prefers-reduced-motion:reduce){main{transition:none}}
        header,section{break-before:column}header{height:100%;display:grid;place-items:center}
        header div{width:min(100%,calc(62dvh));aspect-ratio:148/210;background:\(color);color:#faf0db;
          padding:9% 9% 9% 17%;
          display:flex;flex-direction:column;align-items:center;justify-content:center;gap:1.2rem;text-align:center;
          border-radius:4px;box-shadow:0 10px 28px #0005;position:relative}
        header div::before{content:"";position:absolute;inset:4% auto 4% 5%;border-left:3px dashed #ebb04e}
        img{width:80%;aspect-ratio:10/11;object-fit:cover}h1{font-size:1.9rem;font-weight:500;line-height:1.2;margin:0}
        address{font-style:normal}h2{font-size:1.75rem;font-weight:400;line-height:1.25;margin:12dvh 0 2rem}
        p{margin:0;text-indent:1em;orphans:2;widows:2}h2+p{text-indent:0}
        """
    }

    private static let script = """
    const b=document.getElementById('book');let n=0,x=null;b.tabIndex=0;
    const last=()=>Math.round(b.scrollWidth/innerWidth)-1;
    const go=(i)=>{n=Math.max(0,Math.min(last(),i));b.style.transform='translateX('+(-n*innerWidth)+'px)'};
    addEventListener('keydown',e=>{if(e.key==='ArrowRight'||e.key===' ')go(n+1);if(e.key==='ArrowLeft')go(n-1)});
    addEventListener('pointerdown',e=>{x=e.clientX});
    addEventListener('pointerup',e=>{if(x===null)return;const d=e.clientX-x;x=null;
      if(Math.abs(d)>40)go(n+(d<0?1:-1));else if(String(getSelection())==='')go(n+(e.clientX>innerWidth/2?1:-1))});
    addEventListener('resize',()=>go(n));b.focus();
    """
}
