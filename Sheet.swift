import Cocoa
import simd
// MARK: postacie do wyboru (kolory nakładane w shaderze na dwa modele)
struct Hero { var name: String, model: Int, hair: V4?, jacket: V4? }
let extras: [(file: String, hero: Hero)] = [("liz",Hero(name: "Liz", model: 2, hair: c3(0xF58A2B), jacket: nil)),("mia",Hero(name: "Mia", model: 3, hair: c3(0xEBCB80), jacket: c3(0x9A1F5C))),("aoi",Hero(name: "Aoi", model: 4, hair: nil, jacket: nil)),("kuro",Hero(name: "Kuro", model: 5, hair: nil, jacket: c3(0x5A4AA0))),("mizuki",Hero(name: "Mizuki", model: 6, hair: nil, jacket: nil)),("kazari",Hero(name: "Kazari", model: 7, hair: nil, jacket: nil)),("mira",Hero(name: "Mira", model: 8, hair: nil, jacket: nil)),("nana",Hero(name: "Nana", model: 9, hair: nil, jacket: nil)),("rin",Hero(name: "Rin", model: 10, hair: nil, jacket: c3(0x2F6FC4)))].filter { heroFile($0.0) != nil }.enumerated().map { var h = $1; h.1.model = 2+$0; return h }   // postacie prywatne: tylko gdy ich pliki są na dysku, nie ma ich w repozytorium
func heroFile(_ n: String) -> String? { if let p = Bundle.main.path(forResource: n, ofType: "bin") { return (p as NSString).deletingLastPathComponent }; return ["Resources","Prywatne",addDir].first { FileManager.default.fileExists(atPath: "\($0)/\(n).bin") } }
// postacie dodane programem „Bryza Modele”, od najstarszej
let addDir = ProcessInfo.processInfo.environment["BRYZA_DODANE"] ?? NSHomeDirectory()+"/Library/Application Support/Bryza/Postacie"
let added: [(file: String, name: String)] = { let fm = FileManager.default; var r: [(f: String, n: String, d: Double)] = []
    for dir in [Bundle.main.resourcePath ?? "", addDir] { for f in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] where f.hasPrefix("dodane_") && f.hasSuffix(".json") { let n = String(f.dropLast(5)); if r.contains(where: { $0.f == n }) { continue }; var ok = true; for e in ["bin","png","face"] where !fm.fileExists(atPath: "\(dir)/\(n).\(e)") { ok = false }
        guard ok, let d = fm.contents(atPath: "\(dir)/\(f)"), let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { continue }; r.append((f: n,n: j["name"] as? String ?? n,d: (j["date"] as? NSNumber)?.doubleValue ?? 0)) } }
    r.sort { $0.d != $1.d ? $0.d < $1.d : $0.f < $1.f }; return r.map { (file: $0.f, name: $0.n) } }()
// gdy między uruchomieniami przybędzie albo ubędzie modeli, wybrane postacie i wpisy w rekordach dalej wskazują te same osoby
func keepHeroes() { let u = UserDefaults.standard, now = added.map { $0.file }, was = u.stringArray(forKey: "dodane") ?? []; if now == was { return }; let base = ready.count-added.count; func m(_ h: Int) -> Int { if h < base { return h }; if h < base+was.count { return now.firstIndex(of: was[h-base]).map { base+$0 } ?? -1 }; return h-was.count+now.count }
    for k in ["hero","hero2"] { if let h = u.object(forKey: k) as? Int { let q = m(h); u.set(q >= 0 ? q : k == "hero" ? 0 : 1,forKey: k) } }; for k in u.dictionaryRepresentation().keys where k.hasPrefix("tab-") { if let a = u.array(forKey: k) as? [[String: Any]] { u.set(a.map { d in var d = d; if let h = (d["h"] as? NSNumber)?.intValue { d["h"] = m(h) }; return d },forKey: k) } }; u.set(now,forKey: "dodane") }
let ready: [Hero] = [Hero(name: "Shino", model: 0, hair: nil, jacket: nil), Hero(name: "Shibu", model: 1, hair: nil, jacket: nil), Hero(name: "Hana", model: 0, hair: c3(0xF3A0BE), jacket: c3(0x2FB5A2)), Hero(name: "Yuki", model: 1, hair: c3(0xD5DCF2), jacket: c3(0x7E5AD6))]+extras.map { $0.hero }+added.enumerated().map { Hero(name: $1.name, model: 2+extras.count+$0, hair: nil, jacket: nil) }
func own() -> [Hero] { Look.all.enumerated().map { Hero(name: $1.name, model: 2+extras.count+added.count+$0, hair: nil, jacket: nil) } }   // własne postacie z edytora, zawsze na końcu
nonisolated(unsafe) var heroes: [Hero] = ready+own(); let stock = ready.count

// MARK: tablica rekordów – osobna dla planszy, poziomu i długości
struct Rec { var t: Float, s: Int, hero: Int, date: Double, name = "" }
enum Board5 { static let max = 6
    static func load(_ key: String) -> [Rec] { let u = UserDefaults.standard
        if let a = u.array(forKey: "tab-\(key)") as? [[String: Any]] { return a.compactMap { d in guard let t = d["t"] as? NSNumber, let s = d["s"] as? NSNumber else { return nil }; return Rec(t: t.floatValue, s: s.intValue, hero: (d["h"] as? NSNumber)?.intValue ?? -1, date: (d["d"] as? NSNumber)?.doubleValue ?? 0, name: d["n"] as? String ?? "") } }
        var t = u.float(forKey: "best-\(key)"), s = u.integer(forKey: "score-\(key)"); if key == "0-1-1" && t == 0 { t = u.float(forKey: "best"); s = u.integer(forKey: "score") }; return t > 0 ? [Rec(t: t, s: s, hero: -1, date: 0)] : [] }   // rekordy sprzed tablicy
    static func add(_ r: Rec, _ key: String) -> Int { var a = load(key); let far = key.hasPrefix("E"), i = a.firstIndex { far ? $0.t < r.t : $0.t > r.t } ?? a.count; a.insert(r, at: i); a = Array(a.prefix(max)); save(a,key); return i < max ? i+1 : 0 }
    static func save(_ a: [Rec], _ key: String) { UserDefaults.standard.set(a.map { ["t": $0.t, "s": $0.s, "h": $0.hero, "d": $0.date, "n": $0.name] as [String: Any] }, forKey: "tab-\(key)") }
    static func sign(_ place: Int, _ name: String, _ key: String) { var a = load(key); guard a.indices.contains(place-1) else { return }; a[place-1].name = name; save(a,key) }
}

// MARK: tafla wody spod kółek
struct WheelSpray { var M: M4, par, par2: V4; var h: (V4,V4,V4,V4,V4,V4) }   // par = (x, z, strona, prędkość), par2 = (siła, s, czas życia, ślizg)
extension Game {
    func sprays(_ own: Bool = true) -> [WheelSpray] { var out: [WheelSpray] = []
        for k in own ? [me,rival] : [rival] where k.v > 3 { let r = road.at(k.s), c = cos(k.psi), sn = sin(k.psi), f = r.f*c+r.r*sn, rt = r.r*c-r.f*sn, M = M4(V4(rt,0),V4(r.u,0),V4(-f,0),V4(r.p+r.r*k.d+r.u*(Game.crown(k.d)+0.004),1)); let by = k.dir*k.slide*0.98+k.steer*0.10*(1-k.slide), cb = cos(by), sb = sin(by), A: Float = 0.34, q = pow(clamp((k.v-2.5)/20,0,1.2),1.35)
            for z: Float in [-0.29,0.29] { for sd: Float in [-1,1] { let lx = 0.115*sd, x = lx*cb-z*sb, zz = lx*sb+z*cb; var h = [Float](repeating: 0, count: 24), any = false
                for i in 0..<24 { let a = A*Float(i)/23; let on = k.grounded ? a < k.gT : a > k.aT; if on { h[i] = puddle(k.d+x,k.s-zz-k.v*a); if h[i] > 0.02 { any = true } } }; if !any { continue }
                func v(_ i: Int) -> V4 { V4(h[i],h[i+1],h[i+2],h[i+3]) }; out.append(WheelSpray(M: M, par: V4(x,zz,sd,k.v), par2: V4(q*(z < 0 ? 0.32 : 1),k.s-zz,A,k.slide*(sd == -k.dir ? 1 : -0.6)), h: (v(0),v(4),v(8),v(12),v(16),v(20)))) } } }
        return out }
}

// MARK: logo studia – sam podpis, bez animacji
func logoLayer(_ W: CGFloat) -> CALayer { let s = W/CGFloat(tmVBW), H = CGFloat(tmVBH)*s, box = CALayer(); box.bounds = CGRect(x: 0, y: 0, width: W, height: H)
    func path(_ d: String) -> CGPath { let p = CGMutablePath(); var n: [CGFloat] = [], b = "", c: Character = "M"; func q(_ i: Int) -> CGPoint { CGPoint(x: n[i]*s, y: H-n[i+1]*s) }
        func flush() { if !b.isEmpty { n.append(CGFloat(Double(b) ?? 0)); b = "" }; let need = c == "C" ? 6 : c == "M" || c == "L" ? 2 : 0; if need > 0 && n.count == need { if c == "M" { p.move(to: q(0)); c = "L" } else if c == "L" { p.addLine(to: q(0)) } else { p.addCurve(to: q(4), control1: q(0), control2: q(2)) }; n = [] } }
        for ch in d { if ch.isLetter && ch != "e" { flush(); c = ch; n = []; if ch == "Z" || ch == "z" { p.closeSubpath() } } else if ch == "-" { if b.last != "e" { flush() }; b.append(ch) } else if ch == " " || ch == "," || ch == "\n" { flush() } else { b.append(ch) } }; flush(); return p }
    let sig = CGMutablePath(), stu = CGMutablePath(); for (i,d) in tmSigPaths.enumerated() { let l = CAShapeLayer(); l.path = path(d); l.fillRule = .evenOdd; l.fillColor = NSColor.white.cgColor; l.name = "\(i)"; box.addSublayer(l); sig.addPath(l.path!) }; for d in tmStudioPaths { stu.addPath(path(d)) }
    let l = CAShapeLayer(); l.path = stu; l.fillColor = nil; l.strokeColor = NSColor.white.cgColor; l.lineWidth = CGFloat(tmStrokeW)*s; l.lineCap = .round; l.lineJoin = .round; box.addSublayer(l)
    let navy = NSColor(red: 0.06, green: 0.12, blue: 0.30, alpha: 0.85).cgColor; for (p,w) in [(sig,CGFloat(3.2)),(stu,CGFloat(tmStrokeW)*s+3.2)] { let o = CAShapeLayer(); o.path = p; o.strokeColor = navy; o.fillColor = nil; o.lineWidth = w; o.lineJoin = .round; o.lineCap = .round; box.insertSublayer(o, at: 0) }; return box }

// MARK: malowany asfalt – łupkowy granat z pociągnięciami pędzla wzdłuż jazdy (kafel 9,6 m × 48 m)
func paintedRoad(_ W: Int, _ H: Int) -> [UInt8] { var px = [UInt8](repeating: 255, count: W*H*4); var g = RNG(2024)
    px.withUnsafeMutableBytes { raw in let c = CGContext(data: raw.baseAddress, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; let mx = CGFloat(W)/9.6, my = CGFloat(H)/48
        c.setFillColor(red: 0.292, green: 0.315, blue: 0.385, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: W, height: H)); c.setLineCap(.round)
        // jedno pociągnięcie = pęk włosków o różnej długości; rysowane też za brzegiem, żeby kafel się zgadzał
        func stroke(_ col: (Float,Float,Float), _ al: Float, _ w: Float, _ len: Float, _ dry: Float) { let x = g.r(0,9.6), y = g.r(0,48), sl = g.r(-0.022,0.022)*len, bow = g.r(-0.10,0.10), n = max(3,Int(w/0.022)); var b: [(Float,Float,Float,Float,Float)] = []
            for q in 0..<n { let u = (Float(q)+0.5)/Float(n)*2-1, edge = 1-pow(abs(u),2.5); if g.f() < dry { continue }; b.append((u*w/2,(1-edge)*len*0.30+g.r(0,len*0.16),(1-edge)*len*0.30+g.r(0,len*0.22),g.r(0.018,0.036),al*g.r(0.75,1))) }
            for ox: Float in [-9.6,0,9.6] { for oy: Float in [-48,0,48] { if x+ox < -1.5 || x+ox > 11.1 || y+oy+len < 0 || y+oy > 48 { continue }
                for h in b { let x0 = x+ox+h.0, y0 = y+oy+h.1, y1 = y+oy+len-h.2; if y1 <= y0 { continue }; c.setStrokeColor(red: CGFloat(col.0), green: CGFloat(col.1), blue: CGFloat(col.2), alpha: CGFloat(h.4)); c.setLineWidth(CGFloat(h.3)*mx); func X(_ t: Float) -> CGFloat { CGFloat(x0+sl*t+bow*sin(t * .pi))*mx }
                    c.move(to: CGPoint(x: X(0), y: CGFloat(y0)*my)); for k in 1...5 { let t = Float(k)/5; c.addLine(to: CGPoint(x: X(t), y: CGFloat(y0+(y1-y0)*t)*my)) }; c.strokePath() } } } }
        for _ in 0..<70 { stroke(g.f() < 0.5 ? (0.275,0.295,0.325) : (0.305,0.325,0.415), 0.55, g.r(0.8,1.9), g.r(8,20), 0) }     // duże, spokojne plamy
        for _ in 0..<95 { stroke((0.205,0.222,0.302), 0.80, g.r(0.14,0.46), g.r(4,13), 0.04) }                                       // ciemne pociągnięcia
        for _ in 0..<70 { stroke((0.355,0.380,0.460), 0.70, g.r(0.10,0.42), g.r(3,11), 0.10) }                                       // jaśniejsze
        for _ in 0..<60 { stroke((0.180,0.195,0.275), 0.75, g.r(0.05,0.11), g.r(2,7), 0.10) }; for _ in 0..<45 { stroke((0.430,0.455,0.535), 0.60, g.r(0.04,0.09), g.r(1.5,5), 0.15) } }; return px }

// MARK: losowy lakier: co trzecie auto w barwie neutralnej, reszta w dowolnym odcieniu
func paintJob(_ g: inout RNG, _ last: V4?) -> V4 { for _ in 0..<8 { var c: V4; if g.f() < 0.30 { let v = [0.96,0.80,0.45,0.17][min(3,Int(g.f()*4))]+g.r(-0.04,0.03); c = V4(v,v*1.01,v*1.04,0) } else { let h = g.f()*6, s = g.r(0.45,0.88), v = g.r(0.55,0.97); func k(_ n: Float) -> Float { let q = (n+h).truncatingRemainder(dividingBy: 6); return v-v*s*max(0,min(1,min(q,4-q))) }; c = V4(k(5),k(3),k(1),0) }
        if let l = last, abs(l.x-c.x)+abs(l.y-c.y)+abs(l.z-c.z) < 0.55 { continue }; return c }; return V4(0.95,0.96,0.98,0) }

// MARK: upadek po zderzeniu z autem
let fallEnd: Float = 3.1
extension Game {
    func knock(_ k: inout Skater, _ i: Int, _ mine: Bool) { let speed = k.v; let c = traffic.cars[i], head = c.v < 0; k.fv = head ? -min(5.5,3+k.v*0.12) : max(2,c.v*0.55); let sd: Float = abs(k.d-c.d) > 0.15 ? (k.d > c.d ? 1 : -1) : (c.d > 0 ? -1 : 1)
        k.fd = sd*1.9; k.fall = 0.001; k.fallK = head ? -1 : 1; k.v = 0; k.slide = 0; k.tuck = 0; k.push = 0; k.air = 0; k.vy = 0; k.steer = 0; k.safe = 99; traffic.cars[i].stop = head ? 4.2 : 1.6; if head { traffic.cars[i].mul = 0.30 }
        let r = road.at(k.s), b = r.p+r.r*k.d+r.u*0.5; for _ in 0..<34 { sparks.append(Spark(p: b, v: r.r*rng.r(-3,3)+r.f*rng.r(-3,4)+V3(0,rng.r(0.5,4),0), life: 0, max: rng.r(0.3,0.8), size: rng.r(0.004,0.010), c: V4(1,0.95,0.75,0.9))) }; for _ in 0..<12 { sparks.append(Spark(p: b, v: r.r*rng.r(-1.4,1.4)+V3(0,rng.r(0.2,1.2),0), life: 0, max: rng.r(0.5,1.0), size: rng.r(0.10,0.22), c: V4(0.86,0.89,0.95,0.16))) }
        if mine { hurt(abs(speed-c.v),car: true); if endless && life <= 0 { out = true }; if !flip { reel.mark(.crash,2.2) }; let loss = Int(score*0.25); score -= Float(loss); combo = 1; comboT = 0; slidePts = 0; shake = 1; slowT = two ? 0 : 0.45; if lives > 0 { lives -= 1; if lives == 0 { out = true } }; say(loss > 0 ? "WYPADEK!  −\(loss)" : "WYPADEK!"); msgT = 2.4; sfx?("crash"); sfx?("skid"); sfx?("honk") } }
    func tumble(_ k: inout Skater, _ dt: Float, _ mine: Bool) { k.fall += dt; if mine && out && k.fall > 1.9 { k.fall = 1.9 }; let f = max(0,1-k.fall/1.5); k.s += k.fv*f*dt; k.d = clamp(k.d+k.fd*max(0,1-k.fall)*dt*1.6,-4.3,4.3); k.psi *= 1-min(1,dt*4); k.lean *= 1-min(1,dt*4); k.jumpK *= 1-min(1,dt*6); k.sway *= 1-min(1,dt*4); k.crash = 0; if k.fall > fallEnd { k.fall = 0; k.safe = 2.6; k.v = 1.5 } }
    // deska po upadku: leci swoim torem, a potem wraca pod nogi
    func fallen(_ k: Skater, _ o: RiderOut, _ root: M4, _ d: Drop) -> RiderOut { let B = root*d.inv*d.doll.board(d.rel,smooth(1.95,2.75,k.fall))*root.inverse; return RiderOut(bones: o.bones, deck: B*o.deck, wheels: B*o.wheels) }
}
