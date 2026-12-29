import Cocoa
import simd

// MARK: edytor postaci – linie prowadzą od nazw do miejsc na postaci, warianty i kolory po prawej
struct Edit { var look: Look, slot: Int, fresh: Bool, old: Look, back: Int, cat = 0, ask = false, turn: Float = 0, at = [V3](repeating: .zero, count: 7)
    static let cats = ["Fryzura","Twarz","Oczy","Karnacja","Góra","Dół","Buty","Imię"], keys = ["hair","face","","","top","bottom","shoes",""]
    // ujęcie: odległość, wysokość kamery i punktu, na który patrzy
    var view: V3 { [V3(1.75,1.40,1.27),V3(1.45,1.40,1.29),V3(1.25,1.40,1.31),V3(2.9,1.15,0.92),V3(2.1,1.25,1.05),V3(2.2,0.95,0.68),V3(1.7,0.70,0.33),V3(2.9,1.15,0.92)][cat] }
    var items: [Choice] { [Closet.hairs,Closet.faces,[],[],Closet.tops,Closet.bottoms,Closet.shoes,[]][cat] }
    var pick: Int { let id = [look.hair,look.face,"","",look.top,look.bottom,look.shoes,""][cat]; return items.firstIndex { $0.id == id } ?? 0 }
    var cols: [V4?] { let own: [V4?] = [nil]; switch cat { case 0: return own+Closet.hairCols; case 2: return look.face == "nana" ? [] : own+Closet.eyeCols; case 3: return Closet.skins.map { V4($0/255,1) }; case 4: return look.top == "tank" ? [] : own+Closet.clothCols; case 5, 6: return own+Closet.clothCols; default: return [] } }
    var col: Int { switch cat { case 0: return look.hairC+1; case 2: return look.eyeC+1; case 3: return look.skin; case 4: return look.topC+1; case 5: return look.botC+1; case 6: return look.shoeC+1; default: return 0 } }
    mutating func set(item k: Int) { guard items.indices.contains(k) else { return }; let id = items[k].id; switch cat { case 0: look.hair = id; case 1: look.face = id; case 4: look.top = id; case 5: look.bottom = id; case 6: look.shoes = id; default: break } }
    mutating func set(col k: Int) { guard cols.indices.contains(k) else { return }; switch cat { case 0: look.hairC = k-1; case 2: look.eyeC = k-1; case 3: look.skin = k; case 4: look.topC = k-1; case 5: look.botC = k-1; case 6: look.shoeC = k-1; default: break } }
    mutating func random() { func r(_ n: Int) -> Int { Bool.random() ? -1 : Int.random(in: 0..<n) }; let c = Closet.clothCols.count; look.face = Closet.faces.randomElement()!.id; look.hair = Closet.hairs.randomElement()!.id; look.top = Closet.tops.randomElement()!.id; look.bottom = Closet.bottoms.randomElement()!.id; look.shoes = Closet.shoes.randomElement()!.id; look.hairC = r(Closet.hairCols.count); look.eyeC = r(Closet.eyeCols.count); look.skin = Int.random(in: 0..<Closet.skins.count); look.topC = r(c); look.botC = r(c); look.shoeC = r(c) }
    // miejsca, do których prowadzą linie, w spoczynkowym układzie szkieletu
    static func anchors(_ a: Avatar) -> [(Int,V3)] { func b(_ n: String) -> (Int,V3) { let k = a.hum[n] ?? 0; return (k,a.pos[k]) }; let h = b("head"), c = b("upperChest"), l = b("rightUpperLeg"), f = b("rightFoot"), n = b("leftHand"); return [(h.0,h.1+V3(-0.02,0.19,-0.03)),(h.0,h.1+V3(0.01,0.025,-0.075)),(h.0,h.1+V3(0.035,0.058,-0.07)),(n.0,n.1+V3(-0.05,0,-0.02)),(c.0,c.1+V3(0.03,0.02,-0.09)),(l.0,l.1+V3(0,-0.12,-0.08)),(f.0,f.1+V3(0,-0.03,-0.08))] }
}
final class Minis { nonisolated(unsafe) static var all: [String: CGImage?] = [:]
    static func get(_ part: String, _ id: String) -> CGImage? { let n = "mini_\(part)_\(id)"; if let q = all[n] { return q }; var r: CGImage?; for d in [Bundle.main.resourcePath ?? "","Resources","Prywatne"] { if let i = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(d)/\(n).jpg") as CFURL,nil) { r = CGImageSourceCreateImageAtIndex(i,0,nil); break } }; all[n] = r; return r } }

extension HUD {
    func editPage(_ g: Game, _ W: CGFloat, _ H: CGFloat, _ u: CGFloat) { guard let e = g.edit else { return }; veil(W,H,190*u,150*u); title("Własna postać",64*u,70*u,56*u)
        // zapisane postacie
        var X = 68*u; for (k,l) in Look.all.enumerated() { let me = k == e.slot, w = kit.text(me ? e.look.name : l.name,X,124*u,15*u,me ? .bold : .medium,alpha:me ? 1 : 0.78); if me { kit.box(X,135*u,w,2*u,Ink.white,r:u) }; hit(X-10*u,108*u,w+20*u,32*u,300+k); X += w+26*u }
        if Look.all.count < Look.max { let w = kit.text("+ Nowa",X,124*u,15*u,.semibold,alpha:0.9); hit(X-10*u,108*u,w+20*u,32*u,400) }
        // nazwy części i linie do postaci
        let vp = ren?.lastVP, lx = 236*u, y0 = max(206*u,H*0.5-150*u), px = W-372*u
        for (k,c) in Edit.cats.enumerated() { let on = e.cat == k, z = grow(k,on), y = y0+CGFloat(k)*49*u; kit.text(c,lx-14*u,y,(18+7*z)*u,.semibold,align:1,alpha:0.80+0.20*z); hit(40*u,y-24*u,lx-26*u,48*u,k)
            guard k < 7, let vp else { continue }; let q = vp*V4(e.at[k],1); if q.w <= 0.05 { continue }; let p = CGPoint(x: (CGFloat(q.x/q.w)*0.5+0.5)*W, y: (0.5-CGFloat(q.y/q.w)*0.5)*H); if p.y < 150*u || p.y > H-90*u || p.x < lx+40*u || p.x > px-20*u { continue }
            let R = (on ? 6.5 : 4)*u; if on { kit.line([CGPoint(x: lx,y: y),CGPoint(x: lx+46*u,y: y),p],1.8*u,1); kit.line([p,CGPoint(x: px-70*u,y: y0-10*u),CGPoint(x: px-16*u,y: y0-10*u)],1.8*u,1) } else { kit.line([CGPoint(x: lx,y: y),CGPoint(x: lx+30*u,y: y),p],1*u,0.42) }
            kit.box(p.x-R,p.y-R,2*R,2*R,on ? Ink.white : Ink.c(1,1,1,0.35),r:R,line:Ink.white,lw:1.4*u); hit(p.x-15*u,p.y-15*u,30*u,30*u,k) }
        // warianty i kolory wybranej części
        var y = y0-10*u; let its = e.items, big = e.cat == 7 ? (HUD.still || Int(CACurrentMediaTime()*2)%2 == 0 ? e.look.name+"|" : e.look.name+" ") : its.isEmpty ? "Kolor" : its[e.pick].name; kit.text(big,px,y,29*u,.semibold,fit:330*u); y += 36*u
        if e.cat == 7 { kit.text("Wpisz imię z klawiatury.",px,y,14.5*u,alpha:0.9) }; let s = 70*u, gap = 13*u
        for (k,c) in its.enumerated() { let x = px+CGFloat(k%4)*(s+gap), yy = y+CGFloat(k/4)*(s+gap), me = k == e.pick; if me { kit.box(x-4*u,yy-4*u,s+8*u,s+8*u,nil,r:15*u,line:Ink.white,lw:2.4*u) }; if let i = Minis.get(Edit.keys[e.cat],c.id) { kit.pic(i,x,yy,s,s,11*u,me ? 1 : 0.88) } else { kit.box(x,yy,s,s,Ink.cap,r:11*u); kit.text(c.name,x+s/2,yy+s/2,11*u,align:0.5,fit:s-8*u) }; hit(x-gap/2,yy-gap/2,s+gap,s+gap,100+k) }
        y += CGFloat((its.count+3)/4)*(s+gap)+20*u; let d = 27*u
        for (k,c) in e.cols.enumerated() { let x = px+CGFloat(k%8)*41*u, yy = y+CGFloat(k/8)*41*u; if k == e.col { kit.box(x-4*u,yy-4*u,d+8*u,d+8*u,nil,r:d,line:Ink.white,lw:2.2*u) }; if let c { kit.box(x,yy,d,d,Ink.c(CGFloat(c.x),CGFloat(c.y),CGFloat(c.z)),r:d/2) } else { kit.box(x,yy,d,d,Ink.cap,r:d/2,line:Ink.white,lw:1.2*u); kit.text("–",x+d/2,yy+d/2-u,16*u,.semibold,align:0.5,shade:false) }; hit(x-7*u,yy-7*u,41*u,41*u,200+k) }
        // działania
        X = 64*u; for (t,k) in [("Wróć",20),("Wylosuj",21)]+(e.fresh ? [] : [(e.ask ? "Na pewno usunąć?" : "Usuń",22)]) { let w = kit.text(t,X,H-48*u,18*u,.semibold,k == 22 && e.ask ? Ink.red : Ink.white,alpha:0.92); hit(X-18*u,H-70*u,w+36*u,44*u,k); X += w+38*u }
        let w = kit.size("Zapisz",20*u,.bold).width+64*u, bx = W-64*u-w; kit.box(bx,H-72*u,w,48*u,Ink.white,r:24*u); kit.text("Zapisz",bx+w/2,H-48*u,20*u,.bold,Ink.navy,align:0.5,shade:false); hit(bx,H-76*u,w,56*u,23)
        let room = bx-X-20*u; if room > 260*u { kit.caps(e.cat == 7 ? [("↑ ↓","część"),("ENTER","zapisz")] : [("↑ ↓","część"),("← →","wariant"),("C","kolor"),("R","los")],X+room/2,H-48*u,u*0.92,align:0.5,fit:room) } }
}
extension Panels {
    func line(_ p: [CGPoint], _ lw: CGFloat, _ a: CGFloat) { let m = CGMutablePath(); m.addLines(between: p.map { CGPoint(x: $0.x, y: H-$0.y) }); raw(m,lw,a) }
}

extension GameView {
    func model(_ slot: Int) -> Int { 2+extras.count+added.count+slot }
    func wear() { guard let e = game.edit else { return }; Look.all[e.slot] = e.look; let t0 = CACurrentMediaTime(), m = model(e.slot), a = Avatar.build(e.look,game.av); defer { if env["BRYZA_FPS"] != nil { print("strój ms",Int((CACurrentMediaTime()-t0)*1000),a.v.count,"wierzch.",a.mats.count/2,"mat.",a.side) } }; if m < game.av.count { game.av[m] = a } else { game.av.append(a) }; heroes = ready+own(); ren.keepCloth = true; ren.dress(m,a) }
    // otwiera wybraną własną postać albo zaczyna nową: podkoszulek, szorty i trampki
    func openEdit(_ slot: Int? = nil) { if hud.loading { return }; let back = game.edit?.back ?? game.set.hero; if let s = slot, Look.all.indices.contains(s) { game.edit = Edit(look: Look.all[s], slot: s, fresh: false, old: Look.all[s], back: back, cat: game.edit?.cat ?? 0) } else { if Look.all.count >= Look.max { openEdit(0); return }; var l = Look.start; l.name = L("Postać")+" \(Look.all.count+1)"; Look.all.append(l); game.edit = Edit(look: l, slot: Look.all.count-1, fresh: true, old: l, back: back) }
        wear(); game.set.hero = stock+game.edit!.slot; game.seeTwo = false; keys = [] }
    func drop(_ s: Int) { let m = model(s); Look.all.remove(at: s); game.av.remove(at: m); heroes = ready+own(); ren.undress(m); let gone = stock+s; if game.set.hero2 == gone { game.set.hero2 = 1 } else if game.set.hero2 > gone { game.set.hero2 -= 1 }; if game.riv >= gone { game.riv = 0 } }
    func closeEdit() { game.edit = nil; ren.keepCloth = false; ren.cloth = [:]; Look.save(); game.apart(); let u = UserDefaults.standard; u.set(game.set.hero,forKey:"hero"); u.set(game.set.hero2,forKey:"hero2"); hud.sel = 4; game.showHero = true }
    func saveEdit() { guard var e = game.edit else { return }; let n = e.look.name.trimmingCharacters(in: .whitespaces); e.look.name = n.isEmpty ? L("Postać")+" \(e.slot+1)" : n; game.edit = e; Look.all[e.slot] = e.look; heroes = ready+own() }
    func leaveEdit() { guard let e = game.edit else { return }; if e.fresh { let b = e.back; game.set.hero = b < stock+e.slot ? b : 0; drop(e.slot) } else { game.edit!.look = e.old; wear() }; closeEdit() }
    func editGo(_ k: Int) { guard var e = game.edit else { return }; let was = e.look; if k != 22 { e.ask = false }
        switch k { case 0..<8: e.cat = k; case 100..<200: e.set(item: k-100); case 200..<300: e.set(col: k-200)
        case 300..<400: if k-300 != e.slot { saveEdit(); openEdit(k-300) }; return
        case 400: saveEdit(); openEdit(); return
        case 20: leaveEdit(); return
        case 21: e.random()
        case 22: if e.fresh { return }; if !e.ask { e.ask = true } else { game.set.hero = e.back < stock+e.slot ? e.back : 0; drop(e.slot); closeEdit(); return }
        case 23: saveEdit(); closeEdit(); return
        default: break }; game.edit = e; if e.look != was { wear() } }
    func editKey(_ ev: NSEvent) { guard let e = game.edit else { return }; func w(_ v: Int, _ n: Int, _ d: Int) -> Int { (v+d+n)%max(1,n) }
        switch ev.keyCode { case 53: editGo(20); return; case 36, 76: editGo(23); return; case 125, 48: editGo(w(e.cat,8,1)); return; case 126: editGo(w(e.cat,8,-1)); return
        case 123, 124: let d = ev.keyCode == 124 ? 1 : -1; if !e.items.isEmpty { editGo(100+w(e.pick,e.items.count,d)) } else if !e.cols.isEmpty { editGo(200+w(e.col,e.cols.count,d)) }; return
        default: break }
        if e.cat == 7 { var l = e.look; if ev.keyCode == 51 { if !l.name.isEmpty { l.name.removeLast() } } else if let c = ev.characters, l.name.count < 14, c.allSatisfy({ $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" }) { l.name += c }; game.edit!.look = l; Look.all[e.slot] = l; return }
        switch ev.keyCode { case 8: if !e.cols.isEmpty { editGo(200+w(e.col,e.cols.count,ev.modifierFlags.contains(.shift) ? -1 : 1)) }; case 15: editGo(21); case 45: if Look.all.count < Look.max { editGo(400) }; case 51, 117: editGo(22); case 46: setMusic(!hud.music); default: break } }
}
