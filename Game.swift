import Foundation
import AVFoundation
import simd

struct Skater { var s: Float = 6, d: Float = 0, v: Float = 0, psi: Float = 0, air: Float = 0, vy: Float = 0, slide: Float = 0, dir: Float = 1, steer: Float = 0, tuck: Float = 0, push: Float = 0, lean: Float = 0, sway: Float = 0, jumpK: Float = 0, bump: Float = 0, crash: Float = 0, safe: Float = 0, wasWet = false, gT: Float = 9, aT: Float = 9, dry: Float = 9, fall: Float = 0, fv: Float = 0, fd: Float = 0, fallK: Float = 1, spin: Float = 0, kick: Float = 0, kickOn = false, rate: Float = 0, aero: Float = 0, aeroT: Float = 0, aeroOn = false, done: Float = -1, joy: Float = 0, joyT: Float = 0
    // triki: 1 shove-it, 2 kickflip, 3 360 flip, 4 grab; „got” to zebrane w tym skoku (po trzy bity na trik)
    var trick = 0, got = 0, tt: Float = 0, pts: Float = 0, grabK: Float = 0, man: Float = 0, manT: Float = 0, hold: Float = 0, wob: Float = 0, manOn = false, pS: Float = 0, pU = false, pL = false
    var grounded: Bool { air <= 0 } }
struct Input { var steer: Float = 0; var up = false, slide = false, jump = false, trick = 0 }
struct Spark { var p, v: V3; var life, max, size: Float; var c: V4 }
enum Phase { case menu, count, race, finish }
// to, co każdy gracz ma własne (drugi gracz czeka w „side”; flipSide zamienia obu miejscami)
struct Side { var score: Float = 0, combo = 1, comboT: Float = 0, slidePts: Float = 0, jumpAir: Float = 0, jumpBuf: Float = 0, lives = 0, out = false, shake: Float = 0, msg = "", msgT: Float = 0, input = Input() }
let camNames = ["klasyczna","niska","daleka","z oczu","z przodu"]

final class Game {
    var world: World, set = Settings(), traffic = Traffic(), av: [Avatar] = [], hairs = [HairState(),HairState()]; var road: Road { world.road }
    static let poseT = ProcessInfo.processInfo.environment["BRYZA_POSE"]   // test: stała poza
    var me = Skater(), rival = Skater(), phase = Phase.menu, paused = false, auto = false, demo = false, demoCam = 0
    var time: Float = 0, clock: Float = 0, count: Float = 0, score: Float = 0, combo = 1, comboT: Float = 0, slidePts: Float = 0, jumpAir: Float = 0, jumpBuf: Float = 0, place = 0, lives = 0, out = false, shake: Float = 0, slowT: Float = 0, showHero = false, msg = "", msgT: Float = 0, best: Float, bestScore: Int, record = false, won = false
    var sparks: [Spark] = [], rng = RNG(5), input = Input(), wet: (Float, Float) -> Float = { _,_ in 0 }
    var sfx: ((String) -> Void)?
    // dwóch graczy na jednym ekranie
    var duo = false, split = 0, flip = false, side = Side(), cams = [0,0]
    var two: Bool { duo && !demo && !endless }
    var splitOn: Bool { two && phase != .menu && show == nil }
    func flipSide() { swap(&me,&rival); let a = side; side = Side(score: score, combo: combo, comboT: comboT, slidePts: slidePts, jumpAir: jumpAir, jumpBuf: jumpBuf, lives: lives, out: out, shake: shake, msg: msg, msgT: msgT, input: input); score = a.score; combo = a.combo; comboT = a.comboT; slidePts = a.slidePts; jumpAir = a.jumpAir; jumpBuf = a.jumpBuf; lives = a.lives; out = a.out; shake = a.shake; msg = a.msg; msgT = a.msgT; input = a.input; flip.toggle() }
    func nextCam(_ n: Int) { cams[n] = (cams[n]+1)%camNames.count; UserDefaults.standard.set(cams[n],forKey:"cam\(n)"); if n == 1 { flipSide() }; say("Kamera \(camNames[cams[n]])"); if n == 1 { flipSide() } }
    func first(_ k: Skater, _ o: Skater) -> Bool { k.done >= 0 && (o.done < 0 || k.done <= o.done) }
    // kto się cieszy, a kto spuszcza głowę
    func party(_ dt: Float) { func go(_ k: inout Skater, _ w: Float) { if k.joy*w < 0 || (w != 0 && k.joy == 0) { k.joy = 0; k.joyT = 0 }; k.joy = w == 0 ? 0 : clamp(k.joy+w*dt*1.6,-1,1); k.joyT += dt }
        if two { let a: Float = me.done < 0 ? 0 : first(me,rival) ? 1 : -1, b: Float = rival.done < 0 ? 0 : first(rival,me) ? 1 : -1; go(&me,a); go(&rival,b) } else { let f = phase == .finish && !out; go(&me,f ? (won ? 1 : -1) : 0); go(&rival,f && !won && rival.done >= 0 ? 1 : 0) } }
    func duoTick(_ dt: Float) { if phase == .race { time += dt }; traffic.update(self,dt)
        for n in 0..<2 { if n == 1 { flipSide(); msgT = max(0,msgT-dt); shake = max(0,shake-dt*1.5) }; comboT = max(0,comboT-dt); if comboT == 0 { combo = 1 }
            if input.jump { jumpBuf = 0.18 }; var i = input; i.jump = jumpBuf > 0; jumpBuf = max(0,jumpBuf-dt); if auto || me.done >= 0 { i = ai(me,1,lane: n == 0 ? 0.9 : -0.9); if me.done >= 0 { i.up = false; me.safe = 1 } }; input.jump = false
            step(&me,i,dt,player:me.done < 0); collide(&me,me.done < 0); if me.done < 0 { if me.slide > 0.35 { slidePts += dt*me.v*9*me.slide } else if slidePts > 0 { if slidePts > 40 { addPoints(slidePts.rounded(),"ŚLIZG") }; slidePts = 0 } }
            if phase == .race && me.done < 0 && me.s >= road.finish { me.done = time; if first(me,rival) { score += 1000 }; sfx?("go") }
            if me.done >= 0 { me.v = min(me.v,max(5,me.v-dt*3)); if me.s > road.total-90 { me.v = 0 } }; if n == 1 { flipSide() } }
        if abs(rival.s-me.s) < 1.1 && abs(me.d-rival.d) < 0.62 && me.air < 0.7 && rival.air < 0.7 { let q: Float = me.d > rival.d ? 1 : -1; me.d += q*dt*2.2; rival.d -= q*dt*2.2 }
        // meta: czekamy na drugiego gracza, ale nie dłużej niż minutę
        if phase == .race { let a = me.done, b = rival.done; if (a >= 0 && b >= 0) || (max(a,b) >= 0 && time > max(a,b)+60) { phase = .finish; won = first(me,rival) } } }
    var weather = 0, wx = Weather(), reel = Reel(), show: Show?, shown = false, camCut = false, finW: Float = 0, life: Float = 100, stream: Stream?, prep: ((World) -> Any?)?, adopt: ((World,Any?,Float) -> Void)?
    init(_ w: World) { world = w; best = 0; bestScore = 0; let u = UserDefaults.standard; if u.object(forKey: "diff") != nil { set.diff = min(2,u.integer(forKey: "diff")); set.len = min(3,u.integer(forKey: "len")); set.hero = min(heroes.count-1,u.integer(forKey: "hero")); set.hero2 = min(heroes.count-1,u.object(forKey: "hero2") as? Int ?? 1) }; duo = u.bool(forKey: "duo") && set.len != 3; split = min(1,max(0,u.integer(forKey: "split"))); weather = min(6,max(0,u.integer(forKey: "weather"))); cams = (0..<2).map { min(camNames.count-1,max(0,u.integer(forKey: "cam\($0)"))) }; reset(.menu) }
    // rywalkę losuje gra (nigdy postaci gracza), drugi gracz wybiera sam; w menu przy jego wyborze z przodu stoi jego postać
    var edit: Edit?; var riv = 1, seeTwo = false; nonisolated(unsafe) static var tryRival: Int?
    func who(_ j: Int) -> Int { ((j == 0) != flip) != (seeTwo && two && phase == .menu) ? set.hero : two ? set.hero2 : riv }
    func pickRival() { riv = heroes.indices.filter { $0 != set.hero }.randomElement()!; if let q = Game.tryRival, q != set.hero { riv = q } }
    func apart() { if two && set.hero2 == set.hero { set.hero2 = (set.hero+1)%heroes.count }; if riv == set.hero { pickRival() } }
    func loadBest() { let u = UserDefaults.standard; best = u.float(forKey: "best-\(set.key)"); bestScore = u.integer(forKey: "score-\(set.key)"); if set.key == "0-1-1" && best == 0 { best = u.float(forKey: "best"); bestScore = u.integer(forKey: "score") } }
    // rozbryzg: krople, mgiełka i tafla wody na boki
    func splash(_ s: Float, _ d: Float, _ v: Float, _ n: Int, _ k: Float) { let rp = road.at(s), b = rp.p+rp.r*d+rp.u*0.02; for q in 0..<n { let sd: Float = rng.f() < 0.5 ? -1 : 1, a = rng.f(), big = q%9 == 8, z = -rng.r(0.27,0.42)*(v < 0 ? -1 : 1)   // krople zostają w tyle, bo woda nie jedzie z deską
        sparks.append(Spark(p: b+rp.r*(sd*rng.r(0.09,0.16))+rp.f*z, v: rp.f*(v*rng.r(0.18,0.46))+rp.r*(sd*(0.6+2.9*a)*k)+V3(0,(0.5+2.3*rng.f()*(1.15-a*0.7))*k,0), life: 0, max: rng.r(0.25,0.60), size: big ? rng.r(0.04,0.10)*k : rng.r(0.0030,0.0085)*(0.75+0.35*k), c: big ? V4(0.92,0.97,1,0.07) : V4(0.93,0.98,1,rng.r(0.55,0.85)))) }
        if sparks.count > 1600 { sparks.removeFirst(sparks.count-1600) } }
    func hit(_ k: inout Skater, _ me: Bool) { if k.safe > 0 { return }; let speed = k.v; let easy = me && set.diff == 0; k.v = easy ? min(k.v*0.5,10) : min(k.v*0.30,5); k.crash = easy ? 0.7 : 1.25; k.safe = 2.6; k.psi *= 0.2; if me && endless { hurt(speed,car: false); if life <= 0 { wipeOut(&k); sfx?("crash"); return } }; if me { say("KRAKSA!"); combo = 1; comboT = 0; slidePts = 0; sfx?("crash") } }
    func collide(_ k: inout Skater, _ me: Bool) { k.crash = max(0,k.crash-dts); k.safe = max(0,k.safe-dts)
        for i in traffic.cars.indices { let c = traffic.cars[i], D = abs(c.s-k.s), W = abs(c.d-k.d); if D < c.len*0.5+0.22 && W < c.hw+[0.10,0.18,0.24][set.diff] && k.air < 1.35 && k.safe <= 0 { knock(&k,i,me) } else if me && !c.near && D < 1.2 && W < c.hw+0.95 && k.v > 11 && k.safe <= 0 && phase == .race { traffic.cars[i].near = true; addPoints(150,"O WŁOS!") } }
        for b in traffic.bars where b.kind == 0 || b.kind == 2 { if abs(b.s-k.s) < 0.45 && abs(b.d-k.d) < 1.02 && k.air < 0.85 { hit(&k,me) } }
        for i in traffic.cones.indices where !traffic.cones[i].hit { let c = traffic.cones[i]; if abs(c.s-k.s) < 0.34 && abs(c.d-k.d) < 0.33 && k.air < 0.5 { let r = road.at(c.s); traffic.cones[i].hit = true; traffic.cones[i].p = r.p+r.r*c.d+V3(0,0.05,0); traffic.cones[i].vel = r.f*k.v*rng.r(0.7,1.05)+r.r*rng.r(-3,3)+V3(0,rng.r(2.5,5),0); traffic.cones[i].spin = rng.r(6,14); traffic.cones[i].y = r.p.y; k.v *= 0.93; if me { if endless { life = max(1,life-1.5) }; sfx?("cone"); if comboT <= 0 { combo = 1 } } } } }
    var dts: Float = 1/120
    // w menu widać wybraną pogodę od razu; losowa pokazuje zwykły wygląd planszy
    func makeWx() -> Weather { endless || (phase == .menu && weather == 0) ? Weather() : Weather(stage: set.stage,choice: weather) }
    func reset(_ p: Phase) { phase = p; pickRival(); apart(); me = Skater(); rival = Skater(); me.s = 14; me.d = 1.3; rival.s = 17; rival.d = -1.5; time = 0; count = 3.2; score = 0; combo = 1; comboT = 0; slidePts = 0; msg = ""; msgT = 0; sparks = []; paused = false; record = false; place = 0; out = false; shake = 0; slowT = 0; lives = [0,3,2][set.diff]; wx = makeWx(); reel = Reel(); show = nil; shown = false; finW = 0; camCut = true; life = 100; side = Side(); if endless { lives = 0 }; if two && p != .menu { lives = 0; me.s = 15; rival.s = 15 }
        traffic.reset(road,set.diff); hairs = [HairState(),HairState()]; loadBest(); if p == .menu { traffic.cones = []; traffic.bars = []; traffic.next = 1e9; traffic.work = 1e9; stream = nil; me.s = road.s0+330; me.v = 14; rival.s = me.s+15; rival.v = 14 } }
    func ai(_ k: Skater, _ skill: Float, lane: Float) -> Input {
        let a = road.at(k.s+k.v*0.75).k, now = road.at(k.s+2).k; var i = Input(); let tgt = traffic.lane(k,clamp(a*115,-2.2,2.2)+lane), dodge = min(1,abs(tgt-k.d)*0.25)
        let grip: Float = 7.0; let need = now*k.v; let om = min(1.7, (k.slide > 0.3 ? 16.5 : grip)/max(k.v,3))
        i.steer = clamp((need*0.65 + clamp((tgt-k.d)*(0.10+0.05*dodge),-0.36,0.36) - k.psi*2.4)/om,-1,1); i.up = abs(a) < 0.017 || k.v < 15; i.slide = abs(now)*k.v*k.v > grip*0.93*skill || (abs(a)*k.v*k.v > grip*1.25 && abs(now) > 0.008); return i }
    // w menu i w demo każda postać jedzie po swojemu: inny tor, inny rytm skrętów, skoki w innych chwilach
    nonisolated(unsafe) static var same = false   // tylko do porównania w teście
    func own(_ k: Skater, _ n: Int, _ dt: Float) -> Input { let c = clock, z = n == 0; if Game.same { return ai(k,1,lane: z ? 0.9 : -0.9) }; var i = ai(k,z ? 1.25 : 0.80,lane: z ? 0.9+0.9*sin(c*0.43) : -0.9+0.8*sin(c*0.71+2.1)); i.steer = clamp(i.steer*(z ? 0.85 : 1)+(z ? 0.42*sin(c*0.93)+0.12*sin(c*2.9) : 0.50*sin(c*1.71+1.3)+0.10*sin(c*3.7)),-1,1)
        let T: Float = z ? 17.3 : 11.9; i.jump = k.grounded && k.v > 9 && abs(k.steer) < 0.45 && (c+(z ? 4 : 8)).truncatingRemainder(dividingBy: T) < dt*1.5; if !k.grounded && k.aT > 0.10 && k.got == 0 { i.trick = 1+Int((c+(z ? 4 : 8))/T*(z ? 1 : 3))%4 }; return i }
    func puddle(_ d: Float, _ s: Float) -> Float { wet(d,s)*(1-road.cover(s)) }   // w tunelu jest sucho
    func say(_ t: String) { msg = t; msgT = 1.5 }
    func emit(_ k: Skater, _ rp: RP, _ n: Int, _ water: Bool) { let base = rp.p+rp.r*k.d, vel = rp.f*k.v
        for _ in 0..<n { let side = -k.dir; let p = base+rp.r*rng.r(-0.35,0.35)+rp.f*rng.r(-0.4,0.3)+rp.u*0.05
            if water { sparks.append(Spark(p: p, v: vel*rng.r(0.35,0.8)+rp.r*(side*rng.r(0.8,4.6))+V3(0,rng.r(0.7,3.0),0), life: 0, max: rng.r(0.35,0.75), size: rng.r(0.005,0.018), c: V4(0.93,0.98,1,0.9))) }
            if water && rng.f() < 0.10 { sparks.append(Spark(p: p, v: vel*rng.r(0.4,0.7)+rp.r*(side*rng.r(0.5,2))+V3(0,rng.r(0.4,1.2),0), life: 0, max: rng.r(0.4,0.8), size: rng.r(0.09,0.20), c: V4(0.92,0.97,1,0.13))) }
            if !water { sparks.append(Spark(p: p, v: vel*rng.r(0.15,0.4)+rp.r*(side*rng.r(0.3,1.8))+V3(0,rng.r(0.2,0.9),0), life: 0, max: rng.r(0.4,0.9), size: rng.r(0.05,0.13), c: V4(0.86,0.90,0.96,0.15))) } }
        if sparks.count > 1600 { sparks.removeFirst(sparks.count-1600) } }
    // MARK: triki
    static let trickLen: [Float] = [1,0.42,0.42,0.62], trickPts: [Float] = [0,120,160,300], trickNames = ["","SHOVE-IT","KICKFLIP","360 FLIP","GRAB"]; nonisolated(unsafe) static var tryTrick = 0   // tylko do testu
    // w powietrzu nowe naciśnięcie kierunku kręci deską, na prostej przytrzymany ślizg podnosi przednie koła
    func tricks(_ k: inout Skater, _ i: inout Input, _ dt: Float, _ player: Bool) { let hand = player && !auto && k.done < 0; k.wob = max(0,k.wob-dt*1.1)
        if k.grounded { let T = Game.tryTrick == 5, can = T || (hand && i.slide && abs(i.steer) < 0.5 && abs(k.steer) < (k.manOn ? 0.45 : 0.15) && k.slide < 0.05 && k.v > 4.5 && k.crash <= 0 && !k.kickOn && k.wob < 0.2); k.hold = can ? k.hold+dt : 0
            if can && !k.manOn && k.hold > 0.10 { k.manOn = true; k.manT = 0; if player { sfx?("trick") } }
            if k.manOn { if can { k.manT += dt; i.up = false; i.steer *= 0.5; if k.manT > 3.2 { k.manOn = false; k.hold = -1; miss(&k,player,0.80) } } else { endManual(&k,player) } }
        } else { if k.manOn { endManual(&k,player) }; var w = i.trick; if hand && k.aT > 0.03 { if i.steer < -0.5 && k.pS > -0.5 { w = 1 } else if i.steer > 0.5 && k.pS < 0.5 { w = 2 } else if i.up && !k.pU { w = 3 } else if i.slide && !k.pL { w = 4 } }; if Game.tryTrick > 0 && Game.tryTrick < 5 && k.got == 0 && k.aT > 0.08 { w = Game.tryTrick }
            if k.trick == 0 && w > 0 { k.trick = w; k.tt = 0; if player { sfx?("trick") } }
            if k.trick == 4 { k.tt += dt; if (hand ? !i.slide : k.tt > 0.45) || (k.vy < 0 && k.air < 0.32) { count(&k) } } else if k.trick > 0 { k.tt += dt; if hand { i.steer = 0 }; if k.tt >= Game.trickLen[k.trick] { count(&k) } } }
        k.pS = hand ? (i.steer == 0 && k.trick > 0 && k.trick < 4 ? k.pS : i.steer) : 0; k.pU = i.up; k.pL = i.slide; k.man += ((k.manOn ? 1 : 0)-k.man)*min(1,dt*9); if k.man < 0.004 { k.man = 0 }; k.grabK += ((k.trick == 4 ? 1 : 0)-k.grabK)*min(1,dt*13); if k.grabK < 0.004 { k.grabK = 0 } }
    func count(_ k: inout Skater) { if k.trick == 4 { if k.tt > 0.12 { k.pts += (60+240*k.tt).rounded(); k.got = k.got<<3|4 } } else { k.pts += Game.trickPts[k.trick]; k.got = k.got<<3|k.trick }; k.trick = 0; k.tt = 0 }
    func endManual(_ k: inout Skater, _ player: Bool) { k.manOn = false; if player && k.manT > 0.45 { addPoints((k.manT*150).rounded(),"MANUAL") } }
    func miss(_ k: inout Skater, _ player: Bool, _ keep: Float) { k.v *= keep; k.wob = 1; if player { combo = 1; comboT = 0; shake = max(shake,0.35); say("NIEUDANY TRIK!"); sfx?("bump") } }
    // lądowanie: deska musi zdążyć się obrócić, inaczej trik przepada
    func land(_ k: inout Skater, _ player: Bool) { var bad = false; if k.trick > 0 { if k.trick == 4 || k.tt > Game.trickLen[k.trick]*0.80 { count(&k) } else { bad = true } }
        if bad { miss(&k,player,0.62) } else if player { sfx?("land"); var n: [String] = [], g = k.got; while g > 0 { n.insert(Game.trickNames[min(4,g & 7)],at: 0); g >>= 3 }; addPoints(Float(Int(60+jumpAir*140))+k.pts,n.isEmpty ? "SKOK" : n.joined(separator: " + ")) }; k.trick = 0; k.tt = 0; k.got = 0; k.pts = 0 }
    func step(_ k: inout Skater, _ i0: Input, _ dt: Float, player: Bool, boost: Float = 1) {
        // kółka: szybkość obrotu rośnie z prędkością; przy górnych prędkościach ograniczona, bo inaczej na 60 kl./s wyglądałyby, jakby kręciły się wstecz
        let w0 = k.fall > 0 ? 0 : k.v/0.045; k.rate += (45*(1-exp(-w0/90))-k.rate)*min(1,dt*(k.grounded ? 14 : 0.8)); k.spin = (k.spin+k.rate*dt).truncatingRemainder(dividingBy: 2 * .pi)
        let calm = k.fall <= 0 && k.grounded && k.slide < 0.05 && abs(k.steer) < (k.aeroOn ? 0.75 : 0.40) && k.v > (k.aeroOn ? 19.0 : 20.6); k.aeroT = calm == k.aeroOn ? 0 : k.aeroT+dt; if k.aeroT > (calm ? 0.35 : 0.12) || (!calm && (k.fall > 0 || !k.grounded || k.slide > 0.05)) { k.aeroOn = calm; k.aeroT = 0 }
        k.aero = clamp(k.aero+(k.aeroOn ? dt/0.95 : -dt/0.55),0,1)
        if k.fall > 0 { k.trick = 0; k.tt = 0; k.got = 0; k.pts = 0; k.manOn = false; k.man = 0; k.grabK = 0; k.wob = 0; tumble(&k,dt,player); return }; var i = i0; tricks(&k,&i,dt,player)
        let r = road.at(k.s); k.steer += (i.steer-k.steer)*min(1,dt*9)
        let off = abs(k.d) > 4.9, wantSlide = i.slide && k.v > 7 && k.grounded && abs(k.steer) > 0.15
        if wantSlide && k.slide < 0.05 { k.dir = k.steer > 0 ? 1 : -1 }
        if wantSlide && k.steer*k.dir < -0.3 { k.dir = -k.dir }
        k.slide += ((wantSlide ? 1 : 0)-k.slide)*min(1,dt*(wantSlide ? 7 : 5)); if k.slide < 0.01 { k.slide = 0 }
        let grip = mixf(7.0,16.5,k.slide)*(k.grounded ? 1 : 0.12), om = min(1.7,grip/max(k.v,3))
        k.psi += (k.steer*om + r.k*k.v*(k.grounded ? 0.35 : 1) - r.k*k.v*cos(k.psi)/(1-r.k*k.d))*dt; k.psi -= k.psi*dt*0.55; k.psi = clamp(k.psi,-0.75,0.75)
        // odpychanie nogą: samo rusza przy małej prędkości, a ze strzałką w górę trwa dłużej; ostatni krok zawsze się kończy
        let can = !k.manOn && k.slide < 0.1 && k.grounded && k.crash <= 0 && k.done < 0, again = can && k.v < (i.up ? 9 : 6.5)+(k.kickOn ? 1.5 : 0); if !can { k.kickOn = false } else if again && !k.kickOn && k.push < 0.05 { k.kickOn = true; k.kick = 0 }
        var kickA: Float = 0; if k.kickOn { let was = k.kick; k.kick += dt/0.80; if k.kick >= 1 { k.kick -= 1; if !again { k.kickOn = false; k.kick = 0.999 } }; if k.kick > 0.15 && k.kick < 0.58 { kickA = (i.up ? 8.5 : 6.5)*sin((k.kick-0.15)/0.43 * .pi); if was <= 0.15 && player { sfx?("kick") } } }
        k.push += ((k.kickOn ? 1 : 0)-k.push)*min(1,dt*(k.kickOn ? 10 : 7)); if !k.kickOn && k.push < 0.01 { k.push = 0 }
        k.tuck += ((i.up && k.v >= 9 && !k.kickOn && k.slide < 0.2 ? 1 : 0)-k.tuck)*min(1,dt*5)
        var a: Float = 2.7+(k.kickOn ? kickA : i.up ? 1.9 : 0)+(r.slope-0.031)*26; a -= 0.0073*(1-0.10*k.aero)*k.v*k.v; a -= k.slide*2.4; if off { a -= max(0,(k.v-6))*0.9 }
        if k.grounded { k.v = max(0,k.v+a*boost*dt) } else { k.v = max(0,k.v-0.3*dt) }
        k.s += k.v*cos(k.psi)/(1-r.k*k.d)*dt; k.d += k.v*sin(k.psi)*dt
        if abs(k.d) > 6.15 { let sd: Float = k.d > 0 ? 1 : -1; k.d = 6.15*sd; if k.psi*sd > 0.12 && k.bump <= 0 { k.v *= 0.72; k.bump = 0.6; if player { say("AŁA!"); combo = 1; slidePts = 0; sfx?("bump") } }; k.psi = -sd*abs(k.psi)*0.35 }
        k.bump = max(0,k.bump-dt)
        if k.crash > 0 { k.v = min(k.v,set.diff == 0 ? 10 : 5) }; if i.jump && k.grounded && k.crash <= 0 { k.vy = 5.1; k.air = 0.001; if player { sfx?("jump"); jumpAir = 0; jumpBuf = 0 } }
        if !k.grounded { k.vy -= 10.5*dt; k.air += k.vy*dt; if player { jumpAir += dt }; if k.air <= 0 { k.air = 0; k.vy = 0; k.lean *= 0.5; land(&k,player); if puddle(k.d,k.s) > 0.4 { let e = clamp((k.v-2)/20,0,1.25); splash(k.s,k.d,k.v,Int(10+42*e),0.45+0.75*e); if player { sfx?("splash"); k.dry = 0 } } else { emit(k, road.at(k.s), 10, false) } } }
        k.jumpK += ((k.grounded ? 0 : 1)-k.jumpK)*min(1,dt*10)
        let want = clamp((k.steer*0.42*min(1,k.v/14)*om/0.5) , -0.42, 0.42)*(1-0.35*k.slide)+k.dir*k.slide*0.20; k.lean += (want-k.lean)*min(1,dt*6); k.sway += (-k.steer*0.8-k.sway)*min(1,dt*3)
        if k.grounded { k.gT += dt; k.aT = 0 } else { k.aT += dt; k.gT = 0 }; let w = puddle(k.d,k.s) > 0.4; if k.grounded && k.v > 2.5 { if w { let e = clamp((k.v-2)/20,0,1.25); if player && k.dry > 1.6 && k.v > 8 { sfx?("splash") }; k.dry = 0; if rng.f() < e*1.1+k.slide*0.6 { splash(k.s,k.d,k.v,1+Int(e*4)+(k.slide > 0.25 ? 3 : 0),0.28+0.72*e+0.30*k.slide) } } else { k.dry += dt; if k.slide > 0.25 { emit(k,r,4,false) } } }; k.wasWet = w && k.grounded
    }
    func addPoints(_ p: Float, _ what: String) { let tr = what != "MANUAL" && Game.trickNames.dropFirst().contains { what.hasPrefix($0) }; if !flip { reel.mark(what == "SKOK" || tr ? .jump : what == "ŚLIZG" || what == "MANUAL" ? .slide : .near, tr ? 1.7 : what == "SKOK" ? 0.95 : what == "ŚLIZG" || what == "MANUAL" ? min(1.6,0.4+p/350) : 1.3) }; if comboT > 0 { combo = min(combo+1,5) } else { combo = 1 }; comboT = 3.5; score += p*Float(combo); say("\(what)  +\(Int(p)*combo)") }
    func update(_ dt0: Float) { if let x = show, phase == .finish { if !paused { x.step(self,dt0) }; return }; slowT = max(0,slowT-dt0); shake = max(0,shake-dt0*1.5); let dt = slowT > 0 ? dt0*0.35 : dt0; dts = dt
        if paused { return }; clock += dt; msgT = max(0,msgT-dt); defer { party(dt) }
        for k in sparks.indices { sparks[k].life += dt; sparks[k].v.y -= (sparks[k].c.w > 0.5 ? 9.5 : -0.3)*dt; sparks[k].v *= 1-dt*1.2; sparks[k].p += sparks[k].v*dt }; sparks.removeAll { $0.life > $0.max }
        switch phase {
        case .menu: traffic.update(self,dt); var a = own(me,0,dt), b = own(rival,1,dt); let c = clock; a.up = me.v < 13 || (sin(c*0.31) > 0.25 && me.v < 17); b.up = rival.v < 13 || (sin(c*0.23+2) > 0.35 && rival.v < 18); let ahead = rival.s-me.s; if ahead < 9 { b.up = true; a.up = me.v < 10; if ahead < 6 { b.slide = false } }; let gap = 10+5*sin(c*0.17+0.6)-(rival.s-me.s); step(&me,a,dt,player:false,boost:0.5); step(&rival,b,dt,player:false,boost:0.5+clamp(gap*0.06,-0.35,0.60)); if me.s > min(road.finish-100,road.total-700) { me.s = road.s0+330; rival.s = me.s+15 }
        case .count: let c = Int(ceil(count)); count -= dt; if Int(ceil(count)) != c { sfx?(count > 0 ? "beep" : "go") }; if count <= 0 { phase = .race; say("START!"); input.jump = false; side.input.jump = false; side.msg = msg; side.msgT = msgT }
        case .race where two, .finish where two: duoTick(dt); film(dt)
        case .race, .finish:
            if input.jump { jumpBuf = 0.18 }; var i = input; i.jump = jumpBuf > 0; jumpBuf = max(0,jumpBuf-dt); if auto || me.done >= 0 { i = demo ? own(me,0,dt) : ai(me,1,lane: 0.4); if me.done >= 0 { i.up = false } }; input.jump = false
            if phase == .race { if let q = stream { q.tick(self) }; if endless && me.fall <= 0 && me.crash <= 0 { life = min(100,life+[1.2,1.0,0.8][set.diff]*dt) }; time += dt; comboT = max(0,comboT-dt); if comboT == 0 { combo = 1 } }
            traffic.update(self,dt); step(&me,i,dt,player:true); collide(&me,me.done < 0); collide(&rival,false); let gap = rival.s-me.s
            let ri = demo ? own(rival,1,dt) : ai(rival,1.0,lane: -0.5); step(&rival,ri,dt,player:false,boost: clamp([0.89,1.0,1.06][set.diff]-gap*0.0042,[0.68,0.80,0.90][set.diff],[0.98,1.12,1.22][set.diff]))
            if abs(gap) < 1.1 && abs(me.d-rival.d) < 0.62 && me.air < 0.7 { let q: Float = me.d > rival.d ? 1 : -1; me.d += q*dt*2.2; rival.d -= q*dt*2.2 }
            if phase == .race { if me.slide > 0.35 { slidePts += dt*me.v*9*me.slide } else if slidePts > 0 { if slidePts > 40 { addPoints(slidePts.rounded(),"ŚLIZG") }; slidePts = 0 } }
            if out && phase == .race && me.fall >= 1.9 { me.done = time; won = false; phase = .finish; if endless { endRun() } }
            if rival.done < 0 && rival.s >= road.finish { rival.done = time }
            if me.done < 0 && me.s >= road.finish { me.done = time; phase = .finish; won = rival.done < 0; if won { score += 1000 }; sfx?("go")
                if !auto { place = Board5.add(Rec(t: time, s: Int(score), hero: set.hero, date: Date().timeIntervalSince1970),set.key); if best == 0 || time < best { best = time; record = true; UserDefaults.standard.set(best,forKey:"best-\(set.key)") }; if Int(score) > bestScore { bestScore = Int(score); UserDefaults.standard.set(bestScore,forKey:"score-\(set.key)") } } }
            if me.done >= 0 { me.v = min(me.v,max(5,me.v-dt*3)); if me.s > road.total-90 { me.v = 0 } }; if rival.s > road.total-80 { rival.v = 0 }
            film(dt)
        }
    }
    func film(_ dt: Float) { if phase == .race || finW < 2.6 { if phase == .finish && reel.end < 0 { reel.end = reel.t }; reel.rec(self,dt) }; if phase == .finish { finW += dt; if finW > (two ? 7.0 : 5.6) && !shown { startShow() } } }
    static func crown(_ d: Float) -> Float { let a = abs(d); return a < 2.2 ? mixf(0.03,0.02,a/2.2) : a < 4.4 ? mixf(0.02,0,(a-2.2)/2.2) : a < 5.2 ? mixf(0,-0.02,(a-4.4)/0.8) : mixf(-0.02,-0.14,(a-5.2)/1.8) }
    var headAt: [V3] { get { Game.heads } set { Game.heads = newValue } }; nonisolated(unsafe) static var heads: [V3] = [V3(0,1.45,0),V3(0,1.45,0)]
    func pose(_ k: Skater, _ who: Int, _ dt: Float) -> RiderOut { let tint = Float(who), av = [self.av[heroes[self.who(who)].model]][0]
        let r = road.at(k.s), c = cos(k.psi), s = sin(k.psi), f = r.f*c+r.r*s, rt = r.r*c-r.f*s, p = r.p+r.r*k.d+r.u*(Game.crown(k.d)+k.air); let root = M4(V4(rt,0),V4(r.u,0),V4(-f,0),V4(p,1))
        var q = Pose.mix(.cruise,.tucked,k.tuck*0.80); let pb = k.push*k.push*(3-2*k.push); var ex = Extra(); if (phase == .menu || demo) && !Game.same { let c = clock, z = who == 0, w = smooth(-0.2,0.7,z ? sin(c*0.37+0.5) : sin(c*0.29+3.4)); q = .mix(q,.tucked,w*0.55*(1-k.tuck)); q.chest.x += (z ? 0.05 : 0.07)*sin(c*(z ? 0.8 : 1.3)); let a = sin(c*(z ? 1.1 : 0.7)+(z ? 0 : 2)), b = sin(c*(z ? 0.6 : 1.5)+1); q.l[0] += 0.16*a; q.r[0] += 0.16*b }; q = .mix(q,.push,pb); if pb > 0 { ex.d.add(.stroke(k.kick),pb); ex.nod = -0.05*pb }; let cv = clamp(k.steer,-1,1)*(1-k.slide)*min(1,k.v/10); q.chest.x += cv*0.09; q.pel.x += cv*0.05; q.pel.y -= abs(cv)*0.08; q.l[0] += cv*0.30; q.r[0] -= cv*0.30
        let e0 = k.aero, sm: (Float) -> Float = { let x = clamp($0,0,1); return x*x*(3-2*x) }, bq = sm(e0*1.25), al = q.l+(Pose.aero.l-q.l)*sm(e0*1.3-0.12), ar = q.r+(Pose.aero.r-q.r)*sm(e0*1.3-0.30); q = .mix(q,.aero,bq)   // najpierw pochyla się tułów, potem ręce: w dół wzdłuż bioder i do tyłu
        q.l = al; q.r = ar; q = .mix(q,.slide(k.dir),k.slide); q = .mix(q,.jump,k.jumpK); if k.grabK > 0 { q = .mix(q,.grab,k.grabK) }; if k.man > 0 { q = .mix(q,.manual,k.man); let m = k.man*(0.35+0.9*smooth(1.2,3.2,k.manT)), c = clock; ex.d.l += arm(0.22*m*sin(c*5.1),0.14*m*sin(c*3.7),0,0,0); ex.d.r += arm(0.22*m*sin(c*5.1+2.6),0.14*m*sin(c*4.1+1),0,0,0); ex.d.chest.x += 0.05*m*sin(c*4.3) }
        if k.trick > 0 && k.trick < 4 { let e = clamp(k.tt/Game.trickLen[k.trick],0,1), a = 2 * .pi*smooth(0,1,e); if k.trick != 2 { ex.yaw = a }; if k.trick != 1 { ex.roll = a }; ex.feet = 0.23*sin(e * .pi) }; ex.man = k.man*(0.32+0.03*sin(clock*6.3)); ex.tweak = 0.34*k.grabK; if k.joy > 0 && k.fall <= 0 { let j = k.joy*k.joy*(3-2*k.joy), b = Pose.beat(k.joyT); q = .mix(q,.win(k.joyT),j); ex.d.add(b.d,j); ex.nod += b.nod*j; ex.fist = b.fist*j; ex.lift = b.lift*j } else if k.joy < 0 && k.fall <= 0 { let j = k.joy*k.joy*(3+2*k.joy); q = .mix(q,.sad,j); ex.nod -= 0.34*j; ex.d.hy += 0.20*sin(k.joyT*2.6)*j }; if k.grounded && k.gT < 0.5 && k.fall <= 0 { let c = sin(k.gT/0.5 * .pi)*(1-k.gT); q.pel.y -= 0.15*c; q.l += arm(0.30*c,0.10*c,0.25*c,0,0); q.r += arm(0.26*c,0.05*c,0.25*c,0,0) }; let by = k.dir*k.slide*0.98+k.steer*0.10*(1-k.slide)
        if k.fall > 0 { q = .mix(.sprawl,.tucked,smooth(1.4,1.6,k.fall)*(1-smooth(2.6,3.0,k.fall))); q.pel.y -= 0.24*smooth(1.4,1.6,k.fall)*(1-smooth(2.25,2.8,k.fall)); if k.fall > 2.6 { q = .mix(q,.cruise,smooth(2.6,3.05,k.fall)) } }; if let n = Game.poseT { q = n == "aero" ? .aero : n == "tucked" ? .tucked : n == "jump" ? .jump : n == "cheer" ? .cheer : n == "sprawl" ? .sprawl : n == "slideR" ? .slide(1) : n == "slideL" ? .slide(-1) : n.hasPrefix("p") ? .push : n.hasPrefix("w") ? .win(Float(n.dropFirst())!) : n == "sad" ? .sad : .cruise; if n.hasPrefix("p") { ex.d = .stroke(Float(n.dropFirst())!) } else if n.hasPrefix("w") { ex = Pose.beat(Float(n.dropFirst())!) } else if n == "sad" { ex.nod = -0.34 } }; let tp = Game.poseT.flatMap { $0.hasPrefix("p") ? Float($0.dropFirst()) : nil }; let dp = drop(k,who,root,dt), o = riderBones(av,hairs[who],dt,q,boardYaw:Game.poseT == "slideR" ? 0.98 : Game.poseT == "slideL" ? -0.98 : by,footLift:k.jumpK*0.05+k.grabK*0.31,roll:-k.lean,wind:k.v/17,sway:k.sway,t:clock+tint*3,push:tp == nil ? 1-(1-k.push)*(1-k.push) : 1,kick:tp ?? k.kick,fall:min(1,max(k.crash*1.4,k.wob*0.85,k.manOn ? 0.5*smooth(2.1,3.2,k.manT) : 0)),root:root,ex:ex,drop:dp); let z = dp.map { fallen(k,o,root,$0) } ?? o; if let h = av.hum["head"] { let w = z.bones[h]*V4(av.pos[h],1); headAt[who] = V3(w.x,w.y,w.z)-p }; if edit != nil && who == 0 { for (n,a) in Edit.anchors(av).enumerated() { let w = z.bones[a.0]*V4(a.1,1); edit!.at[n] = V3(w.x,w.y,w.z) } }; return z }
    // mina zależy od tego, co się dzieje: x mrugnięcie, y uśmiech, z śmiech, w zaskoczenie
    func mood(_ k: Skater, _ who: Int) -> V4 { let T = clock+Float(who)*1.7, c = floor(T/2.9), h = abs(sin(c*12.9898+Float(who)*7)*43758.5).truncatingRemainder(dividingBy: 1), u = T-c*2.9-h*2.2, bl = max(0,1-abs(u-0.09)/0.09), scare = max(smooth(0,0.12,k.fall)*(1-smooth(2.2,3.0,k.fall)),min(1,k.crash*1.4)); let joy = max(smooth(0.12,0.45,k.air)*0.85,max(0,k.joy))*(1-scare), fun = (phase == .menu ? 0.75 : 0.30+0.35*smooth(17,26,k.v))*(1-joy)*(1-scare)*(1-max(0,-k.joy)); return V4(bl*bl*(3-2*bl)*(1-joy)*(1-scare*0.8),fun,joy,scare) }
}

// MARK: dźwięk syntezowany
final class Sound {
    let eng = AVAudioEngine(), music = AVAudioPlayerNode(), fx = (0..<6).map { _ in AVAudioPlayerNode() }; var nx = 0; var speed: Float = 0, slide: Float = 0, wet: Float = 0, air: Float = 0, on: Float = 0, rain: Float = 0; let sr = 44100.0; let fmt: AVAudioFormat; var musicOn = true
    init() {
        fmt = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        var l1: Float = 0, l2: Float = 0, l3: Float = 0, l4: Float = 0, b1: Float = 0, l5: Float = 0, l6: Float = 0, l7: Float = 0, l8: Float = 0, ra: Float = 0, seed: UInt32 = 77, sp: Float = 0, sl: Float = 0, we: Float = 0, vol: Float = 0, ph: Float = 0
        let src = AVAudioSourceNode(format: fmt) { [unowned self] _,_,n,abl in let bl = UnsafeMutableAudioBufferListPointer(abl)
            for i in 0..<Int(n) { sp += (speed-sp)*0.0003; sl += (slide-sl)*0.0008; we += (wet-we)*0.00012; vol += ((air > 0 ? 0.25 : 1)*on-vol)*0.002
                seed = seed &* 1664525 &+ 1013904223; let w = Float(Int32(bitPattern: seed))/2147483648
                l1 += (w-l1)*(0.02+0.05*sp); l2 += (l1-l2)*0.09; b1 += (w-b1)*0.004                 // turkot kółek
                l3 += (w-l3)*(0.10+0.20*sp); l4 += (l3-l4)*0.10; let wind = (l3-l4)*sp*sp*0.10
                ph += (0.012+0.030*sp); if ph > 6.283 { ph -= 6.283 }; let rumble = (l2*1.5+b1*2+sin(ph)*0.03)*sp*0.55*vol; let sc = (w-l1)*sl*mixf(0.055,0.11,we)*vol
                l5 += (w-l5)*0.35; l6 += (l5-l6)*0.05; l7 += (w-l7)*0.50; l8 += (l7-l8)*0.10; ra += (rain*on-ra)*0.00004; let o = rumble+wind*on+(l7-l8)*ra*0.040+sc+(l5-l6)*we*sp*0.040*vol; for b in bl { b.mData!.assumingMemoryBound(to: Float.self)[i] = o } }; return noErr }
        for n in [src,music]+fx as [AVAudioNode] { eng.attach(n); eng.connect(n,to:eng.mainMixerNode,format:fmt) }
        music.volume = 0.32; try? eng.start(); fx.forEach { $0.play() }; let b = song(); music.scheduleBuffer(b,at:nil,options:.loops) }
    func setMusic(_ p: Bool) { if p && musicOn { if !music.isPlaying { music.play() } } else { music.pause() } }
    func buf(_ t: Double, _ f: (Float) -> (Float,Float)) -> AVAudioPCMBuffer { let n = Int(t*sr), b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: UInt32(n))!; b.frameLength = UInt32(n); for i in 0..<n { let (l,r) = f(Float(i)/44100); b.floatChannelData![0][i] = l; b.floatChannelData![1][i] = r }; return b }
    func play(_ k: String) { var r = RNG(UInt64(k.count+9)); let b: AVAudioPCMBuffer
        switch k { case "beep": b = buf(0.25) { t in let x = sin(t*6.283*523)*exp(-t*14)*0.3; return (x,x) }
        case "go": b = buf(0.7) { t in let x = (sin(t*6.283*784)+sin(t*6.283*1047)+sin(t*6.283*1319))*exp(-t*5)*0.12; return (x,x) }
        case "jump": b = buf(0.14) { t in let x = (r.f()-0.5)*exp(-t*45)*0.7+sin(t*6.283*170)*exp(-t*35)*0.4; return (x,x) }
        case "land": b = buf(0.25) { t in let x = sin(t*6.283*(95-t*120))*exp(-t*20)*0.7+(r.f()-0.5)*exp(-t*40)*0.5; return (x,x) }
        case "trick": var lp: Float = 0, hp: Float = 0; b = buf(0.30) { t in let n = r.f()-0.5; lp += (n-lp)*(0.12+0.5*sin(min(1,t/0.26) * .pi)); hp += (lp-hp)*0.06; let x = (lp-hp)*sin(min(1,t/0.30) * .pi)*0.62+sin(t*6.283*640)*exp(-t*90)*0.22; return (x,x) }
        case "kick": var lp: Float = 0; b = buf(0.22) { t in let n = r.f()-0.5; lp += (n-lp)*0.30; let x = lp*min(1,t*60)*exp(-t*17)*0.55; return (x,x) }
        case "splash": var lp: Float = 0; b = buf(0.6) { t in let n = r.f()-0.5; lp += (n-lp)*(0.42-t*0.5); let x = lp*min(1,t*22)*exp(-t*6.5)*0.42; return (x*0.9,x) }
        case "cone": b = buf(0.18) { t in let x = sin(t*6.283*(320-t*700))*exp(-t*30)*0.45+(r.f()-0.5)*exp(-t*50)*0.3; return (x,x) }
        case "honk": b = buf(0.55) { t in let e = min(1,t*60)*min(1,(0.55-t)*20), x = (sin(t*6.283*392)+0.8*sin(t*6.283*494)+0.4*sin(t*6.283*784))*0.10*e; return (x*0.7,x) }
        case "skid": b = buf(0.9) { t in let x = (sin(t*6.283*(900-t*220))+sin(t*6.283*(1340-t*300))*0.6)*(0.7+0.3*sin(t*190))*min(1,t*30)*exp(-t*3.2)*0.10+(r.f()-0.5)*exp(-t*5)*0.12; return (x,x*0.8) }
        case "crash": b = buf(0.7) { t in let x = (r.f()-0.5)*exp(-t*9)*0.9+sin(t*6.283*(90-t*60))*exp(-t*8)*0.7; return (x,x) }
        default: b = buf(0.4) { t in let x = sin(t*6.283*(140-t*160))*exp(-t*11)*0.6+(r.f()-0.5)*exp(-t*16)*0.5; return (x,x) } }
        nx = (nx+1)%fx.count; fx[nx].scheduleBuffer(b,at:nil,options:.interrupts) }   // każdy efekt od razu, bez kolejki
    func song() -> AVAudioPCMBuffer { // 8 taktów, 112 uderzeń, pogodne akordy
        let bpm = 112.0, beat = 60/bpm, n = Int(32*beat*sr); var L = [Float](repeating:0,count:n), R = L
        func note(_ at: Double, _ midi: Float, _ dur: Float, _ vol: Float, _ pan: Float, _ kind: Int) { let f = 440*pow(2,(midi-69)/12)*6.28318/44100, s0 = Int(at*beat*sr), m = Int(dur*44100); var p: Float = 0
            for i in 0..<m { let t = Float(i)/44100; p += f; var x: Float; switch kind { case 0: x = (sin(p)+sin(p*1.004)*0.8+sin(p*2)*0.22)*min(1,t*5)*min(1,(dur-t)*5); case 1: x = (sin(p+sin(p*2)*1.6*exp(-t*9)))*exp(-t*3.6); default: x = (sin(p)+sin(p*2)*0.35+sin(p*3)*0.1)*min(1,t*120)*exp(-t*2.6) }
                let q = (s0+i)%n; L[q] += x*vol*(1-pan); R[q] += x*vol*(1+pan) } }
        let ch: [[Float]] = [[53,57,60,64],[55,59,62,64],[52,55,59,62],[57,60,64,67],[53,57,60,64],[55,59,62,65],[60,64,67,71],[60,64,67,69]], bass: [Float] = [41,43,40,45,41,43,48,48]
        let mel: [Float] = [76,0,79,0,81,79,76,0, 74,0,76,79,0,76,74,0, 71,0,74,0,79,74,71,0, 72,0,76,0,81,0,79,76, 84,0,81,79,0,76,79,0, 74,76,79,0,83,0,79,0, 76,0,79,0,84,0,83,79, 76,0,0,72,74,0,76,0]
        for b in 0..<8 { let t = Double(b)*4; for (k,m) in ch[b].enumerated() { note(t,m,Float(4*beat),0.030,Float(k)*0.3-0.45,0); for q in [1.5,2.5,3.5] { note(t+q,m+12,0.5,0.022,0.4-Float(k)*0.25,1) } }
            for q in [0,0.75,1.5,2.5,3.0] { note(t+q,bass[b]+(q == 2.5 ? 12 : 0),0.42,0.14,0,2) }; for q in 0..<8 { let m = mel[b*8+q]; if m > 0 { note(t+Double(q)*0.5,m,0.8,0.060,0.2,1); note(t+Double(q)*0.5+0.75,m,0.6,0.018,-0.5,1) } } }
        let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: UInt32(n))!; b.frameLength = UInt32(n); for i in 0..<n { b.floatChannelData![0][i] = tanh(L[i]*1.3); b.floatChannelData![1][i] = tanh(R[i]*1.3) }; return b }
}
