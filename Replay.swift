import Foundation
import simd
// MARK: pogoda zmieniająca się w trakcie zjazdu (tylko obraz i dźwięk – kałuże i przyczepność bez zmian)
extension Theme {
    mutating func each(_ f: (Int, V4) -> V4) { withUnsafeMutableBytes(of: &self) { let p = $0.bindMemory(to: V4.self); for i in p.indices { p[i] = f(i,p[i]) } } }
    static func mix(_ a: Theme, _ b: Theme, _ w: Float) -> Theme { var r = a; withUnsafeBytes(of: b) { q in let p = q.bindMemory(to: V4.self); r.each { i,v in v+(p[i]-v)*w } }; return r }
}
private func tint(_ c: V4, _ k: V3) -> V4 { V4(c.x*k.x,c.y*k.y,c.z*k.z,c.w) }
private func toward(_ c: V4, _ t: V4, _ u: Float) -> V4 { V4(c.x+(t.x-c.x)*u,c.y+(t.y-c.y)*u,c.z+(t.z-c.z)*u,c.w) }
private func grey(_ c: V4, _ u: Float, _ k: Float) -> V4 { let l = c.x*0.3+c.y*0.55+c.z*0.15; return tint(toward(c,V4(l*0.84,l*0.92,l*1.04,0),u),V3(repeating:k)) }
// deszcz (zimą śnieżyca), zachód, mgła, noc, świt
enum Sky: Int { case rain = 0, sunset, fog, night, dawn }
struct Weather { var stage = 0, kind: Sky? = nil, id = 0, a: Float = 0.3, b: Float = 0.76, th = stages[0].th, sun = V3(0,1,0)
    static let force = ProcessInfo.processInfo.environment["BRYZA_WX"].map { Int($0) ?? -1 }, hold = ProcessInfo.processInfo.environment["BRYZA_WXW"].flatMap { Float($0) }; nonisolated(unsafe) static var count = 0, last = -1
    init() {}
    static let kinds: [Sky?] = [nil,nil,.rain,.fog,.sunset,.night,.dawn]; var steady = false
    static func title(_ c: Int, _ stage: Int) -> String { c == 2 && stage == 2 ? "Śnieżyca" : ["Losowa","Pogodna","Deszcz","Mgła","Zachód słońca","Noc","Świt"][c] }
    // losowa: na każdej planszy może trafić się wszystko (także czyste niebo); czasem trwa od startu, czasem nadchodzi po drodze
    init(stage k: Int, choice: Int = 0) { stage = k; Weather.count += 1; id = Weather.count; let pick: [Sky?] = [nil,.rain,.fog,.sunset,.night,.dawn].filter { !(k == 3 && $0 == .sunset) && !(k == 4 && $0 == .night) }
        if let f = Weather.force { kind = Sky(rawValue: f) } else if choice > 0 { kind = Weather.kinds[choice]; steady = true } else { kind = pick.filter { ($0?.rawValue ?? 9) != Weather.last }.randomElement() ?? nil; Weather.last = kind?.rawValue ?? 9; steady = Bool.random() }; guard let kind else { return }; a = Float.random(in: 0.20...0.34); b = Float.random(in: 0.70...0.80)
        let A = stages[k].th; var t = A; sun = norm(stages[k].sun)
        func take(_ s: Theme) { t.sky0 = s.sky0; t.sky1 = s.sky1; t.sky2 = s.sky2; t.sky3 = s.sky3; t.cl0 = s.cl0; t.cl1 = s.cl1; t.cl2 = s.cl2; t.sea0 = s.sea0; t.sea1 = s.sea1; t.sea2 = s.sea2; t.sea3 = s.sea3; t.sunC = s.sunC; t.amb = s.amb; t.fogC = s.fogC; t.mtn = V4(s.mtn.x,s.mtn.y,s.mtn.z,A.mtn.w) }
        func land(_ f: (V4) -> V4) { t.g0 = f(t.g0); t.g1 = f(t.g1); t.g2 = f(t.g2); t.g3 = f(t.g3); t.f0 = f(t.f0); t.f1 = f(t.f1); t.f2 = f(t.f2); t.f3 = f(t.f3); t.f4 = f(t.f4) }
        switch kind {
        case .rain: t = Weather.rain(A,k)
        case .sunset: take(stages[3].th); land { tint($0,V3(1.06,0.88,0.74)) }; sun = norm(V3(stages[k].sun.x,0.34,stages[k].sun.z))
        case .fog: t = Weather.misty(A,k)
        case .night: let s = stages[4].th; take(s); land { tint($0,V3(0.52,0.66,0.98)) }; sun = norm(stages[4].sun)
        case .dawn: take(stages[1].th); t.sky0 = c3(0xFFE0BE); t.sky1 = c3(0xFFBDB0); t.sky2 = c3(0xB0A6E2); t.sky3 = c3(0x5C78CC); t.cl0 = c3(0xA98AD0); t.cl1 = c3(0xFFC2B8); t.cl2 = c3(0xFFF0DC); t.fogC = c3(0xFBD2C6); t.sunC = V4(1.20,1.02,0.86,1); if k != 4 { land { tint($0,V3(1.05,0.96,0.97)) } } else { let s = stages[0].th; t.g0 = s.g0; t.g1 = s.g1; t.g2 = s.g2; t.g3 = s.g3; t.f0 = s.f0; t.f1 = s.f1; t.f2 = s.f2; t.f3 = s.f3; t.f4 = s.f4 }; sun = norm(V3(0.66,0.34,0.22)) }
        t.misc = A.misc; th = t }
    // k: 4 = noc, 3 = zachód, 2 = zima
    static func rain(_ A: Theme, _ k: Int) -> Theme { var t = A; func land(_ f: (V4) -> V4) { t.g0 = f(t.g0); t.g1 = f(t.g1); t.g2 = f(t.g2); t.g3 = f(t.g3); t.f0 = f(t.f0); t.f1 = f(t.f1); t.f2 = f(t.f2); t.f3 = f(t.f3); t.f4 = f(t.f4) }
        let n = k == 4 ? V3(0.30,0.36,0.52) : k == 3 ? V3(0.88,0.80,0.86) : k == 2 ? V3(1.16,1.16,1.14) : V3(1,1,1); func G(_ r: Float, _ g: Float, _ b: Float) -> V4 { V4(r*n.x,g*n.y,b*n.z,0) }
            t.sky0 = G(0.64,0.69,0.75); t.sky1 = G(0.54,0.60,0.68); t.sky2 = G(0.45,0.51,0.60); t.sky3 = G(0.38,0.44,0.54); t.cl0 = G(0.31,0.36,0.45); t.cl1 = G(0.42,0.47,0.56); t.cl2 = G(0.54,0.59,0.67)
            t.sea0 = grey(A.sea0,0.55,0.86); t.sea1 = grey(A.sea1,0.55,0.86); t.sea2 = grey(A.sea2,0.55,0.84); t.sea3 = grey(A.sea3,0.55,0.80); land { grey($0,0.22,0.94) }; t.fogC = G(0.60,0.65,0.72); t.fogC.w = k == 2 ? 0.62 : 0.34; t.mtn = tint(A.mtn,V3(0.62,0.66,0.74)); let q: Float = k == 4 ? 0.90 : 1; t.sunC = V4(0.60*q,0.64*q,0.73*q,0.08); t.sky0.w = 1; if k == 4 { t.amb = V4(A.amb.x*1.45,A.amb.y*1.42,A.amb.z*1.32,1) }; t.misc = A.misc; return t }
    static func misty(_ A: Theme, _ k: Int) -> Theme { var t = A; func land(_ f: (V4) -> V4) { t.g0 = f(t.g0); t.g1 = f(t.g1); t.g2 = f(t.g2); t.g3 = f(t.g3); t.f0 = f(t.f0); t.f1 = f(t.f1); t.f2 = f(t.f2); t.f3 = f(t.f3); t.f4 = f(t.f4) }
        let c = toward(A.sky0,V4(0.93,0.95,0.98,0),k == 4 ? 0.10 : 0.45); t.fogC = tint(c,V3(repeating:0.97)); t.fogC.w = 1; t.sky0 = c; t.sky1 = toward(A.sky1,c,0.92); t.sky2 = toward(A.sky2,c,0.80); t.sky3 = toward(A.sky3,c,0.58); t.cl0 = toward(A.cl0,c,0.80); t.cl1 = toward(A.cl1,c,0.82); t.cl2 = toward(A.cl2,c,0.60); t.sea0 = toward(A.sea0,c,0.35); t.sea1 = toward(A.sea1,c,0.40); t.sea2 = toward(A.sea2,c,0.45); t.sea3 = toward(A.sea3,c,0.45); land { toward($0,c,0.10) }; t.sunC = V4(A.sunC.x*0.86,A.sunC.y*0.87,A.sunC.z*0.92,A.sunC.w*0.45); t.misc = A.misc; return t }
    func level(_ p: Float) -> Float { guard let kind else { return 0 }; if let h = Weather.hold { return h }; if steady { return 1 }; switch kind { case .rain, .fog: return smooth(a,a+0.17,p)*(1-smooth(b,b+0.16,p)); default: return smooth(a,a+0.46,p) } }
    var name: String { ["deszcz","zachód","mgła","noc","świt"][kind?.rawValue ?? 0] }
    // zwraca oświetlenie i kierunek słońca dla danego miejsca trasy
    func at(_ p: Float) -> (Theme, V3) { let A = stages[stage].th, sA = norm(stages[stage].sun); guard let kind else { return (A,sA) }; let w = level(p); var t = Theme.mix(A,th,w), s = sA; t.sky2.w = w; t.cl1.w = stage == 2 ? 1 : 0
        t.sky1.w = kind == .rain && stage != 2 ? (Weather.hold ?? (steady ? 1 : nil) ?? smooth(a+0.05,a+0.22,p)*(1-0.75*smooth(b+0.06,1.02,p))) : 0
        if kind == .night || kind == .dawn { // słońce chowa się za horyzont, a dopiero potem wschodzi księżyc (o świcie odwrotnie)
            let low = w < 0.5 ? smooth(0,0.46,w) : 1-smooth(0.54,1,w), b = w < 0.5 ? sA : sun; s = norm(V3(b.x,b.y+(0.15-b.y)*low,b.z)); let dip = smooth(0.55,1,low); t.sunC.w *= 1-dip; t.sunC = V4(simd_mix(V3(t.sunC.x,t.sunC.y,t.sunC.z),V3(0.52,0.50,0.62),V3(repeating:dip*0.85)),t.sunC.w)
        } else { s = norm(simd_mix(sA,sun,V3(repeating:w))) }; return (t,s) } }

// MARK: nagranie przejazdu
enum Moment { case slide, near, crash, jump, pass, speed, fill }
struct Snap { var t: Float, me, ri: Skater, cars: [Car], cones: [(Int,V3,Float)], sp: [Spark], snd: [String] }
final class Reel { var f: [Snap] = [], ev: [(t: Float, k: Moment, w: Float)] = [], t: Float = 0, acc: Float = 1, sp: [Spark] = [], snd: [String] = [], lead = 0, top: (Float,Float) = (0,0), end: Float = -1
    func mark(_ k: Moment, _ w: Float) { ev.append((t,k,w)) }
    func rec(_ g: Game, _ dt: Float) { t += dt; acc += dt; for q in g.sparks where q.life == 0 { sp.append(q) }; if g.me.v > top.1 { top = (t,g.me.v) }; let l = g.me.s-g.rival.s > 1 ? 1 : g.rival.s-g.me.s > 1 ? -1 : lead; if l != lead { if lead != 0 && t > 4 { mark(.pass,0.9) }; lead = l }
        if acc < 1/61 { return }; acc = 0; let m = g.me.s; f.append(Snap(t: t, me: g.me, ri: g.rival, cars: g.traffic.cars.filter { $0.s > m-60 && $0.s < m+230 }, cones: g.traffic.cones.indices.filter { g.traffic.cones[$0].hit && abs(g.traffic.cones[$0].s-m) < 90 }.map { ($0,g.traffic.cones[$0].p,g.traffic.cones[$0].ang) }, sp: sp, snd: snd)); sp = []; snd = [] }
    func index(_ t: Float) -> Int { max(0,min(f.count-2,f.partitioningIndex { $0.t > t }-1)) } }

// MARK: filmowa powtórka
struct Shot { var a, b, ev: Float; var cam: Int; var side: Float; var slow: Bool; var s0: Float = 0, h: Float = 0.7 }
final class Show { let reel: Reel, stash: (Skater,Skater,[Car],[Cone],[Spark]); var shots: [Shot] = [], n = 0, t: Float = 0, rate: Float = 1, real: Float = 0, i = 0, cd: Float = 0, look = V3.zero, fresh = true
    init?(_ g: Game) { reel = g.reel; stash = (g.me,g.rival,g.traffic.cars,g.traffic.cones,g.sparks); guard reel.f.count > 240, let last = reel.f.last?.t else { return nil }
        let t0 = reel.f[0].t; let fin = reel.end > 0 ? reel.end : last-1.5; var pick: [(t: Float, k: Moment, w: Float)] = []; let pool = (reel.ev+[(reel.top.0,.speed,0.55)]).filter { $0.t > max(6.5,t0+3) && ($0.t < fin-5 || $0.k == .crash) }.sorted { $0.w > $1.w }
        for e in pool where pick.count < 4 { if pick.contains(where: { abs($0.t-e.t) < 5.5 || ($0.k == e.k && pick.filter { $0.k == e.k }.count >= 2) }) { continue }; pick.append(e) }
        for q in 1...4 where pick.count < 3 { let x = t0+(fin-t0)*Float(q)/5; if x > t0+4 && x > 7 && x < fin-6 && !pick.contains(where: { abs($0.t-x) < 5.5 }) { pick.append((x,.fill,0)) } }
        pick.sort { $0.t < $1.t }; let best = pick.max { $0.w < $1.w }?.t ?? -1; shots.append(Shot(a: t0+1.4, b: t0+4.6, ev: t0+3, cam: 2, side: 1, slow: false)); var alt = 0, prev = 2
        for e in pick { alt += 1; let sd: Float = alt%2 == 0 ? 1 : -1; let c: (Int,Float,Float,Bool,Int) = switch e.k { case .slide: ([3,0,7][alt%3],-2.3,0.5,false,1); case .near: (1,-1.5,1.3,true,0); case .crash: (0,-1.7,1.5,true,4); case .jump: (4,-1.0,0.6,true,0); case .pass: (5,-1.7,1.6,false,2); case .speed: (0,-1.7,1.4,false,1); case .fill: (alt%2 == 0 ? 5 : 7,-1.6,1.6,false,3) }
            let cam = c.0 == prev ? [5,3,1,5,3,7,5,5][c.0] : c.0; prev = e.t == best ? c.4 : cam; shots.append(Shot(a: e.t+c.1, b: min(last-0.1,e.t+c.2), ev: e.t, cam: cam, side: sd, slow: c.3)); if e.t == best && e.k != .fill { shots.append(Shot(a: e.t+c.1*0.7, b: min(last-0.1,e.t+c.2), ev: e.t, cam: c.4, side: -sd, slow: true)) } }
        if !shots.contains(where: { $0.cam == 7 }), let q = shots.indices.dropFirst().last(where: { !shots[$0].slow }) { shots[q].cam = 7 }
        if !g.out { shots.append(Shot(a: fin-2.1, b: min(last-0.1,fin+1.7), ev: fin, cam: 6, side: 1, slow: true)) }; for q in shots.indices { place(g,q) }; cut(g) }
    func at(_ g: Game, _ t: Float) -> Skater { let i = reel.index(t); return Show.mix(reel.f[i].me,reel.f[i+1].me,clamp((t-reel.f[i].t)/max(1e-4,reel.f[i+1].t-reel.f[i].t),0,1)) }
    static func P(_ g: Game, _ s: Float, _ d: Float, _ y: Float) -> V3 { let r = g.road.at(s); return r.p+r.r*d+r.u*(Game.crown(d)+y) }
    // kamera przy drodze: po wolnej stronie i tam, gdzie nic nie zasłania widoku
    func place(_ g: Game, _ q: Int) { var x = shots[q]; let m = at(g,x.ev), A = at(g,x.a), B = at(g,x.b); x.s0 = x.cam == 6 ? g.road.finish+8 : m.s+4; if x.cam != 0 && x.cam != 6 { // kamera jadąca obok: po stronie, gdzie rywalka nie zasłania
            let rv = [x.a,x.ev,x.b].map { t in (reel.f[reel.index(t)].ri,at(g,t)) }; if x.cam == 1 && rv.contains(where: { $0.0.s-$0.1.s > 0.3 && $0.0.s-$0.1.s < 7 }) { x.cam = 5 }
            let c: Float = m.d > 0 ? -1 : 1, near = rv.contains { abs($0.0.s-$0.1.s) < 4 }, away: Float = rv.map { $0.1.d-$0.0.d }.reduce(0,+) > 0 ? 1 : -1; x.side = near && rv.allSatisfy({ 5.0-$0.1.d*away > 2.1 }) ? away : c; shots[q] = x; return }
        func score(_ sd: Float, _ h: Float) -> Float { var c: Float = h > 1 ? 1.5 : 0; for b in g.traffic.bars where abs(b.s-x.s0) < 14 && b.d*sd > 0 { c += h > 1 ? 0.5 : 4 }; for b in g.traffic.cones where abs(b.s-x.s0) < 7 && b.d*sd > 0 { c += h > 1 ? 0.1 : 1 }; let p = Show.P(g,x.s0,sd*4.75,h); for k in [A,m,B] { let e = Show.P(g,k.s,k.d,0.7); for j in 1..<12 { let w = p+(e-p)*(Float(j)/12), gr = g.world.ground(w.x,w.z); if gr.1 > 6.5 && gr.0 > w.y-0.15 { c += 1.2 } } }; return c }
        var bc: Float = 1e9; for h: Float in [0.62,2.5] { for sd in [x.side,-x.side] { let c = score(sd,h); if c < bc-0.01 { bc = c; x.h = h; shots[q].side = sd } } }; x.side = shots[q].side; shots[q] = x }
    static func mix(_ a: Skater, _ b: Skater, _ u: Float) -> Skater { var r = u < 0.5 ? a : b; func L(_ k: WritableKeyPath<Skater,Float>, _ lim: Float = 0.6) { let d = b[keyPath: k]-a[keyPath: k]; if abs(d) < lim { r[keyPath: k] = a[keyPath: k]+d*u } }
        L(\.s,3); L(\.grabK); L(\.man); if b.tt >= a.tt && b.trick == a.trick { L(\.tt) }; L(\.d); L(\.v,8); L(\.psi); L(\.air); L(\.slide); L(\.steer); L(\.tuck); L(\.push); L(\.lean); L(\.sway,2); L(\.jumpK); L(\.crash); L(\.fall); L(\.aero); L(\.rate,60); L(\.gT); L(\.aT); var d = b.spin-a.spin; if d < -1 { d += 2 * .pi }; r.spin = a.spin+d*u; var h = b.kick-a.kick; if h < -0.5 { h += 1 }; r.kick = a.kick+h*u; if r.kick >= 1 { r.kick -= 1 }; return r }
    func apply(_ g: Game) { i = reel.index(t); let A = reel.f[i], B = reel.f[i+1], u = clamp((t-A.t)/max(1e-4,B.t-A.t),0,1); g.me = Show.mix(A.me,B.me,u); g.rival = Show.mix(A.ri,B.ri,u)
        g.traffic.cars = A.cars.map { c in var c = c; if let o = B.cars.first(where: { $0.kind == c.kind && $0.col == c.col && abs($0.s-c.s) < 2 }) { c.s += (o.s-c.s)*u; c.d += (o.d-c.d)*u }; return c }
        for k in g.traffic.cones.indices { g.traffic.cones[k].hit = false }; for (k,p,a) in A.cones where k < g.traffic.cones.count { g.traffic.cones[k].hit = true; g.traffic.cones[k].p = p; g.traffic.cones[k].ang = a } }
    func move(_ g: Game, _ dt: Float, _ snd: Bool) { let j = i; t += dt; g.clock += dt; g.fly(dt); apply(g); if i > j { for q in j+1...i { g.sparks += reel.f[q].sp; if snd { for k in reel.f[q].snd where k != "go" && k != "beep" { g.sfx?(k) } } } } }
    func cut(_ g: Game) { let x = shots[n]; g.sparks = []; g.hairs = [HairState(),HairState()]; t = max(reel.f[0].t,x.a-0.7); apply(g); while t < x.a { move(g,1/60,false); _ = g.pose(g.me,0,1/60); _ = g.pose(g.rival,1,1/60) }; fresh = true; g.camCut = true }
    func step(_ g: Game, _ dt: Float) { real += dt; let x = shots[n]; rate = x.slow ? 0.30+0.70*smooth(0.30,1.0,abs(t-x.ev-0.10)) : 1; move(g,dt*rate,true); if t >= x.b { if n+1 < shots.count { n += 1; cut(g) } else { g.endShow() } } }
    var fade: Float { let x = shots[n]; return max(1-real/0.45,n == shots.count-1 ? 1-(x.b-t)/max(0.05,rate)/0.45 : 0) }
    func camera(_ g: Game, _ dt: Float) -> (V3,V3,Float,Float) { let x = shots[n], k = g.me, u = clamp((t-x.a)/(x.b-x.a),0,1), r = g.road.at(k.s), low = smooth(0,0.8,k.fall)*(1-smooth(2.1,2.9,k.fall)); let c = Show.P(g,k.s,k.d,k.air+0.82-0.45*low), e = fresh ? 1 : 1-exp(-dt*6); cd += (k.d-cd)*e; look = fresh ? c : c+(look-c)*exp(-dt*14); if fresh { look = c }; fresh = false; let q = g.clock, hand = V3(sin(q*1.3)*0.014+sin(q*3.1)*0.005,sin(q*1.7+1)*0.012,sin(q*1.1+2)*0.014); let inn = x.side; var p: V3, l = c, fov: Float = 46, roll: Float = 0
        switch x.cam {
        case 1: p = Show.P(g,k.s+4.3-1.4*u,clamp(cd*0.5,-0.75,0.75),0.60+0.25*u); l = c+r.u*0.05; fov = 50
        case 2: p = Show.P(g,k.s-9.5+4.0*u,cd*0.4+1.2*x.side*(1-u),6.2-3.1*u); l = Show.P(g,k.s+4,k.d*0.6,0.6); fov = 46
        case 3: p = Show.P(g,k.s+1.15-1.5*u,cd+inn*1.25,0.24+0.10*u); l = Show.P(g,k.s,k.d,k.air+0.26); fov = 50; roll = 0.05*inn
        case 4: let a = 0.5+2.0*u; p = Show.P(g,k.s+cos(a)*3.5,clamp(cd+inn*sin(a)*3.3,-5.0,5.0),0.75+0.5*u); fov = 48
        case 5: p = Show.P(g,k.s+1.9-1.7*u,clamp(cd+inn*3.1,-5.0,5.0),0.72); fov = 47
        case 7: let hd = Show.P(g,k.s,k.d,k.air)+g.headAt[0]+r.u*0.07, a = 0.62-0.42*u; p = hd+(r.f*cos(a)+r.r*(sin(a)*inn))*(1.30-0.22*u)+r.u*(0.02+0.07*u); l = hd; fov = 33; roll = 0.03*inn   // zbliżenie twarzy
        default: p = Show.P(g,x.s0,x.side*4.75,x.h); l = look; fov = clamp(2*atan(1.45/max(1,length(c-p)))*57.3,15,60) }
        let gd = g.world.ground(p.x,p.z); if gd.1 > 7 { p.y = max(p.y,gd.0+0.4) }; return (p+hand,l,fov,roll) } }
extension Game {
    func fly(_ dt: Float) { for k in sparks.indices { sparks[k].life += dt; sparks[k].v.y -= (sparks[k].c.w > 0.5 ? 9.5 : -0.3)*dt; sparks[k].v *= 1-dt*1.2; sparks[k].p += sparks[k].v*dt }; sparks.removeAll { $0.life > $0.max } }
    func startShow() { if show != nil || phase != .finish { return }; shown = true; slowT = 0; shake = 0; show = Show(self) }
    func endShow() { guard let x = show else { return }; (me,rival,traffic.cars,traffic.cones,sparks) = x.stash; hairs = [HairState(),HairState()]; show = nil; camCut = true }
}
