import Foundation
import simd
struct SVtx { var px, py, pz, nx, ny, nz, r, g, b, a, b0, b1, b2, b3, w0, w1, w2, w3: Float }

// MARK: ciało z pól odległości -> gładka siatka (surface nets)
@inline(__always) func smin(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k-abs(a-b),0)/k; return min(a,b)-h*h*k*0.25 }
@inline(__always) func sCone(_ p: V3, _ a: V3, _ b: V3, _ ra: Float, _ rb: Float) -> Float { let pa = p-a, ba = b-a, t = clamp(dot(pa,ba)/dot(ba,ba),0,1); return length(pa-ba*t)-mixf(ra,rb,t) }
@inline(__always) func sEll(_ p: V3, _ c: V3, _ r: V3) -> Float { let q = (p-c)/r, k0 = length(q), k1 = length((p-c)/(r*r)); return k1 < 1e-6 ? -min(r.x,min(r.y,r.z)) : k0*(k0-1)/k1 }
func surfaceNets(_ lo: V3, _ hi: V3, _ c: Float, _ f: @escaping (V3) -> Float) -> (v: [V3], n: [V3], i: [UInt32]) {
    let nx = Int((hi.x-lo.x)/c)+2, ny = Int((hi.y-lo.y)/c)+2, nz = Int((hi.z-lo.z)/c)+2
    var g = [Float](repeating: 0, count: nx*ny*nz)
    g.withUnsafeMutableBufferPointer { b in nonisolated(unsafe) let p = b.baseAddress!; nonisolated(unsafe) let ff = f
        DispatchQueue.concurrentPerform(iterations: nz) { z in for y in 0..<ny { for x in 0..<nx { p[(z*ny+y)*nx+x] = ff(lo+V3(Float(x),Float(y),Float(z))*c) } } } }
    var id = [Int32](repeating: -1, count: g.count), v: [V3] = [], n: [V3] = [], ix: [UInt32] = []
    let sx = 1, sy = nx, sz = nx*ny, off = [0,sx,sy,sx+sy,sz,sz+sx,sz+sy,sz+sx+sy]
    let ed = [(0,1),(2,3),(4,5),(6,7),(0,2),(1,3),(4,6),(5,7),(0,4),(1,5),(2,6),(3,7)]
    for z in 0..<nz-1 { for y in 0..<ny-1 { for x in 0..<nx-1 { let q = (z*ny+y)*nx+x; var m = 0; for k in 0..<8 where g[q+off[k]] < 0 { m |= 1<<k }; if m == 0 || m == 255 { continue }
        var s = V3.zero, cnt: Float = 0; for (a,b) in ed where (m>>a & 1) != (m>>b & 1) { let ga = g[q+off[a]], gb = g[q+off[b]], t = ga/(ga-gb); let pa = V3(Float(a&1),Float(a>>1&1),Float(a>>2)), pb = V3(Float(b&1),Float(b>>1&1),Float(b>>2)); s += pa+(pb-pa)*t; cnt += 1 }
        let p = lo+(V3(Float(x),Float(y),Float(z))+s/cnt)*c; id[q] = Int32(v.count); v.append(p); let e = c*0.7
        n.append(norm(V3(f(p+V3(e,0,0))-f(p-V3(e,0,0)), f(p+V3(0,e,0))-f(p-V3(0,e,0)), f(p+V3(0,0,e))-f(p-V3(0,0,e))))) } } }
    for z in 1..<nz-1 { for y in 1..<ny-1 { for x in 1..<nx-1 { let q = (z*ny+y)*nx+x, s0 = g[q] < 0
        for (d,a,b) in [(sx,sy,sz),(sy,sz,sx),(sz,sx,sy)] where s0 != (g[q+d] < 0) { let i0 = id[q], i1 = id[q-a], i2 = id[q-a-b], i3 = id[q-b]; if min(min(i0,i1),min(i2,i3)) >= 0 { ix += (s0 ? [i0,i1,i2,i0,i2,i3] : [i0,i2,i1,i0,i3,i2]).map { UInt32($0) } } } } } }
    return (v,n,ix)
}

// MARK: postać anime (VRoid, przerobiona przez tools/bake_vrm.py)
final class Avatar {
    var v: [SVtx] = [], i: [UInt32] = [], par: [Int] = [], pos: [V3] = [], hum: [String: Int] = [:], tail: [V3?] = [], mats: [V4] = [], face: [Float] = [], hair: [Bool] = [], finger: [Float] = [], kid: [Int] = []; let png: String
    init(_ name: String) {
        let dir = Bundle.main.path(forResource: name, ofType: "bin").map { ($0 as NSString).deletingLastPathComponent } ?? "Resources"; png = "\(dir)/\(name).png"
        let d = try! Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(name).bin")), hn = Int(d.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }), h = try! JSONSerialization.jsonObject(with: d.subdata(in: 4..<4+hn)) as! [String: Any]
        func v3(_ a: Any?) -> V3? { (a as? [NSNumber]).map { V3($0[0].floatValue,$0[1].floatValue,$0[2].floatValue) } }
        for n in h["nodes"] as! [[String: Any]] { let k = par.count; par.append((n["p"] as! NSNumber).intValue); pos.append(v3(n["pos"])!); tail.append(v3(n["tail"])); let q = n["h"] as! String; if q != "" { hum[q] = k }; hair.append((n["n"] as! String).hasPrefix("HairJoint")); finger.append(["Index","Middle","Ring","Little"].contains { q.contains($0) } ? (q.hasPrefix("left") ? 1 : -1) : 0) }
        kid = par.indices.map { p in par.firstIndex(of: p) ?? -1 }
        for m in h["mats"] as! [[String: Any]] { for k in ["col","sh"] { let c = m[k] as! [NSNumber]; mats.append(V4(c[0].floatValue,c[1].floatValue,c[2].floatValue,(m["cat"] as! NSNumber).floatValue)) } }
        let nv = (h["nv"] as! NSNumber).intValue, ni = (h["ni"] as! NSNumber).intValue; var o = 4+hn; v = d.subdata(in: o..<o+nv*72).withUnsafeBytes { Array($0.bindMemory(to: SVtx.self)) }; o += nv*72; i = d.subdata(in: o..<o+ni*4).withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
        // szorty dopasowane do bioder modelu
        let hip = pos[hum["leftUpperLeg"]!], kn = pos[hum["leftLowerLeg"]!], hx = abs(hip.x), hb = Float(hum["hips"]!), lb = Float(hum["leftUpperLeg"]!), rb = Float(hum["rightUpperLeg"]!), y0 = hip.y-0.235, zc = hip.z
        let m = surfaceNets(V3(-0.24,y0-0.05,-0.2), V3(0.24,1.07,0.2), 0.0075) { q in let p = V3(abs(q.x),q.y,q.z-zc); var f = sEll(p,V3(0,0.950,0.000),V3(0.124,0.090,0.090)); f = smin(f,sCone(p,V3(hx,hip.y,0.004),V3(hx*0.98,y0,0.004),0.092,0.100),0.05); f = smin(f,sEll(p,V3(0.052,0.885,0.045),V3(0.080,0.088,0.068)),0.06); f += 0.0035*sin(p.y*52+p.x*36+sin(p.z*30)*1.4)*smooth(0.93,0.78,p.y); return max(max(f,y0-p.y),-max(sCone(p,V3(hx,hip.y-0.05,0.004),V3(hx*0.98,y0-0.05,0.004),0.082,0.092),p.y-y0-0.05)) }
        let base = UInt32(v.count), mi = Float(mats.count/2); mats += [V4(0.115,0.125,0.19,5),V4(0.06,0.065,0.13,5)]; _ = kn
        for (p,n) in zip(m.v,m.n) { let w = smooth(hip.y+0.05,hip.y-0.09,p.y), l = smooth(0.03,-0.03,p.x); v.append(SVtx(px:p.x,py:p.y,pz:p.z,nx:n.x,ny:n.y,nz:n.z,r:p.x,g:p.y,b:5,a:mi,b0:hb,b1:lb,b2:rb,b3:hb,w0:1-w,w1:w*l,w2:w*(1-l),w3:0)) }; i += m.i.map { $0+base }
        // mimika: mrugnięcie, uśmiech, śmiech, zaskoczenie
        face = [Float](repeating: 0, count: v.count*12); if let q = try? Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(name).face")) { q.withUnsafeBytes { b in let n = Int(b.loadUnaligned(as: UInt32.self)); for k in 0..<n where 4+(k+1)*52 <= b.count { let o = 4+k*52, r = Int(b.loadUnaligned(fromByteOffset: o, as: UInt32.self)); if r < v.count { for c in 0..<12 { face[r*12+c] = b.loadUnaligned(fromByteOffset: o+4+c*4, as: Float.self) } } } } }
    }
}
enum Board {
    static func board() -> (Mesh, Mesh) { var m = Mesh(); let org = V4(0.98,0.52,0.10,60), grip = V4(0.98,0.60,0.16,60), dk = V4(0.80,0.30,0.08,60)
        func w(_ t: Float) -> Float { 0.118*pow(max(0,1-pow(abs(t),4.5)),0.5) }; let N = 28; func y(_ t: Float) -> Float { 0.125+0.035*smooth(0.72,1,abs(t)) }
        for k in 0..<N { let a = -1+2*Float(k)/Float(N), b = -1+2*Float(k+1)/Float(N), za = a*0.47, zb = b*0.47, up = norm(V3(0,1,-(y(b)-y(a))/(zb-za)))
            m.quad(V3(-w(a),y(a),za),V3(w(a),y(a),za),V3(w(b),y(b),zb),V3(-w(b),y(b),zb),up, abs(a) < 0.09 ? V4(1,0.93,0.80,60) : k % 2 == 0 ? org : grip); let th: Float = 0.016
            m.quad(V3(-w(a),y(a)-th,za),V3(w(a),y(a)-th,za),V3(w(b),y(b)-th,zb),V3(-w(b),y(b)-th,zb),-up,dk); for s: Float in [-1,1] { m.quad(V3(s*w(a),y(a),za),V3(s*w(b),y(b),zb),V3(s*w(b),y(b)-th,zb),V3(s*w(a),y(a)-th,za),V3(s,0,0),dk) } }
        let deck = m; m = Mesh(); for z: Float in [-0.29,0.29] { m.box(V3(0,0.085,z),V3(0.035,0,0),V3(0,0.026,0),V3(0,0,0.03),V4(0.70,0.76,0.86,60)); m.tube(V3(-0.10,0.052,z),V3(0.10,0.052,z),0.014,0.014,V4(0.70,0.76,0.86,60))
            for s: Float in [-1,1] { m.tube(V3(s*0.075,0.045,z),V3(s*0.125,0.045,z),0.045,0.045,V4(0.86,0.24,0.55,60),seg:16,cap:true); m.tube(V3(s*0.1255,0.045,z),V3(s*0.129,0.045,z),0.018,0.018,V4(1,0.9,0.7,60),seg:10,cap:true) } }; return (deck,m) }
}

// MARK: poza i kinematyka
struct Pose { var pel, chest, hl, hr: V3; var py, cy, hy, tuck: Float
    static func mix(_ a: Pose, _ b: Pose, _ t: Float) -> Pose { let q = V3(repeating: t); return Pose(pel: simd_mix(a.pel,b.pel,q), chest: simd_mix(a.chest,b.chest,q), hl: simd_mix(a.hl,b.hl,q), hr: simd_mix(a.hr,b.hr,q), py: mixf(a.py,b.py,t), cy: mixf(a.cy,b.cy,t), hy: mixf(a.hy,b.hy,t), tuck: mixf(a.tuck,b.tuck,t)) }
    static let cruise = Pose(pel: V3(0,0.905,0.02), chest: V3(0.01,0.42,-0.08), hl: V3(-0.47,-0.13,-0.16), hr: V3(0.47,-0.10,0.12), py: 0.75, cy: 0.30, hy: 0.05, tuck: 0)
    static let tucked = Pose(pel: V3(0,0.73,0.12), chest: V3(0.02,0.29,-0.31), hl: V3(-0.24,-0.20,0.33), hr: V3(0.27,-0.20,0.34), py: 0.55, cy: 0.12, hy: 0, tuck: 1)
    static let jump = Pose(pel: V3(0,0.82,0.02), chest: V3(0,0.38,-0.13), hl: V3(-0.50,0.22,-0.12), hr: V3(0.50,0.26,0.10), py: 0.7, cy: 0.2, hy: 0, tuck: 0.3)
    static let push = Pose(pel: V3(0,0.90,-0.08), chest: V3(0,0.38,-0.20), hl: V3(-0.36,-0.16,-0.34), hr: V3(0.38,-0.18,0.30), py: 0.2, cy: 0.05, hy: 0, tuck: 0)
    static let aero = Pose(pel: V3(0,0.75,0.13), chest: V3(0.02,0.16,-0.42), hl: V3(-0.13,-0.20,0.46), hr: V3(0.13,-0.20,0.46), py: 0.42, cy: 0.05, hy: 0, tuck: 1)   // ręce za siebie
    static let sprawl = Pose(pel: V3(0,0.86,0.02), chest: V3(0.02,0.42,0.03), hl: V3(-0.50,0.26,-0.12), hr: V3(0.52,-0.12,-0.10), py: 0.35, cy: 0.1, hy: 0.35, tuck: 0)
    static let cheer = Pose(pel: V3(0,0.915,0.0), chest: V3(0,0.44,0.02), hl: V3(-0.30,0.62,-0.04), hr: V3(0.30,0.62,-0.04), py: 0.6, cy: 0.1, hy: 0, tuck: 0)
    static func slide(_ s: Float) -> Pose { s > 0 ? Pose(pel: V3(0.20,0.62,0.10), chest: V3(0.27,0.27,-0.12), hl: V3(-0.44,0.28,-0.10), hr: V3(0.33,-0.46,0.05), py: 1.2, cy: 0.75, hy: 0.15, tuck: 0.2)
        : Pose(pel: V3(-0.24,0.60,0.12), chest: V3(-0.24,0.30,-0.12), hl: V3(-0.33,-0.46,0.08), hr: V3(0.44,0.28,-0.02), py: 0.25, cy: 0.0, hy: -0.12, tuck: 0.2) }
}
func ydir(_ a: Float) -> V3 { V3(sin(a),0,-cos(a)) }
func basis(_ y: V3, _ ref: V3) -> float3x3 { let a = norm(y), z = norm(ref-a*dot(ref,a)), x = cross(a,z); return float3x3(x,a,z) }
func ik(_ a: V3, _ t: V3, _ l1: Float, _ l2: Float, _ pole: V3) -> (V3, V3) { var d = t-a; var L = length(d); d = norm(d); L = clamp(L,0.05,(l1+l2)*0.998); let c = clamp((l1*l1+L*L-l2*l2)/(2*l1*L),-1,1), p = norm(pole-d*dot(pole,d)); return (a+d*(l1*c)+p*(l1*sqrt(max(0,1-c*c))), a+d*L) }

func rotF(_ a: V3, _ b: V3) -> float3x3 { let c = dot(a,b), v = cross(a,b); if c < -0.999 { return matrix_identity_float3x3 }; let k = 1/(1+c); return float3x3(V3(v.x*v.x*k+c,v.x*v.y*k+v.z,v.x*v.z*k-v.y),V3(v.x*v.y*k-v.z,v.y*v.y*k+c,v.y*v.z*k+v.x),V3(v.x*v.z*k+v.y,v.y*v.z*k-v.x,v.z*v.z*k+c)) }
func upF(_ up: V3, _ f: V3) -> float3x3 { let u = norm(up), b = -norm(f-u*dot(f,u)); return float3x3(cross(u,b),u,b) }      // kolumny: prawo, góra, tył
func axR(_ a: V3, _ t: Float) -> float3x3 { float3x3(simd_quatf(angle: t, axis: a)) }
// bezwładność ciała: tułów prowadzi, ręce podążają po łuku wokół barku, każda trochę inaczej
struct ArmState { var d = V3(0,-1,0), w = V3.zero, r: Float = 0.4, vr: Float = 0, pole = V3(0,-1,0), wp: Float = 0, ok = false
    mutating func go(_ td: V3, _ tr: Float, _ tp: V3, _ dt: Float, _ om: Float) { if !ok { d = td; r = tr; pole = tp; ok = true; return }; if dt <= 0 { return }; let n = max(1,Int((dt*120).rounded(.up))), h = dt/Float(n)
        for _ in 0..<n { let c = cross(d,td), s = length(c), an = atan2(s,dot(d,td)); let e = s > 1e-5 ? c/s*an : .zero; w += (e*om*om-w*(2*0.82*om))*h; let l = length(w); if l > 11 { w *= 11/l }; d = norm(d+cross(w,d)*h); vr += ((tr-r)*om*om-vr*2*om)*h; r += vr*h; let pp = pole-d*dot(pole,d), pl = length(pp); if pl > 1e-3 { pole = pp/pl }   // łokieć obraca się wokół osi ręki z bezwładnością, nigdy nie przeskakuje
            let q = tp-d*dot(tp,d), m = length(q); var f: Float = 0; if m > 1e-3 { let g = q/m; f = atan2(dot(cross(pole,g),d),dot(pole,g))*70*min(1,m*1.6) }; wp = clamp(wp+(f-wp*17)*h,-6,6); pole = norm(pole*cos(wp*h)+cross(d,pole)*sin(wp*h)) } } }
struct BodyState { var x = [Float](), v = [Float]()
    mutating func go(_ p: Pose, _ dt: Float, _ om: Float) -> Pose { let t = [p.pel.x,p.pel.y,p.pel.z,p.chest.x,p.chest.y,p.chest.z,p.py,p.cy,p.hy,p.tuck]; if x.isEmpty { x = t; v = t.map { _ in 0 } } else if dt > 0 { let n = max(1,Int((dt*120).rounded(.up))), h = dt/Float(n); for _ in 0..<n { for i in 0..<10 { let o = i < 3 ? om*1.15 : i == 8 ? om*0.8 : om; v[i] += ((t[i]-x[i])*o*o-v[i]*2*0.95*o)*h; x[i] += v[i]*h } } }
        var q = p; q.pel = V3(x[0],x[1],x[2]); q.chest = V3(x[3],x[4],x[5]); q.py = x[6]; q.cy = x[7]; q.hy = x[8]; q.tuck = x[9]; return q } }
final class HairState { var arm = [ArmState(),ArmState()], body = BodyState(); var cur: [V3] = [], prev: [V3] = [], acc: Float = 0 }
struct RiderOut { var bones: [M4], deck: M4, wheels: M4 }
// stopa odpychająca: 0,15–0,58 cofa się po asfalcie razem z ziemią, potem unosi się z tyłu i łagodnie wraca do przodu
func stride(_ k: Float) -> (Float, Float, Float) { let a: Float = -0.36, b: Float = 0.40; if k >= 0.15 && k <= 0.58 { let u = (k-0.15)/0.43; return (mixf(a,b,u),0.012+0.05*smooth(0.75,1,u),0.55*smooth(0.6,1,u)) }
    let u = (k > 0.58 ? k-0.58 : k+0.42)/0.57, m: Float = (b-a)/0.43*0.57, u2 = u*u, u3 = u2*u, s = sin(u * .pi); return ((2*u3-3*u2+1)*b+(u3-2*u2+u)*m+(3*u2-2*u3)*a+(u3-u2)*m,0.012+0.05*(1-smooth(0,0.3,u))+0.17*s*s,0.55*(1-smooth(0.15,0.65,u))-0.22*sin(smooth(0.5,1,u) * .pi)) }
extension Pose { static func pushing(_ k: Float) -> Pose { var q = Pose.push; let A = cos(2 * .pi*(k-0.13)), dn = sin(clamp((k-0.05)/0.55,0,1) * .pi); q.pel += V3(-0.035,-0.075*dn,-0.02*dn); q.chest += V3(-0.03,-0.02*dn,-0.10*dn); q.hr = V3(0.36,-0.17+0.05*abs(A),0.02+0.30*A); q.hl = V3(-0.36,-0.17+0.05*abs(A),0.02-0.30*A); q.cy += 0.10*A; return q } }
func riderBones(_ av: Avatar, _ hs: HairState, _ dt: Float, _ ps0: Pose, boardYaw: Float, footLift: Float, roll: Float, wind: Float, sway: Float, t: Float, push: Float, kick: Float, fall: Float, root: M4) -> RiderOut {
    let ps = hs.body.go(ps0,dt,10); let N = av.pos.count; var R = [float3x3](repeating: matrix_identity_float3x3, count: N), P = av.pos, set = [Bool](repeating: false, count: N); func h(_ s: String) -> Int { av.hum[s]! }
    let cR = cos(roll), sR = sin(roll), piv = V3(0,0.13,0); func L(_ p: V3) -> V3 { let q = p-piv; return V3(q.x*cR-q.y*sR,q.x*sR+q.y*cR,q.z)+piv }     // ciało pochyla się nad deską, koła zostają płasko
    let wob = fall*sin(t*17)*0.14, bob = sin(t*8.3)*0.005*min(wind,1)+sin(t*2.1)*0.006
    let pel = L(ps.pel+V3(wob,bob+footLift*0.7-fall*0.10,0)), off = norm(ps.chest+V3(-wob*1.5,0,-fall*0.18)), up = norm(L(ps.pel+off)-L(ps.pel)), Y = V3(0,1,0), pf = ydir(ps.py), cf = ydir(ps.cy)
    let mid = norm(pf+cf); func S(_ k: String, _ m: float3x3) { if let q = av.hum[k] { R[q] = m; set[q] = true } }
    S("hips",upF(simd_mix(Y,up,V3(repeating:0.55)),pf)); S("spine",upF(simd_mix(Y,up,V3(repeating:0.95)),norm(pf*0.6+mid*0.4))); S("chest",upF(up,mid)); S("upperChest",upF(norm(up+ydir(ps.cy)*0.10*ps.tuck),cf)); S("neck",upF(norm(up*0.55+Y*0.6),norm(cf+ydir(ps.hy)))); S("head",upF(norm(Y+up*0.16-ydir(ps.hy)*0.05),ydir(ps.hy)))
    let hipI = h("hips"); func fk(_ k: Int) { let p = av.par[k]; if k == hipI { P[k] = pel } else if p >= 0 { P[k] = P[p]+R[p]*(av.pos[k]-av.pos[p]); if !set[k] { R[k] = R[p] } } }
    let ch = pel+up*0.405, cr = V3(cos(ps.cy),0,sin(ps.cy)), bf = ydir(boardYaw), br = V3(cos(boardYaw),0,sin(boardYaw)); let tilt = clamp(roll*0.38,-0.17,0.17), dU = norm(Y-br*tilt), dR = norm(cross(bf,dU))
    // kolejność: węzły są posortowane od korzenia, kończyny liczone w chwili dojścia do barku/biodra
    for k in 0..<N { if av.hair[k] { continue }; fk(k)
        for (sd,nm,tg0) in [(Float(-1),"left",ps.hl),(1,"right",ps.hr)] {
            if k == av.hum[nm+"Shoulder"] { let A = hs.arm[sd < 0 ? 0 : 1]; if A.ok { let c = cross(V3(0,-1,0)+cr*(0.9*sd),A.d), l = length(c); if l > 0.01 { R[k] = axR(c/l,min(0.26,l*0.20))*R[k]; set[k] = true } } }     // obojczyk idzie za ręką
            if k == av.hum[nm+"UpperArm"] { let e = h(nm+"LowerArm"), w = h(nm+"Hand"), l1 = distance(av.pos[k],av.pos[e]), l2 = distance(av.pos[e],av.pos[w]), tg = ch+V3(tg0.x*cR-tg0.y*sR,tg0.x*sR+tg0.y*cR,tg0.z)*0.95+V3(wob+sin(t*1.13+sd*2)*0.018,sin(t*1.7+sd*1.3)*0.022+sin(t*3.9+sd)*0.008*min(wind,1.3)+abs(wob)*2,sin(t*1.41+sd*0.8)*0.020)
                let ai = sd < 0 ? 0 : 1, bk = -cf, out = cr*sd; var to = tg-P[k]; let s0 = P[av.hum["spine"]!], s1 = P[av.hum["upperChest"] ?? av.hum["chest"]!]-s0; do { let hp = P[k]+to, u = clamp(dot(hp-s0,s1)/dot(s1,s1),-0.6,1.1), cp = s0+s1*u, q = hp-cp, l = length(q); if l < 0.20 { to += (l > 0.02 ? q/l : out)*(0.20-l) } }
                let td = norm(to), db = dot(td,bk); var tp = V3(0,-0.75,0)+bk*0.5+out*0.40; tp = simd_mix(tp,out*0.85+V3(0,0.25,0),V3(repeating:smooth(0.25,0.85,db))); tp = simd_mix(tp,out*0.7+bk*0.5-V3(0,0.25,0),V3(repeating:smooth(0.25,0.8,td.y)))
                hs.arm[ai].go(td,clamp(length(to),0.16,(l1+l2)*0.975),norm(tp),dt,sd < 0 ? 8.4 : 7.4); let A = hs.arm[ai], hint = A.pole; let (el,wr) = ik(P[k],P[k]+A.d*A.r,l1,l2,hint); var pole = el-(P[k]+wr)/2; if length(pole) < 0.02 { pole = hint }; let bz = V3(0,0,1)
                S(nm+"UpperArm",basis(el-P[k],pole)*basis(av.pos[e]-av.pos[k],bz).transpose); S(nm+"LowerArm",basis(wr-el,pole)*basis(av.pos[w]-av.pos[e],bz).transpose); let wl = length(A.w), lag = wl > 0.01 ? axR(A.w/wl,-min(0.45,wl*0.055)) : matrix_identity_float3x3; R[w] = lag*R[e]*axR(V3(0,0,1),-0.22*sd); set[w] = true }
            if k == av.hum[nm+"UpperLeg"] { let kn = h(nm+"LowerLeg"), an = h(nm+"Foot"), l1 = distance(av.pos[k],av.pos[kn]), l2 = distance(av.pos[kn],av.pos[an]); let front = sd < 0, z: Float = front ? 0.225 : -0.215, fy: Float = front ? 0.72 : 1.22
                var fd = norm(ydir(boardYaw+fy)-dU*dot(ydir(boardYaw+fy),dU)), sole = V3(0,footLift+0.127,0)+bf*z-br*0.035-V3(0,0.0,0)+dU*0, fu = dU; sole.y += dot(sole,br)*(-tilt)*1.0
                if !front && push > 0 { let (fz,fy1,tip) = stride(kick); sole = simd_mix(sole,V3(0.20,fy1,fz),V3(repeating:push)); sole.y += push*(1-push)*0.34; fd = norm(simd_mix(fd,V3(0,-tip,-1),V3(repeating:push))); fu = norm(Y-fd*dot(Y,fd)) }
                let ank = sole+fu*av.pos[an].y-fd*0.03; let pole = norm(fd*0.9+pf*0.35+V3(0,0.12,0)); let (kp,ap) = ik(P[k],ank,l1,l2,pole); var pv = kp-(P[k]+ap)/2; if length(pv) < 0.02 { pv = pole }; let bz = V3(0,0,-1)
                S(nm+"UpperLeg",basis(kp-P[k],pv)*basis(av.pos[kn]-av.pos[k],bz).transpose); S(nm+"LowerLeg",basis(ap-kp,pv)*basis(av.pos[an]-av.pos[kn],bz).transpose); R[an] = upF(fu,fd); set[an] = true } }
        if av.finger[k] != 0 { R[k] = R[av.par[k]]*axR(V3(0,0,av.finger[k]),0.24+0.10*wind) } }
    // włosy: łańcuchy sprężyste z pędem powietrza i kolizją z głową oraz plecami
    let hd = h("head"), ucI = av.hum["upperChest"] ?? h("chest"), hc = P[hd]+R[hd]*V3(0,0.085,0.0), c0 = P[ucI]+R[ucI]*V3(0,0.10,0.0), c1 = P[h("spine")]; let fresh = hs.cur.count != N; if fresh { hs.cur = [V3](repeating: .zero, count: N); hs.prev = hs.cur }
    hs.acc = min(hs.acc+dt,0.05); let steps = fresh ? 1 : Int(hs.acc*60); hs.acc -= Float(steps)/60; let back = V3(0,0,1)
    for st in 0...max(steps,0) { let live = st < steps || fresh
        for k in 0..<N where av.hair[k] { let p = av.par[k]; P[k] = P[p]+R[p]*(av.pos[k]-av.pos[p]); let tb = av.tail[k] ?? (av.pos[k]+norm(av.pos[k]-av.pos[p])*0.05), o = tb-av.pos[k], len = max(length(o),0.008), rd = norm(R[p]*(o/len)); if fresh { hs.cur[k] = P[k]+rd*len; hs.prev[k] = hs.cur[k] }
            if live { let gust = 0.75+0.35*sin(t*7.3+P[k].x*22)+0.25*sin(t*12.1+Float(k)*0.7); let ext = V3(sway*1.1+sin(t*5.1+Float(k)*0.9)*0.28*min(wind,1),-0.95-1.3*footLift*8*0+sin(t*9+Float(k))*0.35*min(wind,1),0)+back*(wind*2.5*gust); var n = hs.cur[k]+(hs.cur[k]-hs.prev[k])*0.62+(rd*1.15+ext)*(len*0.16)
                n = P[k]+norm(n-P[k])*len; let q = n-hc; if length(q) < 0.112 { n = hc+norm(q)*0.112 }; let ab = c1-c0, u = clamp(dot(n-c0,ab)/dot(ab,ab),0,1), cp = c0+ab*u, w = n-cp; if length(w) < 0.128 { n = cp+norm(w)*0.128 }; n = P[k]+norm(n-P[k])*len; hs.prev[k] = hs.cur[k]; hs.cur[k] = n }
            R[k] = rotF(rd,norm(hs.cur[k]-P[k]))*R[p] } }
    let bones = (0..<N).map { k -> M4 in let r = R[k], o = P[k]-r*av.pos[k]; return root*M4(V4(r.columns.0,0),V4(r.columns.1,0),V4(r.columns.2,0),V4(o,1)) }
    let wh = M4(V4(br,0),V4(0,1,0,0),V4(-bf,0),V4(0,footLift,0,1)), c = V3(0,0.085+footLift,0), dk = M4(V4(dR,0),V4(dU,0),V4(-bf,0),V4(c-dU*0.085,1)); return RiderOut(bones: bones, deck: root*dk, wheels: root*wh)
}
