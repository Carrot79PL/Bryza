import Foundation
import simd

// MARK: własna postać – twarz, fryzura, góra, dół i buty z różnych modeli na jednym szkielecie
struct Look: Codable, Equatable { var name = "", face = "girl", hair = "girl", hairC = -1, eyeC = -1, skin = 0, top = "girl", topC = -1, bottom = "girl", botC = -1, shoes = "girl", shoeC = -1
    static let start = Look(top: "tank")     // nowa postać: podkoszulek, szorty i trampki
    static let max = 6
    nonisolated(unsafe) static var all: [Look] = { let q = ProcessInfo.processInfo.environment["BRYZA_LOOKS"]?.data(using: .utf8) ?? UserDefaults.standard.data(forKey: "looks"); return Array(((q.flatMap { try? JSONDecoder().decode([Look].self,from: $0) }) ?? []).prefix(max)) }()
    static func save() { UserDefaults.standard.set(try? JSONEncoder().encode(all),forKey:"looks") }
}
struct Choice { var id: String, name: String }
enum Closet {
    static let hairCols = [0x23284C,0x4A2C20,0xA8642C,0xF0CE84,0xF2F1EC,0xD9A3DC,0xEE7E9C,0xD23A3A,0x2C7BE0,0x35A88B].map { c3($0) }
    static let eyeCols = [0xC07A2C,0x3B7FE0,0x3FA868,0x9A5BE0,0xD8404A,0x6E7890].map { c3($0) }
    static let clothCols = [0x2F6FC4,0xC23A36,0x2F8F5E,0xE8B23A,0x7E5AD6,0xE88AAE,0xF1F1EE,0x8A93A6,0x2A2D3A].map { c3($0) }
    // odcień skóry liczony względem barwy z tekstury, więc twarz i ciało z różnych modeli zawsze pasują do siebie
    static let skins = [V3(249,226,212),V3(244,203,181),V3(226,176,146),V3(190,136,104),V3(140,94,70)]
    static let tones: [String: (V3,V3)] = ["girl": (V3(243,203,181),V3(244,200,178)),"rival": (V3(243,202,180),V3(244,200,178)),"aoi": (V3(250,230,217),V3(249,230,216)),"kazari": (V3(245,228,216),V3(249,227,212)),"kuro": (V3(245,210,196),V3(247,209,194)),"liz": (V3(250,229,215),V3(249,230,216)),"mia": (V3(245,210,196),V3(247,209,194)),"mira": (V3(249,227,226),V3(249,237,237)),"mizuki": (V3(245,210,196),V3(248,224,213)),"nana": (V3(241,197,177),V3(241,199,180)),"rin": (V3(250,232,219),V3(252,231,217))]
    static func has(_ q: [Choice]) -> [Choice] { q.filter { $0.id == "tank" || heroFile($0.id) != nil } }
    static let faces = has([Choice(id:"girl",name:"Spokojna"),Choice(id:"liz",name:"Zadziorna"),Choice(id:"mia",name:"Łagodna"),Choice(id:"aoi",name:"Ciekawska"),Choice(id:"kuro",name:"Poważna"),Choice(id:"mizuki",name:"Pogodna"),Choice(id:"kazari",name:"Pewna siebie"),Choice(id:"mira",name:"Marzycielska"),Choice(id:"nana",name:"Ciepła"),Choice(id:"rin",name:"Bystra")])
    static let hairs = has([Choice(id:"girl",name:"Długa, prosta"),Choice(id:"rival",name:"Krótka ze spinką"),Choice(id:"liz",name:"Rozwiana"),Choice(id:"mia",name:"Krótka, puszysta"),Choice(id:"aoi",name:"Kocie uszy"),Choice(id:"kuro",name:"Długie pasma"),Choice(id:"mizuki",name:"Kucyk z opaską"),Choice(id:"kazari",name:"Fale z okularami"),Choice(id:"mira",name:"Długie fale"),Choice(id:"nana",name:"Na bok"),Choice(id:"rin",name:"Dwa kucyki")])
    static let tops = has([Choice(id:"tank",name:"Podkoszulek"),Choice(id:"girl",name:"Kurtka baseballowa"),Choice(id:"liz",name:"Kamizelka"),Choice(id:"aoi",name:"Luźna bluza"),Choice(id:"mizuki",name:"Sweter"),Choice(id:"kazari",name:"Koszula w kwiaty"),Choice(id:"mira",name:"Krótki top"),Choice(id:"nana",name:"Bluzka w kratę")])
    static let bottoms = has([Choice(id:"girl",name:"Szorty"),Choice(id:"liz",name:"Dżinsy"),Choice(id:"aoi",name:"Spodnie dresowe"),Choice(id:"mizuki",name:"Białe szorty"),Choice(id:"kazari",name:"Dżinsowe szorty"),Choice(id:"mira",name:"Podarte dżinsy"),Choice(id:"nana",name:"Spódnica")])
    static let shoes = has([Choice(id:"girl",name:"Wysokie trampki"),Choice(id:"liz",name:"Botki"),Choice(id:"aoi",name:"Buty sportowe"),Choice(id:"mizuki",name:"Pantofle"),Choice(id:"kazari",name:"Grube podeszwy"),Choice(id:"mira",name:"Adidasy"),Choice(id:"nana",name:"Mokasyny")])
}

extension Avatar {
    enum Part { case face, hair, tail, top, bottom, shoes, skin }
    func part(_ k: Int, _ lo: Float, _ hi: Float) -> Part { let n = mn.indices.contains(k) ? mn[k] : ""
        if mats[k*2].w == 5 { return .bottom }; if n.contains("CatTail") { return .tail }; if n.uppercased().contains("HAIR") || n.contains("CatEar") || n.contains("Glasses") { return .hair }; if n.contains("Body") { return .skin }; if n.contains("Face") || n.contains("Eye") { return .face }
        if n.contains("Shoes") || hi < 0.3 { return .shoes }; if n.contains("Tops") || n.contains("podkoszulek") || lo > 1.05 { return .top }; return .bottom }
    static func after(_ n: String) -> String? { let q = ["hips":"spine","spine":"chest","chest":"upperChest","upperChest":"neck","neck":"head"]; if let r = q[n] { return r }
        for s in ["left","right"] where n.hasPrefix(s) { let b = String(n.dropFirst(s.count)), m = ["UpperLeg":"LowerLeg","LowerLeg":"Foot","Foot":"Toes","Shoulder":"UpperArm","UpperArm":"LowerArm","LowerArm":"Hand","Hand":"MiddleProximal"]; if let r = m[b] { return s+r }; if b.hasSuffix("Proximal") { return s+b.replacingOccurrences(of:"Proximal",with:"Intermediate") }; if b.hasSuffix("Intermediate") { return s+b.replacingOccurrences(of:"Intermediate",with:"Distal") } }; return nil }
    var grid: Int { ["kazari": 5,"aoi": 5,"mira": 5,"mizuki": 5,"nana": 2][file] ?? 4 }
    // ramka twarzy: szerokość, środek i broda
    func frame() -> (s: Float, o: V3) { var a = V3(repeating: 9), b = -a; let fs = Set(mn.indices.filter { mn[$0].contains("Face_00_SKIN") }); for q in v where fs.contains(Int(q.a+0.5)) && q.b < 1 { let p = V3(q.px,q.py,q.pz); a = min(a,p); b = max(b,p) }; return (b.x-a.x,V3((a.x+b.x)/2,a.y,(a.z+b.z)/2)) }

    static func build(_ L: Look, _ all: [Avatar]) -> Avatar {
        let by = Dictionary(all.map { ($0.file,$0) },uniquingKeysWith: { a,_ in a }), G = by["girl"]!, out = Avatar(); func src(_ n: String) -> Avatar { by[n == "tank" ? "girl" : n] ?? G }
        let S: [(a: Avatar, p: Set<Part>)] = [(src(L.face),[.face]),(src(L.hair),[.hair,.tail]),(src(L.top),L.top == "tank" ? [.skin] : [.top,.skin]),(src(L.bottom),[.bottom,.skin]),(src(L.shoes),[.shoes,.skin])]
        let same = L.bottom == "girl" && (L.top == "girl" || L.top == "tank"); let R = G.frame(); var node: [Int: Int] = [:]
        for k in G.par.indices where !G.hair[k] { node[k] = out.par.count; out.par.append(node[G.par[k]] ?? -1); out.pos.append(G.pos[k]); out.tail.append(G.tail[k]); out.hair.append(false); out.finger.append(G.finger[k]) }
        for (n,k) in G.hum { out.hum[n] = node[k]! }
        var cells: [String: Int] = [:], keys: [String: Int] = [:], cut: Float = 1.01
        for (si,(A,want)) in S.enumerated() { let F = A.frame(), s = R.s/F.s, tone = Closet.tones[A.file] ?? Closet.tones["girl"]!, g = A.grid; func mv(_ p: V3) -> V3 { (p-F.o)*s+R.o }
            // kości: ludzkie na odpowiednik, dodatkowe na najbliższą ludzką powyżej, a włosy przechodzą razem z fryzurą
            var name = [String?](repeating: nil, count: A.par.count); for (n,k) in A.hum { name[k] = n }; var own = name; for k in A.par.indices where own[k] == nil && A.par[k] >= 0 { own[k] = own[A.par[k]] }
            var to = A.par.indices.map { out.hum[own[$0] ?? "hips"] ?? 0 }
            let seg: [(V3,V3,V3)] = A.par.indices.map { k in let n = own[k] ?? "hips", a = A.hum[n].map { A.pos[$0] } ?? .zero, b = out.hum[n].map { out.pos[$0] } ?? a; guard let c = after(n), let i = A.hum[c], let j = out.hum[c] else { return (a,b,.zero) }; return (a,b,V3.zero+(A.pos[i]-a)) }
            let del: [V3] = A.par.indices.map { k in let n = own[k] ?? "hips"; guard let c = after(n), let i = A.hum[c], let j = out.hum[c], let a = A.hum[n], let b = out.hum[n] else { return .zero }; return (out.pos[j]-out.pos[b])-(A.pos[i]-A.pos[a]) }
            func bone(_ p: V3, _ k: Int) -> V3 { let q = seg[k], l = dot(q.2,q.2), t = l > 1e-6 ? clamp(dot(p-q.0,q.2)/l,0,1) : 0; return q.1+(p-q.0)+del[k]*t }
            if want.contains(.hair) { for k in A.par.indices where A.hair[k] { let up = own[k] == "head" || own[k] == "neck"; to[k] = out.par.count; out.par.append(A.par[k] >= 0 ? to[A.par[k]] : 0); let f = { (p: V3) in up ? mv(p) : bone(p,k) }; out.pos.append(f(A.pos[k])); out.tail.append(A.tail[k].map(f)); out.hair.append(true); out.finger.append(0) } }
            var lo = [Float](repeating: 9, count: A.mats.count/2), hi = lo.map { -$0 }, mid = lo.map { _ in V3.zero }; for i in A.i { let q = A.v[Int(i)], k = Int(q.a+0.5); lo[k] = min(lo[k],q.py); hi[k] = max(hi[k],q.py); mid[k] += V3(q.r,q.g,1) }; let gf = Float(g), cu = mid.map { ($0.x/max($0.z,1)*gf).rounded(.down) }, cv = mid.map { ($0.y/max($0.z,1)*gf).rounded(.down) }
            let ps = lo.indices.map { A.part($0,lo[$0],hi[$0]) }; var P = [V3?](repeating: nil, count: A.v.count), N = [Int32](repeating: -1, count: A.v.count), slot = [Int](repeating: -1, count: lo.count)
            func at(_ i: Int) -> V3 { if let p = P[i] { return p }; let q = A.v[i], p = V3(q.px,q.py,q.pz), k = Int(q.a+0.5); var r: V3; if ps[k] == .face || ps[k] == .hair { r = mv(p); if ps[k] == .face && L.face != L.hair { let w = smooth(0.115,0.165,r.y-R.o.y), c = V3(0,R.o.y+0.11,0.02); r = c+(r-c)*(1-0.13*w) } }   // czoło chowa się pod cudzą fryzurą
                 else { r = .zero; var w: Float = 0; for (b,x) in [(q.b0,q.w0),(q.b1,q.w1),(q.b2,q.w2),(q.b3,q.w3)] where x > 0 { r += bone(p,Int(b+0.5))*x; w += x }; r /= max(w,1e-4); if si == 4 { r.y = p.y }; if si == 2 && ps[k] == .skin && !same { let w = (L.bottom == "girl" ? 0.07 : 0.17)*smooth(1.065,1.0,r.y), z = out.pos[out.hum["hips"]!].z; r.x *= 1-w; r.z = z+(r.z-z)*(1-w) } }   // tułów wchodzi pod pasek spodni
                
                P[i] = r; return r }
            if si == 3 { var m: Float = 0; for i in A.i where ps[Int(A.v[Int(i)].a+0.5)] == .bottom { m = max(m,at(Int(i)).y) }; cut = min(1.03,m-0.03) }
            for t in stride(from: 0, to: A.i.count, by: 3) { let I = (0..<3).map { Int(A.i[t+$0]) }, k = Int(A.v[I[0]].a+0.5); guard want.contains(ps[k]) else { continue }
                if ps[k] == .skin { let y = (at(I[0]).y+at(I[1]).y+at(I[2]).y)/3; if si == 2 ? y < cut-0.05 : si == 3 ? y >= cut || y < 0.12 : y >= 0.12 { continue } }
                for i in I { if N[i] < 0 { var q = A.v[i]; let r = at(i); N[i] = Int32(out.v.count); q.px = r.x; q.py = r.y; q.pz = r.z; if si == 2 && q.b < 0.1 && !same { q.b = 0.2 }
                    if slot[k] < 0 { let c5 = q.b > 4.5, u = c5 ? 0 : Int(cu[k]), v = c5 ? 0 : Int(cv[k]), ck = "\(A.file)|\(u)|\(v)"; var c = 0; if !c5 { c = cells[ck] ?? { cells[ck] = out.cells.count; out.cells.append((A.file,u,v,g)); return out.cells.count-1 }() }
                        let mk = "\(si)|\(A.mn.indices.contains(k) && A.mn[k].contains("podkoszulek"))|\(ps[k])|\(c5 ? -1 : c)|\(A.mats[k*2])"; if let e = keys[mk] { slot[k] = e } else { slot[k] = out.mats.count/2; keys[mk] = slot[k]; var a = A.mats[k*2], b = A.mats[k*2+1]
                            func dye(_ i: Int, _ cs: [V4], _ w: Float) { if cs.indices.contains(i) { let c = V3(cs[i].x,cs[i].y,cs[i].z); if c5 { a = V4(c*0.62,5); b = V4(c*0.34,5) } else { b = V4(c,w) } } }
                            switch ps[k] { case .face: if a.w < 0.5 { a = V4(Closet.skins[L.skin]/tone.0,a.w) } else if A.mn[k].contains("EyeIris") { dye(L.eyeC,Closet.eyeCols,130) }
                            case .skin: a = V4(Closet.skins[L.skin]/tone.1,a.w)
                            case .hair, .tail: if a.w == 1 && !(["girl","rival"].contains(A.file) && min(a.x,a.y,a.z) >= 0.85) { if L.hairC >= 0 { dye(L.hairC,Closet.hairCols,100) } else if let h = ready.first(where: { all[$0.model].file == A.file && $0.model > 1 }) { if let c = h.hair { b = V4(c.x,c.y,c.z,100) } else { b.w = 200 } } } else if ps[k] == .tail && L.hairC >= 0 { dye(L.hairC,Closet.hairCols,130) }
                            case .top: if !A.mn[k].contains("podkoszulek") { dye(L.topC,Closet.clothCols,A.file == "girl" ? 100 : 130) }
                            case .bottom: dye(L.botC,Closet.clothCols,130)
                            case .shoes: dye(L.shoeC,Closet.clothCols,130) }
                            out.mats += [a,b] } }
                    if q.b < 4.5 { let c = cells["\(A.file)|\(Int(cu[k]))|\(Int(cv[k]))"]!; q.r = Float(c)+clamp(q.r*gf-cu[k],0.002,0.998); q.g = clamp(q.g*gf-cv[k],0.002,0.998) } else { q.r = r.x; q.g = r.y }
                    q.a = Float(slot[k]); let b = [q.b0,q.b1,q.b2,q.b3].map { Float(to[Int($0+0.5)]) }; q.b0 = b[0]; q.b1 = b[1]; q.b2 = b[2]; q.b3 = b[3]; out.v.append(q); let m = ps[k] == .face ? s : 1; for c in 0..<12 { out.face.append(A.face[i*12+c]*m) } }
                    out.i.append(UInt32(N[i])) } }
        }
        // komórki tekstury układają się w siatkę dopiero, gdy wiadomo, ile ich jest
        let n = out.cells.count, K = n <= 16 ? 4 : n <= 25 ? 5 : n <= 36 ? 6 : 7, inv = 1/Float(K); out.side = K; for i in out.v.indices where out.v[i].b < 4.5 { let c = Int(out.v[i].r), f = out.v[i].r-Float(c); out.v[i].r = (Float(c%K)+f)*inv; out.v[i].g = (Float(c/K)+out.v[i].g)*inv }
        out.kid = out.par.indices.map { p in out.par.firstIndex(of: p) ?? -1 }; return out }
}
