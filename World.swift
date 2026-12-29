import Foundation
let env = ProcessInfo.processInfo.environment
import simd
typealias V2 = SIMD2<Float>; typealias V3 = SIMD3<Float>; typealias V4 = SIMD4<Float>; typealias M4 = float4x4

// MARK: matematyka i szum
func clamp(_ x: Float, _ a: Float, _ b: Float) -> Float { min(max(x, a), b) }
func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
func norm(_ v: V3) -> V3 { let l = simd_length(v); return l > 1e-7 ? v / l : V3(0, 1, 0) }
struct RNG { var s: UInt64; init(_ x: UInt64) { s = x &* 0x9E3779B97F4A7C15 | 1 }
    mutating func f() -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float(s >> 40) / Float(1 << 24) }
    mutating func r(_ a: Float, _ b: Float) -> Float { a + (b - a) * f() } }
func h2(_ x: Int, _ y: Int, _ s: Int) -> Float { var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ s &* 974711); h = (h ^ (h >> 13)) &* 1274126177; h ^= h >> 16; return Float(h & 0xffffff) / Float(0xffffff) }
func vnoise(_ x: Float, _ y: Float, _ s: Int, _ per: Int = 0) -> Float {
    let xf = floor(x), yf = floor(y), i = Int(xf), j = Int(yf); var u = x - xf, v = y - yf; u = u*u*(3-2*u); v = v*v*(3-2*v)
    func w(_ a: Int) -> Int { per > 0 ? ((a % per) + per) % per : a }
    return mixf(mixf(h2(w(i), w(j), s), h2(w(i+1), w(j), s), u), mixf(h2(w(i), w(j+1), s), h2(w(i+1), w(j+1), s), u), v) }
func fbm(_ x: Float, _ y: Float, _ s: Int, _ o: Int = 4) -> Float { var a: Float = 0.5, r: Float = 0, f: Float = 1, t: Float = 0; for k in 0..<o { r += a * vnoise(x*f, y*f, s+k); t += a; a *= 0.5; f *= 2 }; return r / t }

struct Vtx { var px, py, pz, nx, ny, nz, r, g, b, a, u, v: Float
    init(_ p: V3, _ n: V3, _ c: V4, _ t: V2 = .zero) { px=p.x;py=p.y;pz=p.z;nx=n.x;ny=n.y;nz=n.z;r=c.x;g=c.y;b=c.z;a=c.w;u=t.x;v=t.y } }
struct Mesh { var v: [Vtx] = []; var i: [UInt32] = []
    mutating func quad(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ n: V3, _ col: V4, uv: [V2] = [.zero, .zero, .zero, .zero]) {
        let o = UInt32(v.count); v += [Vtx(a,n,col,uv[0]), Vtx(b,n,col,uv[1]), Vtx(c,n,col,uv[2]), Vtx(d,n,col,uv[3])]; i += [o,o+1,o+2,o,o+2,o+3] }
    mutating func box(_ c: V3, _ x: V3, _ y: V3, _ z: V3, _ col: V4) {
        for (a, b, n) in [(x,y,z),(y,z,x),(z,x,y)] { for s: Float in [1, -1] { let o = c + n*s; quad(o-a-b, o+a-b, o+a+b, o-a+b, norm(n)*s, col) } } }
    mutating func tube(_ a: V3, _ b: V3, _ ra: Float, _ rb: Float, _ col: V4, seg: Int = 8, sway: V2 = .zero, cap: Bool = false) {
        let d = norm(b-a), s = norm(cross(abs(d.y) < 0.9 ? V3(0,1,0) : V3(1,0,0), d)), t = cross(d, s), o = UInt32(v.count)
        for k in 0...seg { let an = Float(k)/Float(seg)*2 * .pi, n = s*cos(an)+t*sin(an); v.append(Vtx(a+n*ra,n,col,V2(sway.x,0))); v.append(Vtx(b+n*rb,n,col,V2(sway.y,0))) }
        for k in 0..<UInt32(seg) { i += [o+k*2,o+k*2+1,o+k*2+2,o+k*2+1,o+k*2+3,o+k*2+2] }
        if cap { let c = UInt32(v.count); v.append(Vtx(b,d,col)); for k in 0...seg { let an = Float(k)/Float(seg)*2 * .pi; v.append(Vtx(b+(s*cos(an)+t*sin(an))*rb,d,col)) }; for k in 0..<UInt32(seg) { i += [c,c+1+k,c+2+k] } } }
}
struct Inst { var ps: V4; var rt: V4 }
struct Blade { var x, y, z: Float; var k: UInt32 }
struct Puff { var a: V4; var n: V4; var c: V4 }

// MARK: droga
// co pół kilometra stromy zjazd (ok. 200 m), na którym można się porządnie rozpędzić
func steep(_ s: Float) -> Float { let u = max(0,s).truncatingRemainder(dividingBy: 520); return 0.080*smooth(250,300,u)*(1-smooth(410,460,u)) }
// widoczny spadek w jeździe bez końca: zjazd, a potem łagodny podjazd, żeby droga nie schodziła coraz niżej
func steepDrop(_ s: Double) -> Double { let u = max(0,s).truncatingRemainder(dividingBy: 520); func ramp(_ x: Double) -> Double { 50*(x*x*x-x*x*x*x/2) }
    let I: Double = u < 250 ? 0 : u < 300 ? ramp((u-250)/50) : u < 410 ? 25+u-300 : u < 460 ? 135+(u-410)-ramp((u-410)/50) : 160; return 0.080*(I-160*u/520) }
struct RP { var p, f, r, u: V3; var k, slope, head: Float }
final class Road {
    static let half: Float = 4.6
    let ds: Float = 2, finish: Float; var total: Float, s0: Float = 0, zoff: Float = 0, feats: [Feat] = [], vis: [Float] = []   // vis = widoczny spadek (w jeździe bez końca inny niż ten do liczenia prędkości)
    init(s0: Float, zoff: Float) { self.s0 = s0; self.zoff = zoff; finish = 1e9; total = 0 }
    var pos: [V3] = [], head: [Float] = [], kap: [Float] = [], slo: [Float] = []
    init(seed: UInt64, finish: Float) { self.finish = finish; total = finish+450
        var g = RNG(seed); let n = Int(total/ds) + 1; var k = [Float](repeating: 0, count: n)
        var s: Float = 90, h: Float = 0, sg: Float = 1
        while s < finish - 60 {
            let tgt = sg * g.r(0.38, 1.05), dh = tgt - h, R = g.r(36, 84), len = abs(dh) * R
            for q in Int(s/ds)..<min(n, Int((s+len)/ds)) { k[q] = (dh > 0 ? 1 : -1) / R }
            s += len + g.r(24, 105); h = tgt; sg = -sg }
        let dh = -h * 0.8; for q in Int((finish-50)/ds)..<Int((finish+60)/ds) { k[q] = dh / 110 }
        for _ in 0..<3 { var o = k; for q in 4..<(n-4) { var a: Float = 0; for j in -4...4 { a += k[q+j] }; o[q] = a/9 }; k = o }
        kap = k; slo = (0..<n).map { let s = Float($0)*2; return 0.031 + 0.024*sin(s/61+1) + 0.014*sin(s/27) + steep(s) }
        var y: Float = 7; for q in slo.reversed() { y += q*ds }
        var p = V3(0, y, 0); var a: Float = 0
        for q in 0..<n { pos.append(p); head.append(a); a += k[q]*ds; p += V3(sin(a), -slo[q], -cos(a))*ds }; feats = Road.plan(seed,finish: finish) }
    func at(_ s: Float) -> RP {
        let x = clamp((s-s0)/ds, 0, Float(pos.count-2)), i = Int(x), t = x - Float(i)
        let h = mixf(head[i], head[i+1], t), sl = mixf(slo[i], slo[i+1], t), vs = vis.isEmpty ? sl : mixf(vis[i],vis[i+1],t), f = norm(V3(sin(h), -vs, -cos(h))), r = V3(cos(h), 0, sin(h))
        return RP(p: simd_mix(pos[i], pos[i+1], V3(repeating: t)), f: f, r: r, u: cross(r, f), k: mixf(kap[i], kap[i+1], t), slope: sl, head: h) }
}

// MARK: teren
final class World {
    let road: Road; let cell: Float = 4; let nx: Int, nz: Int, x0: Float, z0: Float
    var h: [Float], dist: [Float]
    var terrain: [Mesh] = [], roadMesh = Mesh(), props = Mesh(), wires = Mesh(), tufts: [Inst] = [], tuftS: [Float] = [], scans: [[Inst]] = []
    var trees: [[Inst]] = [], variants: [TreeMesh] = []
    convenience init(seed: UInt64, finish: Float = 2250) { self.init(road: Road(seed: seed, finish: finish)) }
    let inf: Bool
    init(road R: Road) { road = R; let inf = R.finish > 1e8; self.inf = inf
        let mx = R.pos.map(\.x).max()!, mn = R.pos.map(\.x).min()!, mz = R.pos.map(\.z).min()!
        let left: Float = R.feats.contains { $0.flip } ? 520 : 330; x0 = inf ? ((mn-left)/96).rounded(.down)*96 : mn - left; z0 = inf ? ((mz-420)/96).rounded(.down)*96 : mz - 420; nx = Int((mx + 520 - x0)/4) + 1; nz = Int(((inf ? R.pos.map(\.z).max()! : 0) + 160 - z0)/4) + 1
        let W = nx, H = nz, X0 = x0, Z0 = z0, S0 = R.s0, ZO = R.zoff
        var hh = [Float](repeating: 0, count: W*H), dd = hh, nn = hh; let sL = R.pos.indices.map { R.sides(Float($0)*2+S0) }, rG = R.pos.indices.map { R.ridge(Float($0)*2+S0) }
        nn.withUnsafeMutableBufferPointer { nb in nonisolated(unsafe) let nq = nb.baseAddress!
        hh.withUnsafeMutableBufferPointer { hb in dd.withUnsafeMutableBufferPointer { db in
            let hp = hb.baseAddress!, dp = db.baseAddress!
            nonisolated(unsafe) let hq = hp, dq = dp
            DispatchQueue.concurrentPerform(iterations: H) { j in for i in 0..<W {
                let x = X0 + Float(i)*4, z = Z0 + Float(j)*4; var best: Float = 1e12, bi = 0; var ws: Float = 0, ys: Float = 0, sd: Float = 0, wl: Float = 0, wr: Float = 0, wg: Float = 0
                var q = 0; while q < R.pos.count { let p = R.pos[q], dx = x-p.x, dz = z-p.z, d2 = dx*dx+dz*dz; if d2 < best { best = d2; bi = q }; let w = 1/(d2*d2+100); ws += w; ys += w*p.y; sd += w*(dx*cos(R.head[q])+dz*sin(R.head[q])); wl += w*sL[q].0; wr += w*sL[q].1; wg += w*rG[q]; q += 8 }
                for q in max(0,bi-8)...min(R.pos.count-1,bi+8) { let p = R.pos[q], d2 = (x-p.x)*(x-p.x)+(z-p.z)*(z-p.z); if d2 < best { best = d2; bi = q } }
                let d = sqrt(best); var side: Float = (x-R.pos[bi].x)*cos(R.head[bi])+(z-R.pos[bi].z)*sin(R.head[bi]) >= 0 ? 1 : -1
                if d > 40 { side = sd/ws >= 0 ? 1 : -1 }
                let end = !inf && z < R.pos.last!.z; if end { side = 1 }
                let ry = mixf(R.pos[bi].y, ys/ws, smooth(12, 60, d)), s = Float(bi)*2+S0, e = max(0, d-9.5), zg = z-ZO
                let n1 = fbm(x/70, zg/70, 3), n2 = fbm(x/22, zg/22, 9, 3); var y: Float
                let far = smooth(12,60,d), sea = end ? 1 : side < 0 ? mixf(sL[bi].0,wl/ws,far) : mixf(sL[bi].1,wr/ws,far); y = 0
                if sea < 0.999 { let amp = 6 + 62*fbm(s/210, 0.5, 21, 2)*smooth(0.3,0.62,fbm(s/210, 0.5, 21, 2)); y = ry + amp*(1-exp(-e/88))*(0.35+1.15*n1) + (n2-0.45)*7*smooth(0,18,e) }
                if sea > 0.001 { let hill = y, hump = 7*smooth(0.52,0.75,fbm(s/90,4.5,33,2))*smooth(0,14,e)*smooth(60,20,e); y = mixf(ry, -13, smooth(-6, 95+190*fbm(s/260,8,5,2), e)*0.98) + (n2-0.5)*6*smooth(0,20,e) + hump + (n1-0.5)*16*smooth(10,60,e); y = mixf(hill,y,sea) }
                y += mixf(rG[bi],wg/ws,far)*(19+16*n1)*smooth(7.5,24,d); if d < 17, let f = R.tunnel(s), s > f.a+5.9, s < f.b-5.9 { y = max(y,ry+10.5+n2) }; nq[j*W+i] = s
                hq[j*W+i] = y - 0.55*smooth(12,7,d); dq[j*W+i] = d } } } } }
        for _ in 0..<3 { let o = hh; for j in 1..<H-1 { for i in 1..<W-1 { let q = j*W+i; if dd[q] > 22 { let a = (o[q-1]+o[q+1]+o[q-W]+o[q+W])*0.25; hh[q] = mixf(o[q], a, smooth(22,60,dd[q])) } } } }
        // uskoki tam, gdzie daleko od drogi stykają się dwa jej odcinki, zamieniają się w łagodne stoki
        var o = hh; for _ in 0..<26 { swap(&o,&hh); o.withUnsafeBufferPointer { a in dd.withUnsafeBufferPointer { d in hh.withUnsafeMutableBufferPointer { b in nonisolated(unsafe) let A = a.baseAddress!, E = d.baseAddress!, B = b.baseAddress!
            DispatchQueue.concurrentPerform(iterations: 8) { t in for j in H*t/8..<H*(t+1)/8 { for i in 0..<W { let q = j*W+i, c = A[q]; if E[q] < 40 || i == 0 || j == 0 || i == W-1 || j == H-1 { B[q] = c; continue }; let l = A[q-1], r = A[q+1], u = A[q-W], v = A[q+W], m = max(max(abs(l-c),abs(r-c)),max(abs(u-c),abs(v-c))); B[q] = m < 2.2 ? c : c+((l+r+u+v)*0.25-c)*smooth(2.2,4.5,m)*smooth(40,75,E[q]) } } } } } } }
        h = hh; dist = dd; if R.feats.contains(where: { $0.tun }) { up = nn.indices.map { q in dd[q] < 17 && (R.tunnel(nn[q]).map { nn[q] > $0.a+5.9 && nn[q] < $0.b-5.9 } ?? false) }; zone = nn.indices.map { q in dd[q] < 19 && (R.tunnel(nn[q],3).map { nn[q] < $0.a+12 || nn[q] > $0.b-12 } ?? false) } }
        buildTerrain(); buildRoad(); buildProps(); buildTunnels(); settle(); plant(); growGrass()
    }
    func ground(_ x: Float, _ z: Float) -> (Float, Float) {
        let u = clamp((x-x0)/4, 0, Float(nx-2)), v = clamp((z-z0)/4, 0, Float(nz-2)), i = Int(u), j = Int(v), a = u-Float(i), b = v-Float(j), q = j*nx+i
        return (mixf(mixf(h[q],h[q+1],a), mixf(h[q+nx],h[q+nx+1],a), b), mixf(mixf(dist[q],dist[q+1],a), mixf(dist[q+nx],dist[q+nx+1],a), b)) }
    var spots: [V4] = []   // zajęte miejsca: x, z, promień
    var up: [Bool] = [], zone: [Bool] = []   // teren nad tunelem i strefa przy wlocie
    func hole(_ a: Int, _ b: Int, _ c: Int) -> Bool { if up.isEmpty { return false }; let n = (up[a] ? 1 : 0)+(up[b] ? 1 : 0)+(up[c] ? 1 : 0); return n > 0 && n < 3 && min(dist[a],dist[b],dist[c]) < 10.5 }
    var chunkBox: [(V3, Float)] = []
    func buildTerrain() {
        let C = 24; var cz = 0
        while cz < nz-1 { var cx = 0; while cx < nx-1 {
            let ex = min(cx+C, nx-1), ez = min(cz+C, nz-1); var m = Mesh(), any = false
            for j in cz...ez { for i in cx...ex { let q = j*nx+i; let hx = h[j*nx+min(i+1,nx-1)]-h[j*nx+max(i-1,0)], hz = h[min(j+1,nz-1)*nx+i]-h[max(j-1,0)*nx+i]; if h[q] > -3 { any = true }
                m.v.append(Vtx(V3(x0+Float(i)*4,h[q],z0+Float(j)*4), norm(V3(-hx,8,-hz)), V4(1,1,1,1))) } }
            let w = ex-cx+1; for j in 0..<(ez-cz) { for i in 0..<(ex-cx) { let a = UInt32(j*w+i), b = a+UInt32(w); let A = (cz+j)*nx+cx+i; if !hole(A,A+nx,A+1) { m.i += [a,b,a+1] }; if !hole(A+1,A+nx,A+nx+1) { m.i += [a+1,b,b+1] } } }
            if any { terrain.append(m); let p = m.v[m.v.count/2]; chunkBox.append((V3(p.px,p.py,p.pz), 80)) }
            cx += C }; cz += C } }
    func buildRoad() {
        let cs: [(Float, Float)] = [(-9.6,-1.5),(-8.6,-0.30),(-7,-0.14),(-5.2,-0.02),(-4.4,0),(-2.2,0.02),(0,0.03),(2.2,0.02),(4.4,0),(5.2,-0.02),(7,-0.14),(8.6,-0.30),(9.6,-1.5)]
        for q in 0..<road.pos.count { let s = Float(q)*2+road.s0, r = road.at(s); for (d,y) in cs { roadMesh.v.append(Vtx(r.p+r.r*d+r.u*y, r.u, V4(1,1,1,1), V2(d,s))) } }
        let w = cs.count; for q in 0..<road.pos.count-1 { for i in 0..<w-1 { let a = UInt32(q*w+i), b = a+UInt32(w); roadMesh.i += [a,a+1,b,a+1,b+1,b] } } }
    func buildProps() {
        let white = V4(0.93,0.95,0.98,1), dark = V4(0.15,0.19,0.30,1), steel = V4(0.45,0.60,0.86,1), red = V4(0.92,0.22,0.16,1)
        // słupy i przewody
        var tops: [[V3]] = [], topS: [Float] = []; func from(_ a: Float, _ st: Float) -> Float { a+st*max(0,((road.s0+8-a)/st).rounded(.up)) }; var s = from(12,43); var n = Int((s-12)/43+0.5)
        while s < road.total-40 { if road.tunnel(s,5) != nil { s += 43; n += 1; continue }
            let r = road.at(s), side: Float = Int(s/620) % 2 == 0 ? 1 : -1, b = r.p + r.r*(7.9*side) - V3(0,1.2,0), t = b + V3(0,11.4,0)
            props.tube(b, t, 0.19, 0.13, dark, seg: 10, cap: true)
            var tp: [V3] = []; for (y,w) in [(Float(-0.5),Float(1.25)),(-1.5,1.0)] { let c = t+V3(0,y,0); props.box(c, r.r*w, V3(0,0.07,0), r.f*0.06, dark); for x in [-w*0.92, -w*0.45, w*0.45, w*0.92] { props.tube(c+r.r*x, c+r.r*x+V3(0,0.24,0), 0.05, 0.035, V4(0.75,0.82,0.92,1), seg: 6, cap: true); tp.append(c+r.r*x+V3(0,0.24,0)) } }
            if n % 3 == 1 { let c = t+V3(0,-2.5,0)+r.r*(0.42*side); props.tube(c-V3(0,0.45,0), c+V3(0,0.4,0), 0.25, 0.25, V4(0.40,0.50,0.66,1), seg: 12, cap: true) }
            let la = t-V3(0,3.6,0), le = la-r.r*(2.1*side)+V3(0,0.35,0); props.tube(la,le,0.045,0.035,dark,seg:6); props.box(le-V3(0,0.07,0),r.r*0.30,V3(0,0.05,0),r.f*0.11,V4(1.0,0.86,0.55,2))
            tops.append(tp); topS.append(s); s += 43; n += 1 }
        for q in 1..<tops.count where topS[q]-topS[q-1] < 50 { for w in 0..<8 { let a = tops[q-1][w], b = tops[q][w]; for k in 0..<10 { let t0 = Float(k)/10, t1 = Float(k+1)/10, sag: (Float) -> V3 = { t in simd_mix(a,b,V3(repeating:t)) - V3(0,4*t*(1-t)*1.1,0) }
            let p = sag(t0), e = sag(t1), d = norm(e-p), c = V4(0.10,0.15,0.28,1); wires.quad(p,p,e,e,d,c, uv: [V2(-1,0),V2(1,0),V2(1,0),V2(-1,0)]) } } }
        // słupki, bariery, znaki na zakrętach
        s = from(20,24); while s < road.total-20 { if road.tunnel(s,1) != nil { s += 24; continue }; let r = road.at(s); for sd: Float in [-1,1] { let b = r.p+r.r*(5.75*sd)
            props.box(b+r.u*0.42, r.r*0.055, r.u*0.46, r.f*0.03, white); props.box(b+r.u*0.74, r.r*0.057, r.u*0.07, r.f*0.033, sd > 0 ? V4(0.16,0.42,0.95,1) : red) }; s += 24 }
        s = from(60,4); while s < min(road.finish+200,road.total-12) { if road.tunnel(s,9) != nil { s += 4; continue }; let r = road.at(s), k = road.at(s+4).k, sea = road.sides(s), sg: Float = sea.0 > 0.5 ? -1 : 1
            let open = max(sea.0,sea.1) > 0.5 && ground(r.p.x+r.r.x*24*sg, r.p.z+r.r.z*24*sg).0 < r.p.y-2.5 && Int(s/170) % 3 != 2
            if k < -0.006 || (open && sg > 0) { let e = road.at(s+4), a = r.p+r.r*6.6, b = e.p+e.r*6.6; props.box(a+r.u*0.35, r.r*0.05, r.u*0.5, r.f*0.05, V4(0.62,0.70,0.84,1))
                for y: Float in [0.74, 0.46] { let m = (a+b)/2+r.u*y; props.box(m, r.r*0.03, r.u*0.09, (b-a)/2, steel) } }
            if k > 0.006 || (open && sg < 0) { let e = road.at(s+4), a = r.p-r.r*6.6, b = e.p-e.r*6.6; props.box(a+r.u*0.35, r.r*0.05, r.u*0.5, r.f*0.05, V4(0.62,0.70,0.84,1)); for y: Float in [0.74,0.46] { props.box((a+b)/2+r.u*y, r.r*0.03, r.u*0.09, (b-a)/2, steel) } }
            if abs(k) > 0.0135, Int(s/4) % 5 == 0 { let sd: Float = k > 0 ? -1 : 1, c = r.p+r.r*(7.15*sd)+r.u*1.65, x = norm(r.r+r.f*0.25*sd), bk = -norm(cross(x, r.u))*(-1), tow = simd_dot(bk, r.f) < 0 ? bk : -bk
                props.tube(r.p+r.r*(7.15*sd)-r.u*0.5, c, 0.045, 0.045, V4(0.72,0.77,0.86,1)); props.box(c, x*0.52, r.u*0.40, tow*0.03, V4(1.0,0.76,0.08,1))
                let g: Float = k > 0 ? 1 : -1; for o: Float in [-0.22, 0.14] { for v: Float in [1,-1] { let tip = c+x*(g*(o+0.20))+tow*0.04, ta = c+x*(g*(o-0.08))+r.u*(0.32*v)+tow*0.04, w = x*(g*0.15); props.quad(tip-w*0.5, tip+w*0.5, ta+w*0.5, ta-w*0.5, tow, V4(0.06,0.08,0.16,1)) } } }
            s += 4 }
        // bramy start / meta
        if !inf { let r = road.at(road.finish), v = V4(0.93,0.23,0.13,1), k = V4(0.13,0.12,0.20,1); for sd: Float in [-1,1] { let a = r.p+r.r*(6.0*sd); props.tube(a-r.u*0.6,a-r.r*(0.35*sd)+r.u*7.4,0.34,0.28,v,seg:18); props.tube(a-r.u*0.1,a+r.u*0.7,0.42,0.40,k,seg:18,cap:true) }   // brama torii na mecie
            props.box(r.p+r.u*5.6,r.r*6.7,r.u*0.24,r.f*0.17,v); props.box(r.p+r.u*6.5,r.r*0.32,r.u*0.68,r.f*0.12,k); for q in 0..<14 { let x0 = -8.2+16.4*Float(q)/14, x1 = -8.2+16.4*Float(q+1)/14, yy: (Float) -> Float = { 7.35+0.0105*$0*$0 }, a = r.p+r.r*x0+r.u*yy(x0), b = r.p+r.r*x1+r.u*yy(x1); props.box((a+b)/2,(b-a)/2,r.u*0.27,r.f*0.27,v); props.box((a+b)/2+r.u*0.36,(b-a)/2*1.01,r.u*0.11,r.f*0.36,k) } }
        for (s, c) in [(Float(24), V4(0.12,0.36,0.90,1)), (road.finish, V4(0.96,0.35,0.16,1))] where s > road.s0+2 && s < road.total { let r = road.at(s)
            if s < 100 { for sd: Float in [-1,1] { props.tube(r.p+r.r*(6*sd)-r.u*0.5, r.p+r.r*(6*sd)+r.u*5.4, 0.16, 0.16, white, seg: 12, cap: true) }
            for k in 0..<24 { let x = -6+0.5*Float(k)+0.25; for y in 0..<2 { props.box(r.p+r.r*x+r.u*(4.35+0.5*Float(y)), r.r*0.25, r.u*0.25, r.f*0.05, (k+y)%2==0 ? white : c) } } }
            for k in 0..<18 { for y in 0..<2 { let x = -4.5+0.5*Float(k)+0.25; let o = r.p+r.r*x+r.f*(0.5*Float(y))+r.u*0.045; props.quad(o-r.r*0.25-r.f*0.25,o+r.r*0.25-r.f*0.25,o+r.r*0.25+r.f*0.25,o-r.r*0.25+r.f*0.25,r.u,(k+y)%2==0 ? white : V4(0.12,0.14,0.2,1)) } } }
    }
    // źdźbła na zboczach: losowa kolejność w kawałku = płynne przerzedzanie z odległością
    var grass: [Blade] = [], grassChunks: [(c: V3, off: Int, n: Int)] = []
    func cell(_ x: Float, _ z: Float) -> UInt64 { UInt64(bitPattern: Int64((x/24).rounded())) &* 73856093 ^ UInt64(bitPattern: Int64(((z-road.zoff)/24).rounded())) &* 19349663 | 1 }
    func growGrass() { let C: Float = 24, cw = Int(Float(nx)*4/C), ch = Int(Float(nz)*4/C); var res = [[Blade]](repeating: [], count: cw*ch)
        res.withUnsafeMutableBufferPointer { b in nonisolated(unsafe) let p = b.baseAddress!; nonisolated(unsafe) let w = self
            DispatchQueue.concurrentPerform(iterations: cw*ch) { q in let ox = w.x0+Float(q%cw)*C, oz = w.z0+Float(q/cw)*C; if w.ground(ox+12,oz+12).1 > 175 { return }; var g = RNG(w.inf ? w.cell(ox,oz) : UInt64(q+3)); var out: [Blade] = []
                for _ in 0..<4000 { let x = ox+g.f()*C, z = oz+g.f()*C, (y,d) = w.ground(x,z); if d < 9.5 || d > 165 || y < 2.2 || g.f() > mixf(1,0.22,smooth(30,60,d)) { continue }
                    let hx = w.ground(x+2,z).0-w.ground(x-2,z).0, hz = w.ground(x,z+2).0-w.ground(x,z-2).0, n = norm(V3(-hx,4,-hz)); if n.y < 0.60 { continue }; if !w.zone.isEmpty && w.zone[min(w.nz-1,Int((z-w.z0)/4+0.5))*w.nx+min(w.nx-1,Int((x-w.x0)/4+0.5))] { continue }
                    func b8(_ v: Float) -> UInt32 { UInt32(clamp(v,0,1)*255) }; out.append(Blade(x: x, y: y-0.05, z: z, k: b8(g.f()) | b8(g.f())<<8 | b8(n.x*0.5+0.5)<<16 | b8(n.z*0.5+0.5)<<24)) }
                p[q] = out } }
        for (q,a) in res.enumerated() where !a.isEmpty { grassChunks.append((V3(x0+Float(q%cw)*C+12, a[a.count/2].y, z0+Float(q/cw)*C+12), grass.count, a.count)); grass += a } }
    static func clump() -> Mesh { var m = Mesh(); var g = RNG(21); for k in 0..<6 { let a = Float(k)*1.05+g.f(), b = V3(cos(a),0,sin(a))*g.r(0.02,0.17), w = V3(cos(a+1.4),0,sin(a+1.4))*g.r(0.014,0.021), H = g.r(0.24,0.50), t = b+V3(cos(a)*0.11,H,sin(a)*0.11), md = simd_mix(b,t,V3(repeating:0.55))+V3(0,H*0.09,0), o = UInt32(m.v.count), c = V4(1,1,1,1), n = V3(0,1,0)
        m.v += [Vtx(b-w,n,c,V2(0,0)),Vtx(b+w,n,c,V2(0,0)),Vtx(md-w*0.75,n,c,V2(0,0.55)),Vtx(md+w*0.75,n,c,V2(0,0.55)),Vtx(t,n,c,V2(0,1))]; m.i += [o,o+1,o+2,o+1,o+3,o+2,o+2,o+3,o+4] }; return m }
    func plant() {
        variants = TreeMesh.all; trees = Array(repeating: [], count: TreeMesh.KT); var g = RNG(77), at: Float = 0
        func put(_ k: Int, _ x: Float, _ z: Float, _ sc: Float) { let (y,dd) = ground(x,z), i = Inst(ps: V4(x,y-0.15,z,sc), rt: V4(g.f()*6.28, g.f()*0.98+(k > 6 ? Float(k-6)*2 : 0), g.f()*6.28, 1)); if dd < 21, let f = road.tunnel(at,14), at < f.a+14 || at > f.b-14 { return }; if occupied(x,z,k < 4 || k > 6 ? 2.2 : 0.4) { return }; trees[k].append(i) }
        var s: Float = inf ? (road.s0/5).rounded(.up)*5 : 0
        while s < road.total { let r = road.at(s); at = s; if inf { g = RNG(UInt64(s/5+0.5) &* 7919 &+ 77) }
            for sd: Float in [-1,1] { for band in 0..<3 {
                let d = [g.r(10.5,20), g.r(20,55), g.r(55,170)][band], p = r.p+r.r*(d*sd)+r.f*g.r(-4,4), (y,ds) = ground(p.x,p.z)
                if ds < 9.8 || y < 1.8 { continue }
                let den = fbm(p.x/48,(p.z-road.zoff)/48,51,2), want: Float = band == 0 ? (sd < 0 ? 0.36 : 0.20) : band == 1 ? 0.55 : 0.8
                let groveB = fbm(p.x/62+7,(p.z-road.zoff)/62,67,2), coast = (sd < 0 ? road.sides(s).0 : road.sides(s).1) > 0.6
                if den > 0.40 && g.f() < want { let u = g.f(); put(coast && u < 0.62 ? 7 : !coast && groveB > 0.56 && band < 2 ? 8 : Int(u*3.99), p.x, p.z, g.r(0.72,1.25)*(band == 0 ? 0.85 : 1.05)) }
                if g.f() < (band == 0 ? 0.42 : 0.5), den > 0.36 { let q = p + V3(g.r(-4,4),0,g.r(-4,4)); let (qy,qd) = ground(q.x,q.z); if qd > 9.6, qy > 1.5 { put(4+Int(g.f()*2.99), q.x, q.z, g.r(0.5,1.5)*(band == 0 ? 0.75 : 1.4)) } } } }
            for _ in 0..<95 { let sd: Float = g.f() < 0.5 ? -1 : 1, d = 5.7+g.f()*4.6, p = r.p+r.r*(d*sd)+r.f*g.r(-2.5,2.5), gd = ground(p.x,p.z)
                if g.f() > smooth(5.6,7.4,d)+0.12 || gd.0 < 1.5 || road.tunnel(s,4) != nil { continue }
                let y = d < 9 ? r.p.y - 0.10 - max(0,d-7)*0.1 - 0.03 + (p.y-r.p.y) : gd.0
                tufts.append(Inst(ps: V4(p.x,y-0.04,p.z,g.r(0.55,1.35)), rt: V4(g.f()*6.28,g.f(),g.f()*6.28,1))); tuftS.append(s) }
            s += 5 }; scatter() }
}

// MARK: drzewa
final class TreeMesh {
    static let KT = 9, all = (0..<9).map { TreeMesh(kind: $0) }   // 0–3 liściaste, 4–6 krzewy, 7 sosna nadmorska, 8 bambus
    var trunk = Mesh(), leaves = Mesh(); var cards = 0
    init(kind: Int) {
        var g = RNG(UInt64(kind*31+5)); struct Clump { var c: V3; var r: V3 }; var cl: [Clump] = []; let bark = V4(0.27,0.21,0.24,1), bark2 = V4(0.33,0.25,0.25,1); var top: Float = 1
        if kind < 4 {
            let H: Float = [9.5,8,11,7][kind], lean = V3(g.r(-0.9,0.9),0,g.r(-0.9,0.9)); var pts: [V3] = []
            for k in 0...6 { let t = Float(k)/6; pts.append(V3(0,H*0.86*t,0)+lean*(t*t)+V3(sin(t*5+Float(kind))*0.22,0,cos(t*4)*0.2)*t) }
            for k in 0..<6 { let t = Float(k)/6; trunk.tube(pts[k], pts[k+1], 0.34*(1-t*0.75), 0.34*(1-(t+0.166)*0.75), bark, seg: 9) }
            for k in 0..<5 { let a = Float(k)/5*6.28; trunk.tube(V3(cos(a)*0.62,-0.15,sin(a)*0.62), V3(cos(a)*0.12,0.75,sin(a)*0.12), 0.07, 0.2, bark, seg: 6) }
            let nb = [9,8,11,7][kind]; let wide: Float = [3.0,3.3,3.1,2.7][kind]
            for b in 0..<nb { let t = 0.40+0.52*Float(b)/Float(nb-1), a = Float(b)*2.4+g.f()*0.7, i = min(5,Int(t*6)), o = simd_mix(pts[i],pts[i+1],V3(repeating: t*6-Float(i))), L = wide*(1.12-0.72*t)*g.r(0.8,1.2)
                let e = o+V3(cos(a)*L,g.r(0.5,1.1),sin(a)*L); trunk.tube(o, simd_mix(o,e,V3(repeating:0.55))-V3(0,0.12,0), 0.12, 0.08, bark2, seg: 6); trunk.tube(simd_mix(o,e,V3(repeating:0.55))-V3(0,0.12,0), e, 0.08, 0.03, bark2, seg: 5)
                let R = g.r(1.15,1.65)*(1.15-0.35*t); cl.append(Clump(c: e+V3(0,0.25,0), r: V3(R*1.25,R*0.60,R*1.25))); if b % 2 == 0 { cl.append(Clump(c: simd_mix(o,e,V3(repeating:0.6))+V3(0,0.75,0), r: V3(R,R*0.55,R))) } }
            cl.append(Clump(c: pts[6]+V3(0,0.7,0), r: V3(1.5,0.95,1.5))); cl.append(Clump(c: pts[6]+V3(0.6,0.05,0.5), r: V3(1.5,0.7,1.4))); top = H+0.6
        } else if kind == 7 {   // sosna: wygięty od wiatru pień i płaskie piętra igieł
            var pts: [V3] = []; for k in 0...7 { let t = Float(k)/7; pts.append(V3(2.3*t*t+sin(t*6)*0.38,8.6*t,cos(t*5)*0.42*t)) }
            for k in 0..<7 { let t = Float(k)/7; trunk.tube(pts[k],pts[k+1],0.33*(1-t*0.72),0.33*(1-(t+0.143)*0.72),V4(0.36,0.24,0.21,1),seg: 9) }
            for b in 0..<8 { let t = 0.42+0.55*Float(b)/7, i = min(6,Int(t*7)), o = simd_mix(pts[i],pts[i+1],V3(repeating: t*7-Float(i))), a = Float(b)*2.55+g.f()*0.5, L = (3.1-1.7*t)*g.r(0.85,1.2), e = o+V3(cos(a)*L+0.35,g.r(0.15,0.6),sin(a)*L), m = simd_mix(o,e,V3(repeating:0.5))-V3(0,0.18,0)
                trunk.tube(o,m,0.11,0.08,bark2,seg: 6); trunk.tube(m,e,0.08,0.03,bark2,seg: 5); let R = g.r(1.2,1.6); cl.append(Clump(c: e+V3(0,0.22,0), r: V3(R*1.30,R*0.34,R*1.30))) }
            cl.append(Clump(c: pts[7]+V3(0,0.25,0), r: V3(1.8,0.55,1.8))); top = 9.2
        } else if kind == 8 {   // kępa bambusa: smukłe łodygi z kolankami, liście zwisają od połowy
            for q in 0..<9 { let a = Float(q)*2.4, R = 0.35+0.95*sqrt(Float(q)/9), b = V3(cos(a)*R,0,sin(a)*R), H = g.r(7.5,11.5), out = V3(cos(a),0,sin(a))*g.r(0.5,1.5); func P(_ t: Float) -> V3 { b+V3(0,H*t*(1-0.06*t),0)+out*(t*t*t) }
                let c = g.f() < 0.75 ? V4(0.40,0.56,0.26,1) : V4(0.62,0.62,0.30,1); for k in 0..<8 { let t = Float(k)/8, u = Float(k+1)/8, r = 0.060*(1-0.7*t); trunk.tube(P(t),P(u),r,r*0.93,c,seg: 6); trunk.tube(P(u)-V3(0,0.03,0),P(u)+V3(0,0.03,0),r*1.35,r*1.35,V4(0.72,0.74,0.50,1),seg: 6) }
                for k in 0..<4 { let t = 0.50+0.16*Float(k), h = g.f()*6.28; cl.append(Clump(c: P(min(t,1))+V3(cos(h)*0.45,-0.05,sin(h)*0.45), r: V3(0.80,0.62,0.80))) } }; top = 10.5
        } else { for _ in 0..<(kind == 4 ? 4 : 6) { let R = g.r(0.55,0.95); cl.append(Clump(c: V3(g.r(-1.1,1.1),R*0.55,g.r(-1.1,1.1)), r: V3(R*1.15,R*0.85,R*1.15))) }; top = 1.6 }
        struct Card { var p, n: V3; var c: V4 }; var cs: [Card] = []; let ctr = V3(0, top*0.62, 0)
        for c in cl { let n = Int(c.r.x*c.r.x*(kind < 4 ? 21 : kind == 7 ? 24 : 34))+(kind == 8 ? 4 : 8)
            for _ in 0..<n { let z = g.r(-0.75,1), a = g.f()*6.283, q = sqrt(max(0,1-z*z)), d = V3(q*cos(a),z,q*sin(a)), rr = g.r(0.62,1.0), p = c.c+d*c.r*rr
                let nn = norm(norm(d/c.r)*0.72 + norm(p-ctr)*0.35 + V3(0,0.12,0)); let hh = clamp(0.5*(z+1)*0.6 + 0.4*p.y/top - 0.12, 0, 1)
                cs.append(Card(p: p, n: nn, c: V4((kind < 4 ? 0.52 : kind == 7 ? 0.43 : 0.40)*g.r(0.75,1.2), hh, g.f(), g.f()))) } }
        for k in stride(from: cs.count-1, to: 0, by: -1) { cs.swapAt(k, Int(g.f()*Float(k))) }
        cards = cs.count; for c in cs { leaves.quad(c.p,c.p,c.p,c.p,c.n,c.c, uv: [V2(0,0),V2(1,0),V2(1,1),V2(0,1)]) }
    }
    static func tuft() -> Mesh { var m = Mesh(); var g = RNG(9); for _ in 0..<11 { let a = g.f()*6.28, b = V3(cos(a),0,sin(a))*g.r(0,0.22), w = V3(cos(a+1.3),0,sin(a+1.3))*0.026, H = g.r(0.18,0.42), t = b*1.9+V3(cos(a)*0.08,H,sin(a)*0.08); let c = V4(0.24,0.52,0.16,1), o = UInt32(m.v.count)
        let md = simd_mix(b,t,V3(repeating:0.5))+V3(0,H*0.1,0); m.v += [Vtx(b-w,V3(0,1,0),c,V2(0,0)),Vtx(b+w,V3(0,1,0),c,V2(0,0)),Vtx(md-w*0.8,V3(0,1,0),c,V2(0.4,0.5)),Vtx(md+w*0.8,V3(0,1,0),c,V2(0.4,0.5)),Vtx(t,V3(0,1,0),c,V2(1,1))]; m.i += [o,o+1,o+2,o+1,o+3,o+2,o+2,o+3,o+4] }; return m }
}

// MARK: cumulusy (kłęby układane w wieże)
func makeClouds() -> [Puff] {
    var g = RNG(4242), out: [Puff] = []
    func cluster(_ az: Float, _ el: Float, _ W: Float, _ H: Float, _ z: Float, _ nBig: Int) {
        var big: [(V3, Float)] = []
        let peaks = (0..<3).map { _ in (g.r(-0.55,0.55), g.r(0.55,1), g.r(0.22,0.42)) }
        func env(_ x: Float) -> Float { var e: Float = 0.22*(1-x*x); for p in peaks { e = max(e, p.1*exp(-pow((x-p.0)/p.2,2))) }; return e }
        for k in 0..<nBig { let x = -0.95+1.9*(Float(k)+g.f())/Float(nBig), e = env(x), layers = max(1, Int(e*4.5)); for l in 0..<layers { let r = W*g.r(0.13,0.21)*(1-0.35*Float(l)/Float(layers)); let y = (Float(l)+0.35)/Float(layers)*e*H; big.append((V3(x*W+g.r(-0.05,0.05)*W, y, g.r(-0.1,0.1)*W), r)) } }
        func add(_ p: V3, _ r: Float, _ n: V3) { let e = el+p.y; if e < -0.04 { return }; let a = az+p.x/max(cos(e),0.4); for o: Float in [-1,0,1] { let q = a+o*2 * .pi; if q > -0.3 && q < 6.6 { out.append(Puff(a: V4(q,e,r,z+p.z), n: V4(n,0), c: V4(el,H,0,g.f()))) } } }
        for (p,r) in big { let gn = norm(V3(p.x/W*0.9, p.y/H*0.9-0.05, 0.6)); add(p, r, gn)
            for _ in 0..<9 { let a = g.f()*6.283, zz = g.r(0.0,0.95), q = sqrt(1-zz*zz), d = V3(q*cos(a), q*sin(a)*0.95+0.08, zz), r2 = r*g.r(0.30,0.55), p2 = p+d*r*0.86; let n2 = norm(d*0.38+gn*0.85); add(p2, r2, n2)
                for _ in 0..<5 { let b = g.f()*6.283, z3 = g.r(0.1,0.95), q3 = sqrt(1-z3*z3), d3 = V3(q3*cos(b),q3*sin(b)+0.15,z3); add(p2+d3*r2*0.88, r2*g.r(0.28,0.5), norm(d3*0.18+n2*0.95)) } } } }
    for k in 0..<15 { let az = Float(k)/15*6.283+g.r(-0.12,0.12), W = g.r(0.24,0.46); cluster(az, g.r(0.045,0.085), W, W*g.r(0.85,1.35), 0, 9) }
    for k in 0..<20 { let az = Float(k)/20*6.283+g.r(-0.12,0.12), W = g.r(0.07,0.15); cluster(az, g.r(0.03,0.055), W, W*g.r(0.5,0.9), -0.5, 6) }
    for _ in 0..<11 { let W = g.r(0.04,0.10); cluster(g.f()*6.283, g.r(0.42,0.95), W, W*g.r(0.35,0.6), 0.3, 6) }
    return out
}
