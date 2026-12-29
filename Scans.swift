import Metal
import simd
import Foundation
import ImageIO

// MARK: skany skał i roślin (Poly Haven, CC0), przerobione przez tools/skany.py
struct Scan { var kind: Int; var near: Mesh; var far: Mesh }     // 0 głaz, 1 kamienie, 2 paproć, 3 krzew, 4 niska roślina, 5 pień
enum Scans {
    static let dir = heroFile("skany"), all: [Scan] = load()
    static func load() -> [Scan] { guard let q = dir, let d = FileManager.default.contents(atPath: q+"/skany.bin"), d.count > 4 else { return [] }; var o = 0
        func u() -> Int { let x = d.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset: o, as: UInt32.self)) }; o += 4; return x }
        func arr<T>(_ n: Int, _ z: T) -> [T] { let s = n*MemoryLayout<T>.stride, a = [T](unsafeUninitializedCapacity: n) { b,c in d.withUnsafeBytes { _ = memcpy(b.baseAddress!,$0.baseAddress!+o,s) }; c = n }; o += s; return a }
        return (0..<u()).map { _ in let kind = u(); var m = [Mesh(),Mesh()]; for l in 0..<2 { let nv = u(), ni = u(); m[l].v = arr(nv,Vtx(.zero,.zero,.zero)); m[l].i = arr(ni,UInt32(0)) }; return Scan(kind: kind,near: m[0],far: m[1]) } }
    // jedna tekstura 4×2 kafle po 512 punktów
    static func texture(_ dev: MTLDevice, _ q: MTLCommandQueue) -> MTLTexture? { guard let p = dir, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p+"/skany.png") as CFURL,nil), let im = CGImageSourceCreateImageAtIndex(src,0,nil) else { return nil }; let w = im.width, h = im.height; var px = [UInt8](repeating: 255, count: w*h*4)
        guard let c = CGContext(data: &px,width: w,height: h,bitsPerComponent: 8,bytesPerRow: w*4,space: CGColorSpace(name: CGColorSpace.sRGB)!,bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }; c.draw(im,in: CGRect(x: 0,y: 0,width: w,height: h))
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm,width: w,height: h,mipmapped: true); d.mipmapLevelCount = 8; guard let t = dev.makeTexture(descriptor: d) else { return nil }; t.replace(region: MTLRegionMake2D(0,0,w,h),mipmapLevel: 0,withBytes: px,bytesPerRow: w*4); let cb = q.makeCommandBuffer()!, b = cb.makeBlitCommandEncoder()!; b.generateMipmaps(for: t); b.endEncoding(); cb.commit(); return t }
}
extension World {
    // skupiska na poboczu: głaz z kamieniami i paprociami, dalej krzewy i pojedyncze skały
    func scatter() { let S = Scans.all; scans = Array(repeating: [], count: S.count); if S.isEmpty { return }
        let of = (0..<6).map { k in S.indices.filter { S[$0].kind == k } }; if of.contains(where: \.isEmpty) { return }
        var s: Float = inf ? (road.s0/6).rounded(.up)*6 : 8
        while s < road.total { var g = RNG(UInt64(s/6+0.5) &* 104729 &+ 5); let r = road.at(s)
            func put(_ kind: Int, _ d: Float, _ along: Float, _ size: Float, _ sink: Float) { let p = r.p+r.r*d+r.f*along, gd = ground(p.x,p.z), a = abs(d); if a < 6.1 || gd.0 < 1.5 || (a > 9 && gd.1 < 8.5) || road.tunnel(s+along,6) != nil || occupied(p.x,p.z,size*0.4) { return }
                let y = a < 9 ? r.p.y-0.13-max(0,a-7)*0.1+(p.y-r.p.y) : gd.0; let k = of[kind][Int(g.f()*Float(of[kind].count)*0.999)]; scans[k].append(Inst(ps: V4(p.x,y-size*sink,p.z,size), rt: V4(g.f()*6.283,g.r(0.85,1.12),g.f()*6.283,0))) }
            for sd: Float in [-1,1] {
                if g.f() < 0.55 { let d = g.r(6.6,9.6), big = g.r(1.4,3.0); put(0,sd*d,0,big,0.10); for _ in 0..<3 { put(1,sd*(d+g.r(-1.2,0.9)),g.r(-2.4,2.4),g.r(1.0,2.1),0.03) }; for _ in 0..<3 { put(2,sd*(d+g.r(-1.0,1.4)),g.r(-2.2,2.2),g.r(1.1,1.8),0.02) } }
                if g.f() < 0.75 { put(3,sd*g.r(7.2,15),g.r(-3,3),g.r(1.6,3.0),0.03) }
                for _ in 0..<4 { if g.f() < 0.75 { put(g.f() < 0.5 ? 4 : 2,sd*g.r(6.2,8.8),g.r(-3,3),g.r(0.8,1.5),0.02) } }
                if g.f() < 0.16 { put(5,sd*g.r(6.8,10),g.r(-3,3),g.r(1.0,1.6),0.05) }
                if g.f() < 0.40 { put(g.f() < 0.55 ? 0 : 1,sd*g.r(12,34),g.r(-3,3),g.r(2.4,5.5),0.14) } }
            s += 6 } }
}
