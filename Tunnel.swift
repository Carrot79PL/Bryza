import Foundation
import simd
// MARK: zmiany krajobrazu wzdłuż trasy – tunele, przylądki i zamiana stron: morze ↔ zbocze
struct Feat { var c: Float, half: Float, flip: Bool; var a: Float { c-half }; var b: Float { c+half }; var tun: Bool { half > 0 } }   // half = 0: przełęcz bez tunelu
extension Road {
    static func plan(_ seed: UInt64, finish: Float) -> [Feat] { var g = RNG(seed ^ 0xFEA7), o: [Feat] = []; if finish < 900 { return o }
        if finish < 1800 { return [Feat(c: finish*0.55, half: g.r(38,52), flip: false)] }; if finish < 3000 { return [Feat(c: finish*g.r(0.44,0.52), half: g.r(65,95), flip: true)] }
        if finish < 1e8 { return [Feat(c: finish*g.r(0.20,0.24), half: g.r(65,100), flip: true), Feat(c: finish*g.r(0.48,0.52), half: g.r(35,55), flip: false), Feat(c: finish*g.r(0.74,0.78), half: g.r(55,85), flip: true)] }
        var c = 640+g.r(0,180), n = 0; while c < 200_000 { let k = g.f(), l = g.f(); o.append(n == 0 || k < 0.5 ? Feat(c: c, half: 55+50*l, flip: true) : k < 0.72 ? Feat(c: c, half: 0, flip: true) : Feat(c: c, half: 32+28*l, flip: false)); c += g.r(1000,1600); n += 1 }; return o }
    // ile morza jest po lewej i po prawej (0 = zbocze, 1 = morze)
    func sides(_ s: Float) -> (Float, Float) { var right = true, k: Float = 1; for f in feats { if s < f.c-430 { break }; if f.flip { if s < f.c { k = 1-smooth(f.c-400,f.c-120,s); break }; right.toggle(); k = smooth(f.c+120,f.c+400,s) } else { k *= 1-smooth(f.c-280,f.c-90,s)*(1-smooth(f.c+90,f.c+280,s)) } }; return right ? (0,k) : (k,0) }
    func ridge(_ s: Float) -> Float { var m: Float = 0; for f in feats where f.tun { if s < f.a-120 { break }; m = max(m,smooth(f.a-110,f.a+10,s)*(1-smooth(f.b-10,f.b+110,s))) }; return m }
    func tunnel(_ s: Float, _ pad: Float = 0) -> Feat? { for f in feats { if s < f.c-300 { break }; if f.tun && s > f.a-pad && s < f.b+pad { return f } }; return nil }
    func cover(_ s: Float) -> Float { guard let f = tunnel(s) else { return 0 }; return smooth(0,9,s-f.a)*smooth(0,9,f.b-s) }   // 1 = pod dachem
}
extension World {
    static let prof: [(V2, V2)] = { var o: [(V2,V2)] = []; for y: Float in [-0.15,0.6,1.4,2.3] { o.append((V2(-6.55,y),V2(1,0))) }; for k in 1..<24 { let t = Float.pi*(1-Float(k)/24); o.append((V2(6.55*cos(t),2.3+4.3*sin(t)),-simd_normalize(V2(cos(t)/6.55,sin(t)/4.3)))) }; for y: Float in [2.3,1.4,0.6,-0.15] { o.append((V2(6.55,y),V2(-1,0))) }; return o }()
    func buildTunnels() { let pr = World.prof
        for f in road.feats where f.tun && f.a > road.s0+2 && f.b < road.total-2 { let N = Int(((f.b-f.a)/2).rounded(.up)), len = f.b-f.a, o0 = UInt32(props.v.count)
            for q in 0...N { let u = len*Float(q)/Float(N), r = road.at(f.a+u); var l: Float = 0; for (j,(p,n)) in pr.enumerated() { if j > 0 { l += simd_distance(p,pr[j-1].0) }; props.v.append(Vtx(r.p+r.r*p.x+r.u*p.y,r.r*n.x+r.u*n.y,V4(p.y,len,0,3),V2(l,u))) } }
            let w = UInt32(pr.count); for q in 0..<UInt32(N) { for j in 0..<w-1 { let a = o0+q*w+j, b = a+w; props.i += [a,a+1,b,a+1,b+1,b] } }
            var s = f.a+6; while s < f.b-3 { let r = road.at(s); for x: Float in [-3.4,3.4] { props.box(r.p+r.r*x+r.u*5.78,r.r*0.17,r.u*0.05,r.f*0.95,V4(1.0,0.86,0.58,2)) }; s += 12 }
            for (s,dir) in [(f.a,Float(-1)),(f.b,1)] { portal(road.at(s),dir) } } }
    func portal(_ r: RP, _ dir: Float) { let n = r.f*dir, W: Float = 17.5, T: Float = 9.9, wall = V4(0.62,0.64,0.70,1), rim = V4(0.86,0.87,0.90,1); func P(_ x: Float, _ y: Float, _ z: Float = 0) -> V3 { r.p+r.r*x+r.u*y+n*z }
        for sd: Float in [-1,1] { props.quad(P(sd*6.55,-1.4),P(sd*W,-1.4),P(sd*W,2.3),P(sd*6.55,2.3),n,wall) }
        let k0 = atan2(T,W); var an = (0...36).map { Float.pi*Float($0)/36 }+[k0,.pi-k0]; an.sort(); func inn(_ t: Float) -> V2 { let c = cos(t), s = sin(t), q = 1/sqrt(c*c/(6.55*6.55)+s*s/(4.3*4.3)); return V2(c*q,s*q+2.3) }; func out(_ t: Float) -> V2 { let c = cos(t), s = sin(t), q = min(W/max(abs(c),1e-4),T/max(s,1e-4)); return V2(c*q,s*q+2.3) }
        for j in 1..<an.count { let a = inn(an[j-1]), b = inn(an[j]), c = out(an[j]), d = out(an[j-1]); props.quad(P(a.x,a.y),P(b.x,b.y),P(c.x,c.y),P(d.x,d.y),n,wall) }
        let pr = World.prof; for j in 1..<pr.count { let (a,na) = pr[j-1], (b,nb) = pr[j], a1 = a-na*0.75, b1 = b-nb*0.75; props.quad(P(a.x,a.y,0.35),P(b.x,b.y,0.35),P(b1.x,b1.y,0.35),P(a1.x,a1.y,0.35),n,rim)
            let m = -(na+nb)/2; props.quad(P(a1.x,a1.y,0.35),P(b1.x,b1.y,0.35),P(b1.x,b1.y),P(a1.x,a1.y),r.r*m.x+r.u*m.y,rim); props.quad(P(a.x,a.y,0.35),P(b.x,b.y,0.35),P(b.x,b.y),P(a.x,a.y),-(r.r*m.x+r.u*m.y),rim) }
        props.box(P(0,2.3+T,0.05),r.r*(W+0.3),r.u*0.32,r.f*0.5,rim); props.box(P(0,8.75,0.08),r.r*1.7,r.u*0.42,r.f*0.08,V4(0.13,0.23,0.30,1)); for x: Float in [-11.5,11.5] { props.box(P(x,4.6,0.05),r.r*0.45,r.u*7.3,r.f*0.28,V4(0.56,0.58,0.65,1)) } }
}
