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
    var v: [SVtx] = [], i: [UInt32] = [], par: [Int] = [], pos: [V3] = [], hum: [String: Int] = [:], tail: [V3?] = [], mats: [V4] = [], face: [Float] = [], hair: [Bool] = [], finger: [Float] = [], kid: [Int] = [], mn: [String] = [], cells: [(String,Int,Int,Int)] = [], side = 0; let png: String, file: String
    init() { png = ""; file = "własna" }
    init(_ name: String) {
        let dir = heroFile(name) ?? "Resources"; png = "\(dir)/\(name).png"; file = name
        let d = try! Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(name).bin")), hn = Int(d.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }), h = try! JSONSerialization.jsonObject(with: d.subdata(in: 4..<4+hn)) as! [String: Any]
        func v3(_ a: Any?) -> V3? { (a as? [NSNumber]).map { V3($0[0].floatValue,$0[1].floatValue,$0[2].floatValue) } }
        for n in h["nodes"] as! [[String: Any]] { let k = par.count; par.append((n["p"] as! NSNumber).intValue); pos.append(v3(n["pos"])!); tail.append(v3(n["tail"])); let q = n["h"] as! String; if q != "" { hum[q] = k }; hair.append((n["n"] as! String).hasPrefix("HairJoint")); finger.append(["Index","Middle","Ring","Little"].contains { q.contains($0) } ? (q.hasPrefix("left") ? 1 : -1) : 0) }
        kid = par.indices.map { p in par.firstIndex(of: p) ?? -1 }
        for m in h["mats"] as! [[String: Any]] { mn.append(m["n"] as? String ?? ""); for k in ["col","sh"] { let c = m[k] as! [NSNumber]; mats.append(V4(c[0].floatValue,c[1].floatValue,c[2].floatValue,(m["cat"] as! NSNumber).floatValue)) } }
        let nv = (h["nv"] as! NSNumber).intValue, ni = (h["ni"] as! NSNumber).intValue; var o = 4+hn; v = d.subdata(in: o..<o+nv*72).withUnsafeBytes { Array($0.bindMemory(to: SVtx.self)) }; o += nv*72; i = d.subdata(in: o..<o+ni*4).withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
        // szorty dopasowane do bioder modelu (postać z własnymi spodniami ich nie dostaje)
        if h["own"] == nil {
        let hip = pos[hum["leftUpperLeg"]!], kn = pos[hum["leftLowerLeg"]!], hx = abs(hip.x), hb = Float(hum["hips"]!), lb = Float(hum["leftUpperLeg"]!), rb = Float(hum["rightUpperLeg"]!), y0 = hip.y-0.235, zc = hip.z
        let m = surfaceNets(V3(-0.24,y0-0.05,-0.2), V3(0.24,1.07,0.2), 0.0075) { q in let p = V3(abs(q.x),q.y,q.z-zc); var f = sEll(p,V3(0,0.950,0.000),V3(0.124,0.090,0.090)); f = smin(f,sCone(p,V3(hx,hip.y,0.004),V3(hx*0.98,y0,0.004),0.092,0.100),0.05); f = smin(f,sEll(p,V3(0.052,0.885,0.045),V3(0.080,0.088,0.068)),0.06); f += 0.0035*sin(p.y*52+p.x*36+sin(p.z*30)*1.4)*smooth(0.93,0.78,p.y); return max(max(f,y0-p.y),-max(sCone(p,V3(hx,hip.y-0.05,0.004),V3(hx*0.98,y0-0.05,0.004),0.082,0.092),p.y-y0-0.05)) }
        let base = UInt32(v.count), mi = Float(mats.count/2); mats += [V4(0.115,0.125,0.19,5),V4(0.06,0.065,0.13,5)]; _ = kn
        for (p,n) in zip(m.v,m.n) { let w = smooth(hip.y+0.05,hip.y-0.09,p.y), l = smooth(0.03,-0.03,p.x); v.append(SVtx(px:p.x,py:p.y,pz:p.z,nx:n.x,ny:n.y,nz:n.z,r:p.x,g:p.y,b:5,a:mi,b0:hb,b1:lb,b2:rb,b3:hb,w0:1-w,w1:w*l,w2:w*(1-l),w3:0)) }; i += m.i.map { $0+base } }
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
            let pk = V4(0.88,0.24,0.55,57), hub = V4(1,0.9,0.7,57); for s: Float in [-1,1] { func q(_ a: Float, _ b: Float, _ ra: Float, _ rb: Float, _ c: V4, _ cap: Bool = false) { m.tube(V3(s*a,0.045,z),V3(s*b,0.045,z),ra,rb,c,seg:20,cap:cap) }
                q(0.0745,0.075,0.012,0.036,pk); q(0.075,0.081,0.036,0.045,pk); q(0.081,0.119,0.045,0.045,pk); q(0.119,0.125,0.045,0.037,pk,true); q(0.1252,0.129,0.018,0.015,hub,true) } }; return (deck,m) }
}

// MARK: poza i kinematyka
// ręka opisana jak w anatomii: ab = odwiedzenie w bok, fl = zgięcie w przód (ujemne = do tyłu), el = zgięcie łokcia, ro = obrót ramienia do środka, pr = obrót przedramienia dłonią w dół
typealias Arm = SIMD8<Float>
func arm(_ ab: Float, _ fl: Float, _ el: Float, _ ro: Float, _ pr: Float) -> Arm { Arm(ab,fl,el,ro,pr,0,0,0) }
let armLo = Arm(0.14,-0.85,0.12,-0.45,-0.5,0,0,0), armHi = Arm(1.75,2.75,2.30,1.15,1.35,0,0,0)     // zakres ruchu człowieka
struct Pose { var pel, chest: V3; var l, r: Arm; var py, cy, hy, tuck: Float
    static func mix(_ a: Pose, _ b: Pose, _ t: Float) -> Pose { let q = V3(repeating: t); return Pose(pel: simd_mix(a.pel,b.pel,q), chest: simd_mix(a.chest,b.chest,q), l: a.l+(b.l-a.l)*t, r: a.r+(b.r-a.r)*t, py: mixf(a.py,b.py,t), cy: mixf(a.cy,b.cy,t), hy: mixf(a.hy,b.hy,t), tuck: mixf(a.tuck,b.tuck,t)) }
    static let cruise = Pose(pel: V3(0,0.905,0.02), chest: V3(0.01,0.42,-0.06), l: arm(0.62,0.30,0.55,0.15,0.90), r: arm(0.70,-0.10,0.50,0.10,0.90), py: 0.75, cy: 0.30, hy: 0.05, tuck: 0)
    static let tucked = Pose(pel: V3(0,0.75,0.10), chest: V3(0.02,0.31,-0.29), l: arm(0.36,0.10,0.62,0.18,0.70), r: arm(0.42,-0.22,0.55,0.12,0.70), py: 0.55, cy: 0.15, hy: 0, tuck: 1)
    static let jump = Pose(pel: V3(0,0.82,0.02), chest: V3(0,0.38,-0.13), l: arm(1.05,0.28,0.60,0.05,1.0), r: arm(1.12,0.05,0.55,0.05,1.0), py: 0.7, cy: 0.2, hy: 0, tuck: 0.3)
    static let push = Pose(pel: V3(-0.01,0.885,-0.12), chest: V3(0,0.37,-0.20), l: arm(0.24,0.05,0.72,0.20,0.35), r: arm(0.24,0.05,0.72,0.20,0.35), py: 0.15, cy: 0.03, hy: 0, tuck: 0)
    static let aero = Pose(pel: V3(0,0.75,0.13), chest: V3(0.02,0.16,-0.42), l: arm(0.18,0.03,0.16,0.12,0.30), r: arm(0.18,0.03,0.16,0.12,0.30), py: 0.42, cy: 0.05, hy: 0, tuck: 1)   // ręce wzdłuż tułowia, za siebie
    static let sprawl = Pose(pel: V3(0,0.86,0.02), chest: V3(0.02,0.42,0.03), l: arm(1.20,0.45,0.60,0,0.9), r: arm(0.75,0.60,0.70,0.10,0.9), py: 0.35, cy: 0.1, hy: 0.35, tuck: 0)
    static let cheer = Pose(pel: V3(0,0.915,0.0), chest: V3(0,0.44,0.02), l: arm(0.50,2.50,0.30,0,0.2), r: arm(0.50,2.50,0.30,0,0.2), py: 0.6, cy: 0.1, hy: 0, tuck: 0)
    static let sad = Pose(pel: V3(0,0.875,0.03), chest: V3(0,0.40,-0.15), l: arm(0.16,0.12,0.22,0.10,0.2), r: arm(0.16,0.12,0.22,0.10,0.2), py: 0.6, cy: 0.35, hy: 0.15, tuck: 0)
    static let grab = Pose(pel: V3(-0.05,0.63,0.10), chest: V3(0.25,0.03,-0.20), l: arm(1.55,-0.35,0.35,0.0,1.0), r: arm(0.10,0.28,0.10,0.0,0.6), py: 0.85, cy: 0.45, hy: 0.05, tuck: 0.6)
    static let manual = Pose(pel: V3(0,0.84,0.15), chest: V3(0,0.41,-0.01), l: arm(1.18,0.16,0.42,0.0,1.0), r: arm(1.22,-0.08,0.42,0.0,1.0), py: 0.75, cy: 0.30, hy: 0.02, tuck: 0)
    static func slide(_ s: Float) -> Pose { s > 0 ? Pose(pel: V3(0.20,0.62,0.10), chest: V3(0.27,0.27,-0.12), l: arm(1.30,0.20,0.50,0.05,1.0), r: arm(0.92,0.12,0.24,0,1.2), py: 1.2, cy: 0.75, hy: 0.15, tuck: 0.2)
        : Pose(pel: V3(-0.24,0.60,0.12), chest: V3(-0.24,0.30,-0.12), l: arm(0.92,0.15,0.24,0,1.2), r: arm(1.30,0.10,0.50,0.05,1.0), py: 0.25, cy: 0.0, hy: -0.12, tuck: 0.2) }
}
func ydir(_ a: Float) -> V3 { V3(sin(a),0,-cos(a)) }
func basis(_ y: V3, _ ref: V3) -> float3x3 { let a = norm(y), z = norm(ref-a*dot(ref,a)), x = cross(a,z); return float3x3(x,a,z) }
func ik(_ a: V3, _ t: V3, _ l1: Float, _ l2: Float, _ pole: V3) -> (V3, V3) { var d = t-a; var L = length(d); d = norm(d); L = clamp(L,0.05,(l1+l2)*0.998); let c = clamp((l1*l1+L*L-l2*l2)/(2*l1*L),-1,1), p = norm(pole-d*dot(pole,d)); return (a+d*(l1*c)+p*(l1*sqrt(max(0,1-c*c))), a+d*L) }

func rotF(_ a: V3, _ b: V3) -> float3x3 { let c = dot(a,b), v = cross(a,b); if c < -0.999 { return matrix_identity_float3x3 }; let k = 1/(1+c); return float3x3(V3(v.x*v.x*k+c,v.x*v.y*k+v.z,v.x*v.z*k-v.y),V3(v.x*v.y*k-v.z,v.y*v.y*k+c,v.y*v.z*k+v.x),V3(v.x*v.z*k+v.y,v.y*v.z*k-v.x,v.z*v.z*k+c)) }
func upF(_ up: V3, _ f: V3) -> float3x3 { let u = norm(up), b = -norm(f-u*dot(f,u)); return float3x3(cross(u,b),u,b) }      // kolumny: prawo, góra, tył
func axR(_ a: V3, _ t: Float) -> float3x3 { float3x3(simd_quatf(angle: t, axis: a)) }
// bezwładność rąk: każdy kąt stawu goni swój cel jak na sprężynie, bark najwolniej, dłoń najszybciej; nigdy poza zakres ruchu
struct ArmState { var x = Arm.zero, v = Arm.zero, ok = false; static let om = Arm(1,1,1.12,0.95,1.25,1,1,1)
    mutating func go(_ t: Arm, _ dt: Float, _ om: Float) { if !ok { x = t; ok = true }; if dt > 0 { let n = max(1,Int((dt*120).rounded(.up))), h = dt/Float(n), o = ArmState.om*om; for _ in 0..<n { v += ((t-x)*o*o-v*o*1.7)*h; x += v*h } }; x = simd_clamp(x,armLo,armHi) } }
struct BodyState { var x = [Float](), v = [Float]()
    mutating func go(_ p: Pose, _ dt: Float, _ om: Float) -> Pose { let t = [p.pel.x,p.pel.y,p.pel.z,p.chest.x,p.chest.y,p.chest.z,p.py,p.cy,p.hy,p.tuck]; if x.isEmpty { x = t; v = t.map { _ in 0 } } else if dt > 0 { let n = max(1,Int((dt*120).rounded(.up))), h = dt/Float(n); for _ in 0..<n { for i in 0..<10 { let o = i < 3 ? om*1.15 : i == 8 ? om*0.8 : om; v[i] += ((t[i]-x[i])*o*o-v[i]*2*0.95*o)*h; x[i] += v[i]*h } } }
        var q = p; q.pel = V3(x[0],x[1],x[2]); q.chest = V3(x[3],x[4],x[5]); q.py = x[6]; q.cy = x[7]; q.hy = x[8]; q.tuck = x[9]; return q } }
final class HairState { var arm = [ArmState(),ArmState()], body = BodyState(); var cur: [V3] = [], prev: [V3] = [], acc: Float = 0; var doll: Doll? }
struct RiderOut { var bones: [M4], deck: M4, wheels: M4 }
// stopa odpychająca: 0,15–0,58 cofa się po asfalcie razem z ziemią, potem unosi się z tyłu i łagodnie wraca do przodu
// ruch odpychającej nogi: pięta na ziemię przed deską, długie pchnięcie do tyłu, odbicie z palców i swobodny wymach do przodu
func stride(_ k: Float) -> (Float, Float, Float) { let a: Float = -0.40, b: Float = 0.50; if k >= 0.15 && k <= 0.58 { let u = (k-0.15)/0.43; return (mixf(a,b,u),0.012+0.07*smooth(0.62,1,u),-0.20*(1-smooth(0,0.16,u))+0.75*smooth(0.52,1,u)) }
    let u = (k > 0.58 ? k-0.58 : k+0.42)/0.57, m: Float = (b-a)/0.43*0.57*0.62, u2 = u*u, u3 = u2*u; let up = sin(pow(u,0.72) * .pi); return ((2*u3-3*u2+1)*b+(u3-2*u2+u)*m+(3*u2-2*u3)*a+(u3-u2)*m,0.012+0.07*(1-smooth(0,0.35,u))+0.20*up*up,0.75*(1-smooth(0.10,0.70,u))-0.20*smooth(0.62,1,u)) }
// ruchy dokładane już po wygładzeniu pozy, dlatego nie spóźniają się za nogami
struct Extra { var d = Pose.none, nod: Float = 0, fist: Float = 0, lift: Float = 0, yaw: Float = 0, roll: Float = 0, feet: Float = 0, man: Float = 0, tweak: Float = 0 }   // yaw/roll: obrót samej deski w triku, man/tweak: uniesiony przód razem ze stopami
extension Pose { static let none = Pose(pel: .zero, chest: .zero, l: .zero, r: .zero, py: 0, cy: 0, hy: 0, tuck: 0)
    mutating func add(_ o: Pose, _ k: Float = 1) { pel += o.pel*k; chest += o.chest*k; l += o.l*k; r += o.r*k; py += o.py*k; cy += o.cy*k; hy += o.hy*k }
    // odepchnięcie: przednie kolano ugina się, tułów idzie za nogą, biodra i barki skręcają przeciwnie, ręce na przemian z nogami
    static func stroke(_ k: Float) -> Pose { var q = Pose.none; let lb = clamp(stride(k).0/0.42,-1,1.15), dn = smooth(0.0,0.24,k)*(1-smooth(0.40,0.80,k)), fw = smooth(0.62,0.85,k)*(1-smooth(0.85,1.0,k))
        q.pel = V3(-0.025+0.035*dn,-0.095*dn+0.012*fw,-0.035*dn); q.chest = V3(0.03*lb,-0.035*dn,-0.10*dn+0.03*fw); q.py = 0.24*lb; q.cy = -0.17*lb
        q.r = arm(0.05*dn,0.60*lb,0.35*max(0,lb),0,0); q.l = arm(0.05*dn,-0.60*lb,0.35*max(0,-lb),0,0); return q }
    // radość po wygranej: podskoki z rękami w górze, wymachy pięścią, machanie do widzów – w kółko
    static func win(_ t: Float) -> Pose { let u = t.truncatingRemainder(dividingBy: 7.4); var q = Pose.cheer; if u < 2.6 { return q }; if u < 5.0 { q.r = arm(0.60,1.95,0.95,0,0.3); q.l = arm(0.42,0.10,1.45,0.50,0.5); q.chest = V3(-0.02,0.43,0.0); q.cy = 0; return q }; q.l = arm(0.42,2.40,0.42,0,0); q.r = q.l; q.cy = 0.2; return q }
    static func beat(_ t: Float) -> Extra { let u = t.truncatingRemainder(dividingBy: 7.4); var x = Extra(); let A = smooth(0.15,0.45,u)*(1-smooth(2.35,2.7,u)), B = smooth(2.6,3.0,u)*(1-smooth(4.75,5.1,u)), C = smooth(5.1,5.5,u)*(1-smooth(7.0,7.4,u))
        let h = max(0,sin((u-0.15)/0.64*2 * .pi)), cr = max(0,-sin((u-0.15)/0.64*2 * .pi)); x.lift = 0.15*h*A; x.d.pel.y = (-0.13*cr+0.02*h)*A; x.d.chest.z = -0.05*cr*A; let a = arm(0.10*h,-0.45*cr+0.08*h,0.75*cr-0.12*h,0,0)*A; x.d.l += a; x.d.r += a
        let p = 0.5-0.5*cos((u-2.6)/0.56*2 * .pi); x.d.r += arm(-0.10*p,(-0.55+1.15*p),(0.75-1.45*p),0,0)*B; x.d.l += arm(0,-0.12*p,0.10*p,0,0)*B; x.d.cy += (-0.16+0.24*p)*B; x.d.pel.y += (-0.055*(1-p))*B; x.d.chest.x += -0.03*p*B
        let w = sin((u-5.1)/1.15*2 * .pi); x.d.l += arm(0.05-0.30*w,0,0.10+0.16*w,0,0)*C; x.d.r += arm(0.05+0.30*w,0,0.10-0.16*w,0,0)*C; x.d.chest.x += 0.075*w*C; x.d.pel.x += -0.035*w*C; x.d.pel.y += -0.03*abs(w)*C; x.d.hy += 0.12*w*C
        x.nod = 0.16+0.10*A+0.06*p*B; x.fist = max(A*0.8,B); return x } }
func riderBones(_ av: Avatar, _ hs: HairState, _ dt: Float, _ ps0: Pose, boardYaw: Float, footLift: Float, roll: Float, wind: Float, sway: Float, t: Float, push: Float, kick: Float, fall: Float, root: M4, ex: Extra = Extra(), drop: Drop? = nil) -> RiderOut {
    var ps = hs.body.go(ps0,dt,10); ps.add(ex.d); let N = av.pos.count; var R = [float3x3](repeating: matrix_identity_float3x3, count: N), P = av.pos, set = [Bool](repeating: false, count: N); func h(_ s: String) -> Int { av.hum[s]! }
    let cR = cos(roll), sR = sin(roll), piv = V3(0,0.13,0); func L(_ p: V3) -> V3 { let q = p-piv; return V3(q.x*cR-q.y*sR,q.x*sR+q.y*cR,q.z)+piv }     // ciało pochyla się nad deską, koła zostają płasko
    let wob = fall*sin(t*17)*0.14, bob = sin(t*8.3)*0.005*min(wind,1)+sin(t*2.1)*0.006
    let pel = L(ps.pel+V3(wob,bob+footLift*0.7+ex.lift-fall*0.10,0)), off = norm(ps.chest+V3(-wob*1.5,0,-fall*0.18)), up = norm(L(ps.pel+off)-L(ps.pel)), Y = V3(0,1,0), pf = ydir(ps.py), cf = ydir(ps.cy)
    let mid = norm(pf+cf); func S(_ k: String, _ m: float3x3) { if let q = av.hum[k] { R[q] = m; set[q] = true } }
    S("hips",upF(simd_mix(Y,up,V3(repeating:0.55)),pf)); S("spine",upF(simd_mix(Y,up,V3(repeating:0.95)),norm(pf*0.6+mid*0.4))); S("chest",upF(up,mid)); S("upperChest",upF(norm(up+ydir(ps.cy)*0.10*ps.tuck),cf)); S("neck",upF(norm(up*0.55+Y*0.6),norm(cf+ydir(ps.hy)))); let hf = norm(ydir(ps.hy)+Y*ex.nod); S("head",upF(norm(Y+up*0.16-ydir(ps.hy)*(0.05+ex.nod)),hf))
    let hipI = h("hips"); func fk(_ k: Int) { let p = av.par[k]; if k == hipI { P[k] = pel } else if p >= 0 { P[k] = P[p]+R[p]*(av.pos[k]-av.pos[p]); if !set[k] { R[k] = R[p] } } }
    // układ barków: ręce liczone kątami względem klatki piersiowej
    let tu = norm(up+cf*(0.10*ps.tuck)), tf = norm(cf-tu*dot(cf,tu)), to = cross(tf,tu); var AD = [V3.zero,.zero], AF = AD, AB = AD, AX = [Arm.zero,.zero]
    for i in 0..<2 { let sd: Float = i == 0 ? -1 : 1, base = i == 0 ? ps0.l : ps0.r, q = Float(i)*2.1; let idle = arm(0.030*sin(t*1.7+q)+0.018*sin(t*3.9+q)*min(wind,1.3),0.034*sin(t*1.13+q*1.7),0.040*sin(t*1.41+q),0.03*sin(t*0.9+q),0), flail = arm(0.42+0.22*sin(t*15+q),0.35*sin(t*13+q*1.6),0.25,0,0)*fall
        hs.arm[i].go(simd_clamp(base+idle+flail,armLo,armHi),dt,i == 0 ? 8.2 : 7.4); let a = simd_clamp(hs.arm[i].x+(i == 0 ? ex.d.l : ex.d.r),armLo,armHi), sag = tf*sin(a[1])-tu*cos(a[1]), d = sag*cos(a[0])+to*(sd*sin(a[0])), f0 = tu*sin(a[1])+tf*cos(a[1]), inn = sag*sin(a[0])-to*(sd*cos(a[0])), f = norm(f0*cos(a[3])+inn*sin(a[3])); AX[i] = a; AD[i] = d; AB[i] = f; AF[i] = norm(d*cos(a[2])+f*sin(a[2])) }
    let cr = V3(cos(ps.cy),0,sin(ps.cy)), bf = ydir(boardYaw), br = V3(cos(boardYaw),0,sin(boardYaw)); let tilt = clamp(roll*0.38,-0.17,0.17), dU = norm(Y-br*tilt), dR = norm(cross(bf,dU))
    // przód deski w górę: w manualu wokół tylnej osi, w grabie wokół środka; stopy idą razem z deską
    let mR = axR(br,ex.man), mP = bf*(-0.29)+V3(0,0.045+footLift,0), tR = axR(br,ex.tweak), tP = V3(0,0.10+footLift,0); func nose(_ p: V3) -> V3 { mR*(tR*(p-tP)+tP-mP)+mP }
    // kolejność: węzły są posortowane od korzenia, kończyny liczone w chwili dojścia do barku/biodra
    for k in 0..<N { if av.hair[k] { continue }; fk(k)
        for (sd,nm) in [(Float(-1),"left"),(1,"right")] { let ai = sd < 0 ? 0 : 1
            if k == av.hum[nm+"Shoulder"] { let c = cross(norm(to*(sd*0.9)-tu*0.6),AD[ai]), l = length(c); if l > 0.01 { R[k] = axR(c/l,min(0.30,l*0.22))*R[k]; set[k] = true } }     // obojczyk idzie za ręką
            if k == av.hum[nm+"UpperArm"] { let e = h(nm+"LowerArm"), w = h(nm+"Hand"), bz = V3(0,0,1), A = hs.arm[ai], ax = AX[ai], pr = -sd*ax[4]     // łokieć zawsze po stronie przeciwnej do zgięcia, obrót dłoni rozłożony na całe przedramię
                S(nm+"UpperArm",basis(AD[ai],-AB[ai])*basis(av.pos[e]-av.pos[k],bz).transpose); let fk = norm(AB[ai]*cos(ax[2])-AD[ai]*sin(ax[2])); let fo = basis(AF[ai],-fk)*basis(av.pos[w]-av.pos[e],bz).transpose; S(nm+"LowerArm",axR(AF[ai],pr*0.45)*fo)
                let lag = clamp(-A.v[0]*0.05,-0.25,0.25); R[w] = axR(AF[ai],pr)*fo*axR(V3(0,0,1),(-0.10+lag)*sd)*axR(V3(0,1,0),-0.06*sd); set[w] = true }
            if k == av.hum[nm+"UpperLeg"] { let kn = h(nm+"LowerLeg"), an = h(nm+"Foot"), l1 = distance(av.pos[k],av.pos[kn]), l2 = distance(av.pos[kn],av.pos[an]); let front = sd < 0, z: Float = front ? 0.225 : -0.215, fy: Float = front ? 0.72-0.52*push : 1.22
                var fd = norm(ydir(boardYaw+fy)-dU*dot(ydir(boardYaw+fy),dU)), sole = V3(0,footLift+ex.lift+0.127,0)+bf*z-br*0.035-V3(0,0.0,0)+dU*0, fu = dU; sole.y += dot(sole,br)*(-tilt)*1.0
                if !front && push > 0 { let (fz,fy1,tip) = stride(kick); sole = simd_mix(sole,V3(0.20,fy1,fz),V3(repeating:push)); sole.y += push*(1-push)*0.34; fd = norm(simd_mix(fd,V3(0,-tip,-1),V3(repeating:push))); fu = norm(Y-fd*dot(Y,fd)) }
                if ex.man != 0 || ex.tweak != 0 { sole = nose(sole); fu = mR*tR*fu; fd = mR*tR*fd }; sole.y += ex.feet*(front ? 1 : 0.88)
                let ank = sole+fu*av.pos[an].y-fd*0.03; let pole = norm(fd*0.9+pf*0.35+V3(0,0.12,0)); let (kp,ap) = ik(P[k],ank,l1,l2,pole); var pv = kp-(P[k]+ap)/2; if length(pv) < 0.02 { pv = pole }; let bz = V3(0,0,-1)
                S(nm+"UpperLeg",basis(kp-P[k],pv)*basis(av.pos[kn]-av.pos[k],bz).transpose); S(nm+"LowerLeg",basis(ap-kp,pv)*basis(av.pos[an]-av.pos[kn],bz).transpose); R[an] = upF(fu,fd); set[an] = true } }
        if av.finger[k] != 0 { R[k] = R[av.par[k]]*axR(V3(0,0,av.finger[k]),0.24+0.10*wind+0.35*ex.fist) } }
    drop?.run(av,&P,&R)      // bezwładne ciało po zderzeniu
    // włosy: łańcuchy sprężyste z pędem powietrza i kolizją z głową oraz plecami
    let hd = h("head"), ucI = av.hum["upperChest"] ?? h("chest"), hc = P[hd]+R[hd]*V3(0,0.085,0.0), c0 = P[ucI]+R[ucI]*V3(0,0.10,0.0), c1 = P[h("spine")]; let fresh = hs.cur.count != N; if fresh { hs.cur = [V3](repeating: .zero, count: N); hs.prev = hs.cur }
    hs.acc = min(hs.acc+dt,0.05); let steps = fresh ? 1 : Int(hs.acc*60); hs.acc -= Float(steps)/60; let back = V3(0,0,1)
    for st in 0...max(steps,0) { let live = st < steps || fresh
        for k in 0..<N where av.hair[k] { let p = av.par[k]; P[k] = P[p]+R[p]*(av.pos[k]-av.pos[p]); let tb = av.tail[k] ?? (av.pos[k]+norm(av.pos[k]-av.pos[p])*0.05), o = tb-av.pos[k], len = max(length(o),0.008), rd = norm(R[p]*(o/len)); if fresh { hs.cur[k] = P[k]+rd*len; hs.prev[k] = hs.cur[k] }
            if live { let gust = 0.75+0.35*sin(t*7.3+P[k].x*22)+0.25*sin(t*12.1+Float(k)*0.7); let ext = V3(sway*1.1+sin(t*5.1+Float(k)*0.9)*0.28*min(wind,1),-0.95-1.3*footLift*8*0+sin(t*9+Float(k))*0.35*min(wind,1),0)+back*(wind*2.5*gust); var n = hs.cur[k]+(hs.cur[k]-hs.prev[k])*0.62+(rd*1.15+ext)*(len*0.16)
                n = P[k]+norm(n-P[k])*len; let q = n-hc; if length(q) < 0.112 { n = hc+norm(q)*0.112 }; let ab = c1-c0, u = clamp(dot(n-c0,ab)/dot(ab,ab),0,1), cp = c0+ab*u, w = n-cp; if length(w) < 0.128 { n = cp+norm(w)*0.128 }; n = P[k]+norm(n-P[k])*len; hs.prev[k] = hs.cur[k]; hs.cur[k] = n }
            R[k] = rotF(rd,norm(hs.cur[k]-P[k]))*R[p] } }
    let bones = (0..<N).map { k -> M4 in let r = R[k], o = P[k]-r*av.pos[k]; return root*M4(V4(r.columns.0,0),V4(r.columns.1,0),V4(r.columns.2,0),V4(o,1)) }
    let wh = M4(V4(br,0),V4(0,1,0,0),V4(-bf,0),V4(0,footLift,0,1)), c = V3(0,0.085+footLift,0), dk = M4(V4(dR,0),V4(dU,0),V4(-bf,0),V4(c-dU*0.085,1)); if ex.man == 0 && ex.tweak == 0 && ex.yaw == 0 && ex.roll == 0 { return RiderOut(bones: bones, deck: root*dk, wheels: root*wh) }
    let sR3 = axR(Y,ex.yaw)*axR(bf,ex.roll), A = mR*tR*sR3, o = nose(tP)-A*tP, T = root*M4(V4(A.columns.0,0),V4(A.columns.1,0),V4(A.columns.2,0),V4(o,1)); return RiderOut(bones: bones, deck: T*dk, wheels: T*wh)
}
