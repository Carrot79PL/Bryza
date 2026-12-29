import Cocoa

let gameName = "Bryza", gameLine = "zjazd na longboardzie"

// MARK: barwy interfejsu – biel, a kolor tylko tam, gdzie coś znaczy
enum Ink {
    static func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(red: r, green: g, blue: b, alpha: a) }
    static let navy = c(0.04,0.13,0.38), white = NSColor.white, line = c(1,1,1,0.45), thin = c(1,1,1,0.22), cap = c(0.04,0.13,0.38,0.35), under = c(0.04,0.13,0.38,0.35), gold = c(1,0.86,0.46), red = c(1,0.62,0.58), green = c(0.72,1,0.76)
}

// MARK: klocki – napisy z miękkim cieniem, cienkie linie; każdy napis rysowany jest raz, a potem tylko pokazywany
final class Panels {
    let root = CALayer(), under = CALayer(), over = CALayer(); var H: CGFloat = 0
    struct Hit { var r: CGRect; var hover: () -> Void; var tap: (CGFloat) -> Void }
    var hits: [Hit] = []; private var bs: [(CAShapeLayer,String)] = [], ts: [(CALayer,String)] = [], bi = 0, ti = 0
    nonisolated(unsafe) private static var sizes: [String: CGSize] = [:]
    private static let no: [String: CAAction] = ["sublayers": NSNull(),"opacity": NSNull(),"position": NSNull(),"bounds": NSNull(),"transform": NSNull(),"path": NSNull(),"hidden": NSNull(),"contents": NSNull(),"fillColor": NSNull(),"strokeColor": NSNull(),"lineWidth": NSNull()]
    init() { for l in [root,under,over] { l.actions = Panels.no }; root.addSublayer(under); root.addSublayer(over) }
    func begin(_ h: CGFloat) { H = h; bi = 0; ti = 0; ii = 0; hits = [] }
    func end() { for i in bi..<max(bi,bs.count) where !bs[i].0.isHidden { bs[i].0.isHidden = true }; for i in ti..<max(ti,ts.count) where !ts[i].0.isHidden { ts[i].0.isHidden = true }; for i in ii..<max(ii,imgs.count) where !imgs[i].isHidden { imgs[i].isHidden = true } }
    // linia łamana i obrazek o zaokrąglonych rogach
    var imgs: [CALayer] = [], ii = 0
    func raw(_ p: CGPath, _ lw: CGFloat, _ a: CGFloat) { if bi == bs.count { let l = CAShapeLayer(); l.actions = Panels.no; under.addSublayer(l); bs.append((l,"")) }; let l = bs[bi].0; bs[bi].1 = "linia"; l.path = p; l.position = .zero; l.fillColor = nil; l.strokeColor = .white; l.lineWidth = lw; l.lineJoin = .round; l.opacity = Float(a); if l.isHidden { l.isHidden = false }; bi += 1 }
    func pic(_ i: CGImage, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ a: CGFloat) { if ii == imgs.count { let l = CALayer(); l.actions = Panels.no; l.masksToBounds = true; l.contentsGravity = .resizeAspectFill; under.addSublayer(l); imgs.append(l) }; let l = imgs[ii]; l.frame = CGRect(x: x, y: H-y-h, width: w, height: h); l.cornerRadius = r; l.contents = i; l.opacity = Float(a); if l.isHidden { l.isHidden = false }; ii += 1 }
    private func string(_ t: String, _ s: CGFloat, _ w: NSFont.Weight, _ track: CGFloat, _ c: NSColor) -> NSAttributedString { NSAttributedString(string: t, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: s, weight: w), .foregroundColor: c, .kern: track*s]) }
    func size(_ t: String, _ s: CGFloat, _ w: NSFont.Weight = .medium, _ track: CGFloat = 0) -> CGSize { let t = L(t), k = "\(t)|\(s)|\(w.rawValue)|\(track)"; if let q = Panels.sizes[k] { return q }; if Panels.sizes.count > 3000 { Panels.sizes = [:] }; let z = string(t,s,w,track,Ink.white).size(), q = CGSize(width: ceil(z.width-track*s), height: ceil(z.height)); Panels.sizes[k] = q; return q }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ fill: NSColor?, r: CGFloat = 0, line: NSColor? = nil, lw: CGFloat = 0, alpha: CGFloat = 1) {
        if bi == bs.count { let l = CAShapeLayer(); l.actions = Panels.no; under.addSublayer(l); bs.append((l,"")) }; let l = bs[bi].0, w = max(0.5,w), k = "\(w)|\(h)|\(r)"
        if bs[bi].1 != k { bs[bi].1 = k; let R = min(r,min(w,h)/2); l.path = CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: R, cornerHeight: R, transform: nil) }
        l.position = CGPoint(x: x, y: H-y-h); l.fillColor = fill?.cgColor; l.strokeColor = line?.cgColor; l.lineWidth = lw; l.opacity = Float(alpha); if l.isHidden { l.isHidden = false }; bi += 1 }
    @discardableResult func text(_ t: String, _ x: CGFloat, _ y: CGFloat, _ s0: CGFloat, _ w: NSFont.Weight = .medium, _ c: NSColor = Ink.white, align: CGFloat = 0, track: CGFloat = 0, alpha: CGFloat = 1, fit: CGFloat = 0, zoom: CGFloat = 1, shade: Bool = true) -> CGFloat {
        let t = L(t); var s = s0, z = size(t,s,w,track); if fit > 0 && z.width > fit { s = max(6,(s0*fit/z.width*4).rounded(.down)/4); z = size(t,s,w,track) }
        if ti == ts.count { let l = CALayer(); l.actions = Panels.no; over.addSublayer(l); ts.append((l,"")) }
        let l = ts[ti].0, pad = ceil(12+s*0.22), W = z.width+2*pad, h = z.height+2*pad, S = Label.scale, k = "\(t)|\(s)|\(w.rawValue)|\(track)|\(shade)|\(ObjectIdentifier(c).hashValue)"
        if ts[ti].1 != k { ts[ti].1 = k; let g = CGContext(data: nil, width: max(1,Int(W*S)), height: max(1,Int(h*S)), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; g.scaleBy(x: S, y: S); NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false); let a = string(t,s,w,track,c), at = NSPoint(x: pad, y: pad)
            if shade { g.setShadow(offset: CGSize(width: 0, height: -S), blur: (5+s*0.10)*S, color: Ink.navy.withAlphaComponent(0.85).cgColor); a.draw(at: at); g.setShadow(offset: .zero, blur: 2.2*S, color: Ink.navy.withAlphaComponent(0.75).cgColor) }; a.draw(at: at); NSGraphicsContext.restoreGraphicsState(); l.contents = g.makeImage() }
        let q = zoom; l.frame = CGRect(x: x-(z.width*align+pad)*q, y: H-y-h*q/2, width: W*q, height: h*q); l.opacity = Float(alpha); if l.isHidden { l.isHidden = false }; ti += 1; return z.width*q }
    // klawisz w cienkiej ramce i opis obok
    @discardableResult func caps(_ q: [(String,String)], _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, align: CGFloat = 0, fit: CGFloat = 0, alpha: CGFloat = 1) -> CGFloat {
        func width(_ u: CGFloat) -> CGFloat { q.map { max(24*u,size($0.0,12*u,.semibold).width+14*u)+8*u+size($0.1,14*u).width }.reduce(0,+)+CGFloat(q.count-1)*24*u }
        var u = u, W = width(u); if fit > 0 && W > fit { u *= fit/W; u = (u*50).rounded(.down)/50; W = width(u) }; var X = x-W*align
        for (k,d) in q { let w = max(24*u,size(k,12*u,.semibold).width+14*u); box(X,y-11.5*u,w,23*u,Ink.cap,r:6*u,line:Ink.line,lw:1,alpha:alpha); text(k,X+w/2,y,12*u,.semibold,align:0.5,alpha:alpha); X += w+8*u; X += text(d,X,y,14*u,alpha:alpha)+24*u }; return W }
}

enum Page { case none, menu, opt, pause, fin, board, edit }

// MARK: wszystkie ekrany i napisy
final class HUD: NSView {
    let kit = Panels(), map = CAShapeLayer(), mapB = CAShapeLayer(), dotMe = CALayer(), dotRi = CALayer(), dim = CALayer(), barT = CALayer(), barB = CALayer(), black = CALayer(), logo = logoLayer(230), edge = CALayer(), low = CAGradientLayer(), top = CAGradientLayer(); var px: CGFloat = 0
    var mp: [CGPoint] = []; weak var game: Game?; weak var ren: Renderer?
    var sel = 0, osel = 0, psel = 0, fsel = 0, res = 0, fps: Float = 0, loading = false, board = false, opt = false, music = true, bs = Settings(), entry: String? = nil, side = 0, half = false, page = Page.none
    var hover: ((Page,Int) -> Void)?, tap: ((Page,Int,Int) -> Void)?; private var fade: CGFloat = 1, last = Page.none, lineX: CGFloat = -1, lineW: CGFloat = 0, big: [CGFloat] = Array(repeating: 0, count: 12); static let still = ProcessInfo.processInfo.environment["BRYZA_SHOT"] != nil
    static let optN = 10
    init(_ f: NSRect, _ g: Game) { game = g; super.init(frame: f); wantsLayer = true; layer!.isOpaque = false; let no: [String: CAAction] = ["position": NSNull(),"hidden": NSNull(),"bounds": NSNull(),"opacity": NSNull(),"path": NSNull(),"transform": NSNull()]
        dim.backgroundColor = Ink.c(0.03,0.11,0.32,0.60).cgColor; for l in [barT,barB,black] { l.backgroundColor = NSColor.black.cgColor }; edge.backgroundColor = NSColor.white.cgColor; edge.isHidden = true
        low.colors = [Ink.c(0.03,0.12,0.36,0.78).cgColor,Ink.c(0.03,0.12,0.36,0.34).cgColor,Ink.c(0.03,0.12,0.36,0).cgColor]; low.startPoint = CGPoint(x: 0.5, y: 0); low.endPoint = CGPoint(x: 0.5, y: 1); top.colors = [Ink.c(0.03,0.12,0.36,0).cgColor,Ink.c(0.03,0.12,0.36,0.30).cgColor]; top.startPoint = low.startPoint; top.endPoint = low.endPoint
        for l in [dim,low,top,black,barT,barB,kit.root,mapB,map,dotRi,dotMe,logo,edge] as [CALayer] { l.actions = no; layer!.addSublayer(l) }; newRoad() }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }
    func newRoad() { guard let g = game else { return }; let R = g.road, xs = R.pos.map(\.x), mn = xs.min()!, L = CGFloat(-R.pos.last!.z); mp = stride(from:0,to:R.pos.count,by:6).map { CGPoint(x: CGFloat(R.pos[$0].x-mn)/L*118, y: CGFloat(-R.pos[$0].z)/L*118) }; let p = CGMutablePath(); p.addLines(between: mp)
        for (m,w,c) in [(mapB,CGFloat(5),Ink.c(0.04,0.13,0.38,0.45)),(map,2,.white)] { m.path = p; m.lineWidth = w; m.strokeColor = c.cgColor; m.fillColor = nil; m.lineJoin = .round; m.lineCap = .round }
        for (d,c) in [(dotRi,Ink.c(1,0.42,0.36)),(dotMe,Ink.c(1,0.80,0.30))] { d.bounds = CGRect(x:0,y:0,width:10,height:10); d.cornerRadius = 5; d.backgroundColor = c.cgColor; d.borderWidth = 1.5; d.borderColor = NSColor.white.cgColor } }
    func t(_ x: Float) -> String { String(format: "%d:%04.1f", Int(x)/60, x-Float(Int(x)/60*60)) }

    static let inks = ["Wyłączona","Cienka","Gruba"], steps: [(Int,CGFloat)] = [(3,1),(2,1),(2,0.85),(1,0.85),(1,0.72),(1,0.62),(0,0.62)]
    var ink = 0 { didSet { ren?.ink = [0,1,2.5][ink] } }
    var fx = 0, step = 0
    var fxName: String { let q = HUD.steps[step], n = { (k: Int) -> String in L(fxs[k].name.prefix(1).uppercased()+fxs[k].name.dropFirst()) }; return fx == 0 ? L("Automatyczne")+" (\(n(q.0).lowercased())\(q.1 < 1 && resos[res].w > 0 ? ", "+L("gęstość")+" \(Int(q.1*100))%" : ""))" : n(fx-1) }

    // przy dwóch graczach każda połowa ma własne napisy; pauza i wyniki zajmują cały ekran
    static func place(_ a: HUD, _ b: HUD, _ box: CGRect, _ g: Game) { let h = g.splitOn && !g.paused && g.phase != .finish, v = g.split == 0; var A = box, B = box; if h { if v { A.size.width = (box.width/2).rounded(); B.origin.x += A.width; B.size.width -= A.width } else { B.size.height = (box.height/2).rounded(); A.origin.y += B.height; A.size.height -= B.height } }
        a.half = h; b.half = h; b.side = 1; if a.frame != A { a.frame = A }; if b.frame != B { b.frame = B }; if b.isHidden == h { b.isHidden = !h }; b.edge.frame = v ? CGRect(x: -1.5, y: 0, width: 3, height: B.height) : CGRect(x: 0, y: B.height-1.5, width: B.width, height: 3) }

    // MARK: wspólne części ekranów
    func hit(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ k: Int, split: CGFloat? = nil) { let p = page; kit.hits.append(Panels.Hit(r: CGRect(x: x, y: y, width: w, height: h), hover: { [weak self] in self?.hover?(p,k) }, tap: { [weak self] X in self?.tap?(p,k,split.map { X < $0 ? -1 : 1 } ?? 1) })) }
    // wybrana pozycja płynnie rośnie, a kreska pod nią przejeżdża
    func grow(_ k: Int, _ on: Bool) -> CGFloat { let a: CGFloat = on ? 1 : 0; big[k] = HUD.still ? a : big[k]+(a-big[k])*0.24; if abs(big[k]-a) < 0.004 { big[k] = a }; return big[k] }
    func underline(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ u: CGFloat) { if lineX < 0 || HUD.still { lineX = x; lineW = w }; lineX += (x-lineX)*0.28; lineW += (w-lineW)*0.28; kit.box(lineX,y,lineW,2.5*u,Ink.white,r:1.2*u) }
    func title(_ s: String, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat, align: CGFloat = 0) { kit.text(L(s).lowercased(),x,y,k,.thin,align:align,track:0.16) }
    func veil(_ W: CGFloat, _ H: CGFloat, _ h: CGFloat, _ t: CGFloat) { low.isHidden = false; low.frame = CGRect(x: 0, y: 0, width: W, height: h); top.isHidden = t <= 0; top.frame = CGRect(x: 0, y: H-t, width: W, height: t) }
    // poziomy rząd działań z kreską pod wybranym
    private func strip(_ q: [(String,Int,String)], _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, on: Int, align: CGFloat = 0) { let gap = 38*u, ws = q.map { kit.size($0.0,18*u,.semibold).width }, W = ws.reduce(0,+)+gap*CGFloat(q.count-1); var X = x-W*align
        for (j,i) in q.enumerated() { let me = i.1 == on; kit.text(i.0,X,y,18*u,.semibold,alpha:me ? 1 : 0.82); if me { underline(X,y+17*u,ws[j],u) }; hit(X-gap/2,y-22*u,ws[j]+gap,44*u,i.1); X += ws[j]+gap } }

    var resName: String { Lp(resos[res].name,"  ")+(fps > 0 ? "  ·  \(Int(fps.rounded())) "+L("kl./s") : "") }
    private func menuPage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let x = 72*u, inf = g.endless; veil(W,H,330*u,0); title(gameName,x-5*u,112*u,104*u); kit.text(gameLine,x+4*u,190*u,18*u,.medium,track:0.22)
        let v = [("Tryb",inf ? "Jazda bez końca" : g.duo ? "Dwóch graczy" : "Wyścig"),("Plansza",stages[g.set.stage].name),("Poziom",Settings.diffs[g.set.diff]),("Trasa",inf ? "bez mety" : len(g.set.len)),(g.two ? "Gracz 1" : "Postać",heroes[g.set.hero].name)]+(g.two ? [("Gracz 2",heroes[g.set.hero2].name)] : []); func id(_ k: Int) -> Int { k == 5 ? 9 : k }
        let big = 30*u, zs = v.indices.map { (0.66+0.34*grow(id($0),sel == id($0))) }, ws = v.enumerated().map { max(kit.size($1.1,big,.semibold).width*zs[$0],56*u) }, sum = ws.reduce(0,+), gap = min(56*u,(W-120*u-sum)/CGFloat(v.count-1)), y = H-152*u; var X = (W-sum-gap*CGFloat(v.count-1))/2
        for (k,q) in v.enumerated() { let on = sel == id(k), live = !(k == 3 && inf), a: CGFloat = live ? (on ? 1 : 0.88) : 0.45, m = X+ws[k]/2; kit.text(q.0,m,y-31*u,13.5*u,.medium,align:0.5,alpha:a*0.92); kit.text(q.1,m,y,big,.semibold,align:0.5,alpha:a,zoom:zs[k]); if on { if live { kit.text("‹",X-19*u,y-2*u,27*u,.regular,align:0.5); kit.text("›",X+ws[k]+19*u,y-2*u,27*u,.regular,align:0.5) }; underline(X-28*u,y+26*u,ws[k]+56*u,u) }; hit(X-gap/2,y-46*u,ws[k]+gap,80*u,id(k),split:m); X += ws[k]+gap }
        let help = [inf ? "Jedziesz, dopóki starczy życia. Krajobraz zmienia się po drodze." : g.duo ? "Dwie osoby na jednym ekranie. Podział ustawisz w Opcjach." : "Zjazd z rywalką do mety.","Pogodę wybierzesz w Opcjach.",inf ? ["Życie wraca najszybciej.","Życie wraca powoli podczas jazdy.","Życie wraca najwolniej."][g.set.diff] : g.duo ? "Wpływa na ruch uliczny i siłę zderzeń." : ["Możesz się wywracać do woli.","3 życia na przejazd.","2 życia i szybsza rywalka."][g.set.diff],inf ? "W tym trybie droga nie ma końca." : "Każda trasa jest losowana od nowa.",g.two ? "Każdy gracz ma inną postać." : inf ? "Kto dziś pojedzie?" : "Rywalkę losuje gra, zawsze inną niż twoja postać.","Pogoda, kamera, obraz, efekty i muzyka.","Najlepsze przejazdy na każdej planszy.","Do zobaczenia!","","Każdy gracz ma inną postać.","Twarz, fryzura, ubrania i kolory. Możesz zapisać sześć postaci."]
        kit.text(L(help[sel])+(sel < 5 && g.best > 0 && !g.duo ? "   "+L("Twój rekord")+": \(inf ? Lnum(Game.km(g.best)) : t(g.best))" : ""),W/2,y+50*u,14*u,.medium,align:0.5,alpha:0.92,fit:W-80*u)
        strip([("Edytor postaci",10,"E"),("Opcje",5,"O"),("Rekordy",6,"T"),("Wyjście",7,"ESC")],x,H-48*u,u,on:sel); let s = loading ? "Losuję trasę…" : "Jedziemy", w = kit.size(s,20*u,.bold).width+64*u, bx = W-x-w; kit.box(bx,H-72*u,w,48*u,Ink.white,r:24*u,alpha:loading ? 0.7 : 1); kit.text(s,bx+w/2,H-48*u,20*u,.bold,Ink.navy,align:0.5,shade:false); if !loading { hit(bx,H-76*u,w,56*u,8) }
        if (sel < 5 || sel == 9) && !loading { kit.text("ENTER",bx-16*u,H-48*u,12.5*u,.semibold,align:1,alpha:0.85) } }
    // opcje jak napisy końcowe filmu: nazwa po lewej stronie osi, wartość po prawej
    private func optPage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let two = g.two, cx = W/2, y0 = 152*u; title("Opcje",W/2,76*u,62*u,align:0.5)
        let v: [(String,String,Bool,String)] = [("Pogoda",g.endless ? "zmienia się sama" : Weather.title(g.weather,g.set.stage),!g.endless,g.endless ? "W jeździe bez końca pogoda płynnie przechodzi jedna w drugą." : g.weather == 0 ? "W każdym przejeździe inna, na każdej planszy." : g.weather == 1 ? "Zwykły wygląd planszy przez cały przejazd." : "Wybrana pogoda trwa cały przejazd."),("Podział ekranu",g.split == 0 ? "Obok siebie" : "Jeden nad drugim",two,two ? "Jak podzielić ekran dla dwóch graczy." : "Działa w trybie „Dwóch graczy”."),(two ? "Kamera gracza 1" : "Kamera",cap(camNames[g.cams[0]]),true,"W trakcie jazdy zmienia ją klawisz V."),("Kamera gracza 2",cap(camNames[g.cams[1]]),two,two ? "W trakcie jazdy zmienia ją klawisz /" : "Działa w trybie „Dwóch graczy”."),("Rozdzielczość",resName,true,"Automatyczna dopasowuje się do okna i mocy komputera."),("Efekty",fxName,true,"Automatyczne pilnują płynnych 60 kl./s."),("Mangowa kreska",HUD.inks[ink],true,"Tuszowy obrys całego obrazu."),("Muzyka",music ? "Włączona" : "Wyłączona",true,"Działa też klawisz M."),("Język",Lang.names[Lang.cur],true,"Język całej gry.")]
        var y = y0; for (k,q) in v.enumerated() { if k == 4 || k == 7 { y += 22*u }; let on = osel == k, z = grow(k,on), a: CGFloat = q.2 ? 0.80+0.20*z : 0.42, zz = 0.80+0.20*z; kit.text(q.0,cx-26*u,y,17*u,.regular,align:1,alpha:a); let vw = kit.text(q.1,cx+26*u,y,25*u,.semibold,align:0,alpha:a,fit:(W/2-70*u)/zz,zoom:zz); if on { if q.2 { kit.text("‹",cx+10*u,y-1.5*u,23*u,.regular,align:0.5); kit.text("›",cx+vw+42*u,y-1.5*u,23*u,.regular,align:0.5) } }; hit(cx-280*u,y-21*u,280*u+max(300*u,vw+60*u),42*u,k,split:cx+26*u+vw/2); y += 42*u }
        y += 22*u; let on = osel == 9, w = kit.text("Wróć",cx,y,21*u,.semibold,align:0.5,alpha:on ? 1 : 0.8); if on { underline(cx-w/2,y+19*u,w,u) } else { lineX = -1 }; hit(cx-90*u,y-22*u,180*u,44*u,9); kit.text(osel < 9 ? v[osel].3 : "Ustawienia zapisują się same.",cx,min(H-60*u,y+58*u),14.5*u,.medium,align:0.5,alpha:0.88) }
    private func len(_ k: Int) -> String { Lnum(Settings.lens[k].components(separatedBy: "  ").map { L($0) }.joined(separator: " ")) }
    // komunikaty w czasie jazdy: „ŚLIZG  +120”, „WYPADEK!  −3”, „Kamera niska”
    private func said(_ s: String) -> String { if s.hasPrefix("Kamera ") { return L("Kamera")+":  "+L(cap(String(s.dropFirst(7)))).lowercased() }; var q = s.components(separatedBy: "  "); q[0] = q[0].components(separatedBy: " + ").map { Lang.cur == 0 ? $0.prefix(1)+$0.dropFirst().lowercased() : L($0) }.joined(separator: " + "); return q.joined(separator: "  ") }
    private func cap(_ s: String) -> String { s.prefix(1).uppercased()+s.dropFirst() }
    private func frame(_ W: CGFloat, _ H: CGFloat, _ e: CGFloat) { let h = (H*0.085*e).rounded(); for l in [barT,barB] { l.isHidden = false }; barT.frame = CGRect(x: 0, y: H-h, width: W, height: h); barB.frame = CGRect(x: 0, y: 0, width: W, height: h) }
    private func pausePage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let y0 = H/2-52*u; title("Pauza",W/2,y0-112*u,82*u,align:0.5); for (k,q) in ["Wróć do jazdy","Opcje","Od nowa","Menu główne","Wyjście z gry"].enumerated() { let on = psel == k, z = 0.80+0.20*grow(k,on), y = y0+CGFloat(k)*50*u, w = kit.text(q,W/2,y,26*u,.semibold,align:0.5,alpha:on ? 1 : 0.82,zoom:z); if on { let f = kit.size(q,26*u,.semibold).width; underline(W/2-f/2,y+22*u,f,u) }; hit(W/2-180*u,y-25*u,360*u,50*u,k); _ = w }
        if !g.two { kit.caps(tricks(false),W/2,H-H*0.085-30*u,u,align:0.5,fit:W-60*u) }
        kit.caps([("V","kamera"),("K","kreska"),("M","muzyka"),("F","pełny ekran")],W/2,H-H*0.0425,min(u,H*0.085/34),align:0.5) }
    static func finItems(_ g: Game) -> [(String,String,Int)] { [("Nowa trasa","N",0),("Ta sama trasa","R",1),("Powtórka","SPACJA",2)]+(g.two ? [] : [("Tablica rekordów","T",3)])+[("Menu główne","Q",4)] }
    private func finPage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let two = g.two, mid = two && g.split == 0, x = mid ? W/2 : 72*u, al: CGFloat = mid ? 0.5 : 0; veil(W,H,330*u,mid ? 170*u : 0); var q: [(String,String,NSColor)] = []
        if two { for (n,k,p,f) in [(1,g.me,g.score,g.won),(2,g.rival,g.side.score,!g.won)] { q.append((L("Gracz")+" \(n)","\(k.done < 0 ? L("nie dojechał") : t(k.done))  ·  \(Int(p)) \(L("pkt"))",f ? Ink.gold : Ink.white)) } }
        else { q.append(g.endless ? ("Dystans",Lnum(Game.km(g.dist)),Ink.white) : g.out ? ("Przejechane","\(Int(g.me.s)) m",Ink.white) : ("Czas",t(g.me.done),Ink.white)); q.append(("Punkty","\(Int(g.score))",Ink.white)); if g.record { q.append(("Wynik","Nowy rekord",Ink.gold)) } else if g.place > 0 { q.append(("Wynik",L("%d. miejsce w tablicy",g.place),Ink.gold)) } }
        let s = two ? L("Wygrywa gracz %d",g.won ? 1 : 2) : g.out ? "Koniec jazdy" : g.won ? "Wygrana" : "Drugie miejsce", ys = H-140*u; title(s,x-(mid ? 0 : 3*u),mid ? 84*u : ys-100*u,(mid ? 58 : g.won ? 88 : 66)*u,align:al)
        if let n = entry { kit.text("Wpisz imię na listę",x,ys-26*u,14*u,align:al,alpha:0.9); let w = 330*u; kit.text(n+(Int(g.clock*2)%2 == 0 ? "|" : " "),x-w*al,ys+6*u,30*u,.semibold,fit:w); kit.box(x-w*al,ys+31*u,w,2.5*u,Ink.white,r:1.2*u); kit.caps([("ENTER","zapisz"),("ESC","pomiń")],x,H-48*u,u,align:al); return }
        let ws = q.map { kit.size($0.1,28*u,.semibold).width }, gap = 54*u, sum = ws.reduce(0,+)+gap*CGFloat(q.count-1); var X = x-sum*al; for (k,q) in q.enumerated() { kit.text(q.0,X,ys-31*u,13.5*u,alpha:0.92); kit.text(q.1,X,ys,28*u,.semibold,q.2); X += ws[k]+gap }
        strip(HUD.finItems(g).enumerated().map { ($1.0,$0,$1.1) },x,H-54*u,u,on:fsel,align:al) }
    private func boardPage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let w = min(W-120*u,900*u), x = (W-w)/2, y0 = 168*u, R = Board5.load(bs.key), inf = bs.len == 3; title("Rekordy",W/2,84*u,62*u,align:0.5)
        let q = [inf ? "Wszystkie krajobrazy" : stages[bs.stage].name,Settings.diffs[bs.diff],len(bs.len)], ws = q.map { kit.size($0,20*u,.semibold).width }; var X = W/2-(ws.reduce(0,+)+2*88*u)/2; for (k,s) in q.enumerated() { kit.text("‹",X-16*u,y0-1.5*u,22*u,.regular,align:0.5); kit.text(s,X,y0,20*u,.semibold); kit.text("›",X+ws[k]+16*u,y0-1.5*u,22*u,.regular,align:0.5); hit(X-36*u,y0-22*u,ws[k]+72*u,44*u,k,split:X+ws[k]/2); X += ws[k]+88*u }
        let c: [CGFloat] = [0.012,0.07,0.25,0.42,0.66,0.86].map { x+w*$0 }; for (j,s) in ["",inf ? "Dystans" : "Czas","Punkty","Imię","Postać","Data"].enumerated() where !s.isEmpty { kit.text(s,c[j],y0+56*u,13.5*u,alpha:0.85) }; let f = DateFormatter(); f.dateFormat = "d.MM.yyyy"; kit.box(x,y0+74*u,w,1,Ink.line)
        for k in 0..<Board5.max { let m = y0+(102+CGFloat(k)*52)*u, no = k >= R.count, a: CGFloat = no ? 0.45 : 1, col = k == 0 && !no ? Ink.gold : Ink.white; kit.text("\(k+1)",c[0],m,22*u,.light,col,align:0.5,alpha:a); kit.box(x,m+26*u,w,1,Ink.thin); if no { kit.text("–",c[1],m,19*u,alpha:a); continue }; let r = R[k]
            for (j,s) in [inf ? Lnum(Game.km(r.t)) : t(r.t),"\(r.s)",r.name.isEmpty ? "–" : r.name,heroes.indices.contains(r.hero) ? heroes[r.hero].name : "–",r.date > 0 ? f.string(from: Date(timeIntervalSince1970: r.date)) : "–"].enumerated() { kit.text(s,c[j+1],m,(j == 4 ? 15 : 20)*u,j == 4 ? .regular : .semibold,col,fit:(j < 4 ? c[j+2] : x+w)-c[j+1]-12*u) } }
        kit.caps([("← →","plansza"),("↑ ↓","poziom i trasa"),("ESC","wróć")],W/2,min(H-34*u,y0+444*u),u,align:0.5) }

    private func tricks(_ two: Bool) -> [(String,String)] { two && side == 0 ? [("SPACJA","skok, potem:"),("A","shove-it"),("D","kickflip"),("W","360 flip"),("S","grab"),("S","na prostej: manual")] : [(two ? "ENTER" : "SPACJA","skok, potem:"),("←","shove-it"),("→","kickflip"),("↑","360 flip"),("↓","grab"),("↓","na prostej: manual")] }

    // MARK: w czasie jazdy – tylko to, co potrzebne, i jak najmniej na środku
    private func ride(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { let me = g.me, d = g.rival.s-me.s, inf = g.endless, hearts = g.set.diff > 0 && !inf && !g.two, x = 28*u; top.isHidden = false; top.opacity = 1; top.frame = CGRect(x: 0, y: H-120*u, width: W, height: 120*u); let tw = kit.text(t(me.done >= 0 ? me.done : g.time),x,38*u,36*u,.light)
        let near = abs(d) < 2, s = inf ? "\(Lnum(Game.km(g.dist)))  ·  \(Lp(g.stream?.gen.env.name(me.s) ?? ""," · "))" : g.two ? (near ? "Łeb w łeb" : d > 0 ? L("Tracisz %d m",Int(d)) : L("Prowadzisz o %d m",Int(-d))) : near ? "Łeb w łeb z rywalką" : d > 0 ? L("Rywalka %d m przed tobą",Int(d)) : L("Rywalka %d m za tobą",Int(-d))
        let sw = kit.text(s,x+1*u,69*u,15*u,.semibold); if hearts { kit.text(String(repeating: "♥", count: max(0,g.lives))+String(repeating: "♡", count: max(0,[0,3,2][g.set.diff]-g.lives)),x+tw+18*u,39*u,20*u,.regular,Ink.red) }
        func meter(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ q: CGFloat, _ c: NSColor) { kit.box(x-1*u,y-1*u,w+2*u,6*u,Ink.under,r:3*u); kit.box(x,y,w,4*u,Ink.line,r:2*u); if q > 0.02 { kit.box(x,y,w*min(1,q),4*u,c,r:2*u) } }
        if inf { let q = CGFloat(max(0,g.life)/100); meter(x+1*u,88*u,180*u,q,q > 0.55 ? Ink.white : q > 0.27 ? Ink.gold : Ink.red) }
        let vw = kit.text("\(Int(me.v*3.6))",x-3*u,H-58*u,66*u,.light), q = CGFloat(min(1,me.v/27)); kit.text("km/h",x+vw+8*u,H-42*u,17*u,.medium); meter(x,H-22*u,150*u,q,q > 0.82 ? Ink.gold : Ink.white)
        let pw = kit.text("\(Int(g.score+g.slidePts))",W-x,H-40*u,38*u,.light,align:1); if g.combo > 1 { let X = W-x-pw-22*u; kit.text("×\(g.combo)",X,H-38*u,25*u,.semibold,Ink.gold,align:1); meter(X-44*u,H-20*u,44*u,CGFloat(clamp(g.comboT/3.5,0,1)),Ink.gold) }
        if !inf { let mx = mp.map(\.x).max() ?? 0, o = CGPoint(x: W-34-mx, y: H-150); for m in [map,mapB] { m.isHidden = false; m.position = o }; for (d,s) in [(dotMe,g.me.s),(dotRi,g.rival.s)] { d.isHidden = false; let p = mp[max(0,min(mp.count-1,Int(s/12)))]; d.position = CGPoint(x: o.x+p.x, y: o.y+p.y) } }
        if g.phase == .count { let c = CGFloat(g.count), f = c-c.rounded(.down); kit.text("\(max(1,Int(ceil(g.count))))",W/2,H*0.32,150*u,.thin,align:0.5,alpha:HUD.still ? 1 : min(1,f*3)) }
        if half && g.phase == .race && me.done >= 0 { title(g.first(me,g.rival) ? "Pierwsze miejsce" : "Drugie miejsce",W/2,H*0.24,46*u,align:0.5) } else if g.phase == .race && g.msgT > 0 { let e = HUD.still ? 1 : min(1,max(0,(1.5-CGFloat(g.msgT))/0.16)); kit.text(said(g.msg),W/2,H*0.24+(1-e)*10*u,33*u,.medium,align:0.5,track:0.05,alpha:e*CGFloat(min(1,g.msgT*2.5)),fit:W-60*u) }
        if g.phase == .count || (g.phase == .race && g.time < 18) { let k: [(String,String)] = g.time >= 9 ? tricks(g.two) : !g.two ? [("← →","skręt"),("↑","rozpęd"),("SPACJA","skok"),("SHIFT","ślizg"),("V","kamera")] : side == 0 ? [("A D","skręt"),("W","rozpęd"),("SPACJA","skok"),("S","ślizg"),("V","kamera")] : [("← →","skręt"),("↑","rozpęd"),("ENTER","skok"),("↓","ślizg"),("/","kamera")]
            let a = CGFloat(g.time < 9 ? clamp((9-g.time)*1.5,0,1) : clamp(min(g.time-9,18-g.time)*1.5,0,1)), room = W-2*(x+max(sw,tw+110*u)+20*u); if room > 480*u { kit.caps(k,W/2,40*u,u,align:0.5,fit:room,alpha:a) } else { kit.caps(k,W/2,(inf ? 124 : 104)*u,u,align:0.5,fit:W-130,alpha:a) } } }

    func update() { guard let g = game else { return }; let W = bounds.width, H = bounds.height; CATransaction.begin(); CATransaction.setDisableActions(true); defer { kit.end(); CATransaction.commit() }; if side == 1 { if !half { return }; g.flipSide() }; defer { if side == 1 { g.flipSide() } }; edge.isHidden = side == 0
        kit.begin(H); for l in [barT,barB,black,dim,low,top,mapB,map,dotMe,dotRi,logo] as [CALayer] { l.isHidden = true }; dim.frame = bounds; kit.root.opacity = 1; kit.root.position = .zero
        let u = (max(0.42,min(1.7,half ? min(W/720,H/400,1.15) : min(W/1180,H/760)))*50).rounded()/50, menu = g.phase == .menu, fin = g.phase == .finish
        if g.demo && !loading { page = .none; if g.time < 5 { kit.caps([("dowolny klawisz","wróć do menu")],W/2,H-46*u,u,align:0.5) }; return }
        if let x = g.show { page = .none; frame(W,H,1.12); black.isHidden = false; black.frame = bounds; black.opacity = max(0,min(1,x.fade)); let m = H*0.0476, k = min(u,H*0.095/36); kit.text("powtórka",W*0.03,m,18*k,.medium,track:0.22,shade:false); kit.caps([("SPACJA","wynik"),("ENTER","nowa trasa")],W-W*0.03,H-m,k,align:1); return }
        page = g.edit != nil ? .edit : board ? .board : opt && (menu || g.paused) ? .opt : g.paused ? .pause : menu ? .menu : fin ? .fin : .none
        // nowy ekran wyłania się spokojnie, jak w filmie
        if page != last { last = page; fade = HUD.still ? 1 : 0; lineX = -1; big = Array(repeating: 0, count: 12) }; fade = min(1,fade+0.05); let e = 1-pow(1-fade,3), on = page != .none; if on { kit.root.opacity = Float(e); kit.root.position = CGPoint(x: 0, y: -12*u*(1-e)) }
        dim.isHidden = !(g.paused || board || page == .opt); dim.opacity = Float(e); low.opacity = Float(e); top.opacity = Float(e); if page == .pause { frame(W,H,e) }; logo.isHidden = !(page == .menu || page == .fin && !(g.two && g.split == 0)); let k = 0.78*u; logo.setAffineTransform(CGAffineTransform(scaleX: k, y: k)); logo.opacity = Float(e*0.95); logo.position = CGPoint(x: W-34*u-logo.bounds.width/2*k, y: H-26*u-logo.bounds.height/2*k)
        switch page { case .edit: editPage(g,W,H,u); case .board: boardPage(g,W,H,u); case .opt: optPage(g,W,H,u); case .pause: pausePage(g,W,H,u); case .menu: menuPage(g,W,H,u); case .fin: finPage(g,W,H,u); case .none: if !menu { ride(g,W,H,u) } } }
    // miejsce kliknięcia w układzie napisów, y od góry
    func under(_ e: NSEvent) -> Panels.Hit? { let p = convert(e.locationInWindow,from:nil), q = CGPoint(x: p.x, y: bounds.height-p.y); px = q.x; return kit.hits.last { $0.r.contains(q) } }
}
