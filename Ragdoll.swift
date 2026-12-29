import simd
import Foundation

// MARK: bezwładne ciało po zderzeniu – punkty połączone więzami, z zakresem ruchu stawów, tarciem o asfalt i karoserią aut
// układ odniesienia: miejsce upadku na drodze (x w prawo, y w górę, z do tyłu); punkty 0–16 to ciało, deska liczona osobno
struct Hull { var x, z, hw, hl, v, front, low, top: Float }      // auto: środek, połowa szerokości i długości, prędkość w osi z, zwrot przodu, wysokość maski i dachu
final class Doll {
    enum J { static let hl = 0, hr = 1, wa = 2, nk = 3, hd = 4, sl = 5, sr = 6, el = 7, er = 8, wl = 9, wr = 10, kl = 11, kr = 12, al = 13, ar = 14, tl = 15, tr = 16 }
    struct Link { var a, b: Int, lo, hi, k: Float }
    let s0, d0: Float; var x: [V3] = [], o: [V3] = [], b: [V3] = [], bo: [V3] = [], links: [Link] = [], bl: [Link] = [], rest: [V3] = [], t: Float = 0, acc: Float = 0, last: Float = 0, fresh = true, slam: Float = 0, still = false
    static let rad: [Float] = [0.10,0.10,0.10,0.08,0.10,0.07,0.07,0.045,0.045,0.04,0.04,0.06,0.06,0.05,0.05,0.03,0.03], heavy: [Float] = [0.6,0.6,0.5,0.7,1,0.8,0.8,1.3,1.3,1.6,1.6,1,1,1.3,1.3,1.8,1.8], h: Float = 1/240
    static let box: [V3] = [V3(-0.10,0.01,-0.29),V3(0.10,0.01,-0.29),V3(-0.10,0.01,0.29),V3(0.10,0.01,0.29),V3(-0.10,0.12,-0.42),V3(0.10,0.12,-0.42),V3(-0.10,0.12,0.42),V3(0.10,0.12,0.42)]
    init(_ s: Float, _ d: Float) { s0 = s; d0 = d }
    static func points(_ av: Avatar, _ P: [V3], _ R: [float3x3]) -> [V3] { func i(_ s: String) -> Int { av.hum[s]! }; let mh = (av.pos[i("leftUpperLeg")]+av.pos[i("rightUpperLeg")])/2, nr = av.hum["neck"].map { av.pos[$0] } ?? (av.pos[i("leftUpperArm")]+av.pos[i("rightUpperArm")])/2+V3(0,0.05,0), hp = i("hips"), ch = av.hum["upperChest"] ?? i("chest"), wr = mh+(nr-mh)*0.42
        func at(_ k: Int, _ p: V3) -> V3 { P[k]+R[k]*(p-av.pos[k]) }; func toe(_ s: String) -> V3 { let a = av.pos[i(s+"Foot")], q = av.hum[s+"Toes"].map { av.pos[$0] } ?? V3(a.x,0.02,a.z-0.13); return at(i(s+"Foot"),q) }
        return [P[i("leftUpperLeg")],P[i("rightUpperLeg")],at(hp,wr),at(ch,nr),at(i("head"),av.pos[i("head")]+V3(0,0.10,0)),P[i("leftUpperArm")],P[i("rightUpperArm")],P[i("leftLowerArm")],P[i("rightLowerArm")],P[i("leftHand")],P[i("rightHand")],P[i("leftLowerLeg")],P[i("rightLowerLeg")],P[i("leftFoot")],P[i("rightFoot")],toe("left"),toe("right")] }
    static func frame(_ x: V3, _ y: V3) -> float3x3 { let a = norm(x), c = norm(y-a*dot(y,a)); return float3x3(a,c,cross(a,c)) }
    var pelvis: float3x3 { Doll.frame(x[1]-x[0],x[2]-(x[0]+x[1])/2) }; var chest: float3x3 { Doll.frame(x[6]-x[5],x[3]-x[2]) }

    // początek: pozycja z jazdy, prędkość po uderzeniu – nogi zostają na zderzaku, tułów leci dalej przez maskę
    func start(_ av: Avatar, _ P: [V3], _ R: [float3x3], _ rel: M4, _ k: Skater) { let id = [float3x3](repeating: matrix_identity_float3x3, count: av.pos.count); rest = Doll.points(av,av.pos,id); func M(_ p: V3) -> V3 { let q = rel*V4(p,1); return V3(q.x,q.y,q.z) }; x = Doll.points(av,P,R).map(M); b = Doll.box.map(M)
        func L(_ a: Int, _ c: Int, _ lo: Float = 1, _ hi: Float = 1, _ s: Float = 1) { let d = distance(rest[a],rest[c]); links.append(Link(a: a,b: c,lo: d*lo,hi: d*hi,k: s)) }
        for (a,c) in [(0,1),(0,2),(1,2),(5,6),(5,3),(6,3),(5,2),(6,2),(2,3),(3,4),(5,7),(6,8),(7,9),(8,10),(0,11),(1,12),(11,13),(12,14),(13,15),(14,16)] { L(a,c) }
        L(0,5,0.80,1.06,0.6); L(1,6,0.80,1.06,0.6); L(0,6,0.80,1.07,0.6); L(1,5,0.80,1.07,0.6); L(4,5,0.80,1.25,0.6); L(4,6,0.80,1.25,0.6); L(4,2,0.88,1.01,0.6); L(11,15,0.88,1.04,0.7); L(12,16,0.88,1.04,0.7)
        for (a,c,e) in [(5,7,9),(6,8,10),(0,11,13),(1,12,14)] { let l = distance(rest[a],rest[c])+distance(rest[c],rest[e]); links.append(Link(a: a,b: e,lo: l*0.40,hi: l*0.985,k: 0.8)) }      // łokieć i kolano: ani na wylot, ani do zera
        for i in 0..<8 { for j in 0..<i { let d = distance(Doll.box[i],Doll.box[j]); bl.append(Link(a: i,b: j,lo: d,hi: d,k: 1)) } }
        var g = RNG(UInt64(abs(k.s)*37)+3); let F = abs(k.fv), V = V3(k.fd*1.15,1.5+0.26*F,-k.fv), w = V3(-(3.6+0.42*F)*g.r(0.8,1.25),k.fd*g.r(0.4,1.4),-k.fd*g.r(0.5,1.3)), c = (x[0]+x[1])/2-V3(0,0.30,0)
        o = x.enumerated().map { i,p in p-(V+cross(w,p-c)+V3(g.r(-1,1),g.r(-0.6,0.8),g.r(-1,1))*(i > 6 ? 1.1 : 0.15))*Doll.h }
        let bc = b.reduce(V3.zero,+)/8, bv = V3(-k.fd*g.r(0.5,1.1),1.6+0.12*F,-k.fv*g.r(0.9,1.4)), bw = V3(g.r(-7,7),g.r(3,8)*(k.fd > 0 ? -1 : 1),g.r(-7,7)); bo = b.map { $0-(bv+cross(bw,$0-bc))*Doll.h } }

    private static func solve(_ x: inout [V3], _ l: [Link], _ w: [Float]?) { for c in l { let d = x[c.b]-x[c.a], n = max(length(d),1e-5), q = n < c.lo ? c.lo : n > c.hi ? c.hi : n; if q == n { continue }; let wa = w?[c.a] ?? 1, wb = w?[c.b] ?? 1, m = d*((n-q)/n*c.k/(wa+wb)); x[c.a] += m*wa; x[c.b] -= m*wb } }
    // wypchnięcie z karoserii: maska niżej, kabina wyżej; blacha trochę niesie ze sobą
    private static func out(_ p: inout V3, _ o: inout V3, _ r: Float, _ cs: [Hull]) { for c in cs { let u = p.x-c.x, z = (p.z-c.z)*c.front, tp = (z > c.hl*0.42 || z < -c.hl*0.82 ? c.low : c.top)+r, X = c.hw+r-abs(u), Z = c.hl+r-abs(z), Y = tp-p.y; if X <= 0 || Z <= 0 || Y <= 0 { continue }
            let q = min(0.03,min(X,min(Y,Z))), was = p-o; if Y <= X && Y <= Z { p.y += q } else if X < Z { p.x += u > 0 ? q : -q } else { p.z += (z > 0 ? q : -q)*c.front }; let cv = V3(0,0,c.v*h), rv = was-cv; o = p-(cv+rv*0.86+(p-(o+was))*0.25) } }
    // ziemia z tarciem
    private static func land(_ p: inout V3, _ o: inout V3, _ r: Float, _ g: Float, _ mu: Float, _ e: Float) -> Float { let pen = g+r-p.y; if pen <= 0 { return 0 }; let vy = p.y-o.y; p.y += pen; var v = V3(p.x-o.x,0,p.z-o.z); let l = length(v); if l > 1e-7 { v *= max(0,1-mu*(max(0,-vy)+9.8*h*h)/l) }; o = V3(p.x-v.x,p.y+min(0,vy)*e,p.z-v.z); return max(0,-vy/h) }

    func step(_ dt: Float, _ k: Skater, _ av: Avatar, _ goal: [V3], _ mid: V3, _ ground: (V3) -> Float, _ cars: [Hull], ahead: Float = 0) {
        acc += dt; var n = 0; let gb = x.map(ground), gd = b.map(ground), up = still ? 0 : smooth(1.65,2.95,k.fall), W = Doll.heavy
        while acc >= Doll.h && n < 700 { acc -= Doll.h; n += 1; t += Doll.h; let h = Doll.h, tone: Float = t < 0.45 ? 1 : max(0,1-(t-0.45)*0.9), calm: Float = t > 1.1 ? 0.988 : 0.9994
            let cm = (x[0]+x[1]+x[2]+x[3])/4; var e = V3(mid.x-cm.x,0,mid.z-cm.z); let l = length(e); let vm = (x[0]+x[1]+x[2]+x[3]-o[0]-o[1]-o[2]-o[3])/(4*h); e = l > 0.35 ? e*(min(26,30*(l-0.35))/l)-V3(vm.x,0,vm.z)*min(3,5*(l-0.35)) : .zero
            for i in x.indices { let v = (x[i]-o[i])*calm; o[i] = x[i]; x[i] += v+(V3(0,-9.8,0)+e)*(h*h) }; for i in b.indices { let v = (b[i]-bo[i])*0.9993; bo[i] = b[i]; b[i] += v+V3(0,-9.8*h*h,0) }
            if l > 1.5 { let q = V3(mid.x-cm.x,0,mid.z-cm.z)*((l-1.5)/l*0.05); for i in x.indices { x[i] += q; o[i] += q } }
            // napięcie mięśni: człowiek się broni, a potem wiotczeje
            let A = pelvis, C = chest, m = 0.010*tone; var c0 = middle()
            for q in 0..<2 { let sd: Float = q == 0 ? -1 : 1, l1 = distance(rest[q],rest[11+q]), l2 = distance(rest[11+q],rest[13+q]), a1 = distance(rest[5+q],rest[7+q]), a2 = distance(rest[7+q],rest[9+q]), wv = 0.25*sin(t*9+Float(q)*2.3)
                x[11+q] += (x[q]+A*(norm(V3(sd*0.30,-0.75+wv,-0.62))*l1)-x[11+q])*m; x[13+q] += (x[11+q]+A*(norm(V3(sd*0.05,-0.80,0.45-wv))*l2)-x[13+q])*m; x[7+q] += (x[5+q]+C*(norm(V3(sd*0.62,-0.45+wv,-0.50))*a1)-x[7+q])*m*1.3; x[9+q] += (x[7+q]+C*(norm(V3(sd*0.10,0.10,-0.95))*a2)-x[9+q])*m*1.3 }
            settle(c0); if up > 0 { let c = 0.045*up*up*up+0.12*pow(up,8)+0.0035*min(1,up*8); for i in x.indices { let q = (goal[i]-x[i])*c; x[i] += q; o[i] += q*0.93; o[i] += (x[i]-o[i])*(0.06*up) } }
            for _ in 0..<7 { c0 = middle(); Doll.solve(&x,links,W); limits(); settle(c0) }
            let hard = up > 0.02 || l > 1.4 ? [] : cars      // wstając albo daleko od toru jazdy nie zaczepia już o auto
            for i in x.indices { Doll.out(&x[i],&o[i],Doll.rad[i],hard); let s = Doll.land(&x[i],&o[i],Doll.rad[i]*(1-0.55*up),gb[i],up > 0.5 ? 0.1 : 0.52,i < 5 ? 0.22 : 0.12); if i < 7 { slam = max(slam,s) } }
            for _ in 0..<3 { Doll.solve(&x,links,W) }; for i in x.indices { let v = x[i]-o[i], n = length(v)/h; if n > 13 { o[i] = x[i]-v*(13/n) } }
            for _ in 0..<4 { Doll.solve(&b,bl,nil) }; for i in b.indices { Doll.out(&b[i],&bo[i],0.01,cars); _ = Doll.land(&b[i],&bo[i],0,gd[i],i < 4 ? 0.10 : 0.45,0.35) } }
        if acc > Doll.h { acc = 0 } }

    // siły wewnętrzne nie przesuwają środka ciężkości (bez tego ciało samo by podskakiwało)
    static let mass: [Float] = heavy.map { 1/$0 }, sum = mass.reduce(0,+)
    private func middle() -> V3 { var c = V3.zero; for i in x.indices { c += x[i]*Doll.mass[i] }; return c/Doll.sum }
    private func settle(_ c: V3) { let d = c-middle(); for i in x.indices { x[i] += d } }
    // zakres ruchu stawów: kolana zginają się do tyłu, łokcie do przodu, kręgosłup nie łamie się wstecz, ręce i nogi nie wchodzą w tułów
    private func limits() { let A = pelvis, C = chest, mh = (x[0]+x[1])/2; func push(_ i: Int, _ d: V3, _ j: Int, _ k: Float = 0.5) { x[i] += d*k; x[j] -= d*(k*0.5) }
        let bz = dot(x[3]-x[2],A.columns.2), sl = distance(rest[2],rest[3]); if bz > 0.28*sl { push(3,A.columns.2*(0.28*sl-bz),2) } else if bz < -0.85*sl { push(3,A.columns.2*(-0.85*sl-bz),2) }
        let hd = x[4]-x[3], hl = length(hd), hu = dot(hd,C.columns.1); if hu < 0.60*hl { push(4,C.columns.1*(0.60*hl-hu),3) }; let hb = dot(hd,C.columns.2); if hb > 0.45*hl { push(4,C.columns.2*(0.45*hl-hb),3) }
        for q in 0..<2 { let sd: Float = q == 0 ? -1 : 1, H = x[q], K = x[11+q], N = x[13+q], S = x[5+q], E = x[7+q], Q = x[9+q], l1 = distance(rest[q],rest[11+q]), a1 = distance(rest[5+q],rest[7+q])
            let kb = dot(K-H,A.columns.2); if kb > 0.30*l1 { push(11+q,A.columns.2*(0.30*l1-kb),q) }; let kx = dot(K-H,A.columns.0)*sd; if kx > 0.72*l1 { push(11+q,A.columns.0*(sd*(0.72*l1-kx)),q) } else if kx < -0.25*l1 { push(11+q,A.columns.0*(sd*(-0.25*l1-kx)),q) }
            // kolano: przód uda wyznacza miednica; staw wychylony w złą stronę wraca
            let ax = N-H, al = max(length(ax),1e-4), off = K-(H+ax*(dot(K-H,ax)/(al*al))), th = norm(K-H), fr = norm(-A.columns.2-th*dot(-A.columns.2,th)+A.columns.1*0.35), kf = dot(off,fr); if kf < 0.012 { let d = fr*(0.012-kf); x[11+q] += d*0.5; x[q] -= d*0.12; x[13+q] -= d*0.5 }
            let eb = dot(E-S,C.columns.2); if eb > 0.55*a1 { push(7+q,C.columns.2*(0.55*a1-eb),5+q) }; let ex = dot(E-S,C.columns.0)*sd; if ex < -0.30*a1 { push(7+q,C.columns.0*(sd*(-0.30*a1-ex)),5+q) }
            let aw = Q-S, wl = max(length(aw),1e-4), eo = E-(S+aw*(dot(E-S,aw)/(wl*wl))), bk = norm(C.columns.2-C.columns.1*0.55+C.columns.0*(sd*0.45)), ef = dot(eo,bk); if ef < 0.010 { let d = bk*(0.010-ef); x[7+q] += d*0.5; x[9+q] -= d*0.45 }
            for (i,r) in [(7+q,Float(0.15)),(9+q,0.17),(11+q,0.17)] { let ab = x[3]-mh, u = clamp(dot(x[i]-mh,ab)/dot(ab,ab),i > 10 ? 0.35 : 0,1), v = x[i]-(mh+ab*u), n = length(v); if n < r && n > 1e-4 { x[i] += v*((r-n)/n*0.6) } } }
        for (i,j,r) in [(11,12,Float(0.13)),(13,14,0.11),(9,10,0.08)] { let v = x[j]-x[i], n = length(v); if n < r && n > 1e-4 { let d = v*((r-n)/n*0.5); x[i] -= d; x[j] += d } } }

    // z punktów na kości; w końcówce wstawania płynnie przechodzi w zwykłą animację
    func dress(_ av: Avatar, _ P: inout [V3], _ R: inout [float3x3], _ inv: M4, _ rel: M4, _ w: Float, _ ground: (V3) -> Float) { let y = x.map { p -> V3 in let q = inv*V4(p,1); return V3(q.x,q.y,q.z) }, R0 = R, P0 = P; func i(_ s: String) -> Int { av.hum[s]! }; let mh = (y[0]+y[1])/2, m0 = (rest[0]+rest[1])/2
        let A = Doll.frame(y[1]-y[0],y[2]-mh)*Doll.frame(rest[1]-rest[0],rest[2]-m0).transpose, C = Doll.frame(y[6]-y[5],y[3]-y[2])*Doll.frame(rest[6]-rest[5],rest[3]-rest[2]).transpose, H = Doll.frame(y[6]-y[5],y[4]-y[3])*Doll.frame(rest[6]-rest[5],rest[4]-rest[3]).transpose
        func mixR(_ a: float3x3, _ b: float3x3, _ u: Float) -> float3x3 { float3x3(simd_slerp(simd_quatf(a),simd_quatf(b),u)) }; let hipI = i("hips"); var D: [Int: float3x3] = [hipI: A,i("spine"): mixR(A,C,0.45),i("chest"): mixR(A,C,0.9),i("head"): H]; if let u = av.hum["upperChest"] { D[u] = C }; if let u = av.hum["neck"] { D[u] = mixR(C,H,0.5) }
        let bz = V3(0,0,1)
        for q in 0..<2 { let n = q == 0 ? "left" : "right", ua = i(n+"UpperArm"), la = i(n+"LowerArm"), ha = i(n+"Hand"), ul = i(n+"UpperLeg"), ll = i(n+"LowerLeg"), fo = i(n+"Foot")
            let d = norm(y[7+q]-y[5+q]), e = norm(y[9+q]-y[7+q]); var f = e-d*dot(e,d); let fb = -C.columns.2+C.columns.1*0.4, g = norm(fb-d*dot(fb,d)); let s = length(f), u = smooth(0.05,0.25,s); f = norm(f*u/max(s,1e-4)+g*(1-u)); let ang = atan2(dot(e,f),dot(e,d)); let fk = norm(f*cos(ang)-d*sin(ang))
            D[ua] = basis(d,-f)*basis(av.pos[la]-av.pos[ua],bz).transpose; let L = basis(e,-fk)*basis(av.pos[ha]-av.pos[la],bz).transpose; D[la] = L; var hr = L*axR(V3(0,0,1),q == 0 ? 0.18 : -0.18)
            let hdv = hr*norm(av.pos[ha]-av.pos[la]), tip = y[9+q]+hdv*0.15, tw = rel*V4(tip,1), tq = V3(tw.x,tw.y,tw.z), low = ground(tq)+0.02-tq.y; if low > 0 { hr = rotF(hdv,norm(hdv*0.15+V3(0,min(low,0.2),0)))*hr }; D[ha] = hr
            let kp = y[11+q]-y[q], ap = y[13+q]-y[q]; var pv = kp-ap*(dot(kp,ap)/max(dot(ap,ap),1e-5)); let pf = -A.columns.2, v = smooth(0.01,0.05,length(pv)); pv = norm(norm(pv)*v+pf*(1-v)); let fz = V3(0,0,-1)
            D[ul] = basis(kp,pv)*basis(av.pos[ll]-av.pos[ul],fz).transpose; let sh = basis(y[13+q]-y[11+q],pv)*basis(av.pos[fo]-av.pos[ll],fz).transpose; D[ll] = sh; let X = sh.columns.0; D[fo] = Doll.frame(X,y[15+q]-y[13+q])*Doll.frame(V3(1,0,0),rest[15+q]-rest[13+q]).transpose }
        for k in 0..<av.pos.count where !av.hair[k] { let p = av.par[k]; if let q = D[k] { R[k] = w > 0 ? mixR(q,R0[k],w) : q } else if p >= 0 { R[k] = R[p]*(R0[p].transpose*R0[k]) }
            if k == hipI { let q = mh+A*(av.pos[k]-m0); P[k] = simd_mix(q,P0[k],V3(repeating: w)) } else if p >= 0 { P[k] = P[p]+R[p]*(av.pos[k]-av.pos[p]) } } }
    // deska: osobna bryła, po upadku wraca pod nogi
    func board(_ rel: M4, _ u: Float) -> M4 { let c = b.reduce(V3.zero,+)/8, m = Doll.box.reduce(V3.zero,+)/8, X = b[1]+b[3]+b[5]+b[7]-b[0]-b[2]-b[4]-b[6], F = b[2]+b[3]+b[6]+b[7]-b[0]-b[1]-b[4]-b[5], z = norm(F), a = norm(X-z*dot(X,z)); let q = simd_slerp(simd_quatf(float3x3(a,cross(z,a),z)),simd_quatf(float3x3(V3(rel.columns.0.x,rel.columns.0.y,rel.columns.0.z),V3(rel.columns.1.x,rel.columns.1.y,rel.columns.1.z),V3(rel.columns.2.x,rel.columns.2.y,rel.columns.2.z))),u), R = float3x3(q)
        let p = simd_mix(c-R*m,V3(rel.columns.3.x,rel.columns.3.y,rel.columns.3.z),V3(repeating: u)); return M4(V4(R.columns.0,0),V4(R.columns.1,0),V4(R.columns.2,0),V4(p,1)) }
}

// połączenie z grą: jeden obiekt na bohatera, liczony tylko dla obrazu – przebieg wyścigu zostaje taki sam
struct Drop { var doll: Doll, rel: M4, inv: M4, ground: (V3) -> Float, cars: [Hull], k: Skater, dt: Float
    func run(_ av: Avatar, _ P: inout [V3], _ R: inout [float3x3]) { func M(_ p: V3) -> V3 { let q = rel*V4(p,1); return V3(q.x,q.y,q.z) }
        if doll.fresh { doll.fresh = false; doll.start(av,P,R,rel,k); if k.fall > 0.03 { var q = 0; while Float(q)/60 < min(k.fall,1.9) { doll.step(1/60,k,av,doll.x,V3(rel.columns.3.x,0,rel.columns.3.z)*min(1,k.fall),ground,cars); q += 1 } } }
        else { doll.step(dt,k,av,Doll.points(av,P,R).map(M),V3(rel.columns.3.x,0,rel.columns.3.z),ground,cars) }
        doll.dress(av,&P,&R,inv,rel,smooth(2.7,3.06,k.fall),ground) } }
extension Game {
    func drop(_ k: Skater, _ who: Int, _ root: M4, _ dt: Float) -> Drop? { let hs = hairs[who]; guard k.fall > 0 else { hs.doll = nil; return nil }; if let d = hs.doll, k.fall < d.last-0.05 || abs(d.s0-k.s) > 30 { hs.doll = nil }; let d = hs.doll ?? Doll(k.s,k.d); hs.doll = d; d.still = who == 0 && out; let dt = k.fall > d.last ? min(k.fall-d.last,0.1) : d.still ? dt : 0; d.last = k.fall      // czas upadku płynie razem z grą, także w zwolnieniu
        let r = road.at(d.s0), A = M4(V4(r.r,0),V4(r.u,0),V4(-r.f,0),V4(r.p+r.r*d.d0,1)), inv = A.inverse, road = self.road, s0 = d.s0, d0 = d.d0
        let ground: (V3) -> Float = { p in let q = road.at(s0-p.z), e = d0+p.x, w = q.p+q.r*e; return dot(w-r.p-r.r*d0,r.u)+Game.crown(clamp(e,-7,7)) }
        let cs = traffic.cars.filter { abs($0.s-k.s) < 14 }.map { c -> Hull in let f: Float = c.v < 0 ? 1 : -1, tall: (Float,Float) = c.kind == 3 ? (2.9,2.9) : c.kind == 4 ? (1.75,1.75) : c.kind == 5 ? (0.85,1.25) : c.kind == 2 ? (0.86,1.45) : (0.80,1.38); return Hull(x: c.d-d0,z: -(c.s-s0),hw: c.hw,hl: c.len/2,v: -c.v*c.mul,front: f,low: tall.0,top: tall.1) }
        return Drop(doll: d,rel: inv*root,inv: root.inverse*A,ground: ground,cars: cs,k: k,dt: dt) }
}
