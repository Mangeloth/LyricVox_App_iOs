import UIKit

/// Introducción completa: torbellino de brasas → destello y onda → LYRICVOX con la etiqueta APP →
/// la firma Mike's Customs se revela, brilla y suelta una estrella. Un toque la salta.
final class IntroFx: UIView {
    private struct P { let arm: Int; let r: CGFloat; let a: CGFloat; let w: CGFloat; let col: UIColor }
    private var parts = [P]()
    private var link: CADisplayLink?
    private var t0 = CACurrentMediaTime()
    private let total: Double = 6900
    private var finished = false
    var onDone: (() -> Void)?
    private var skip: CGFloat = 0
    private var speed: CGFloat = 1
    /// Tiempo de la coreografía en ms. La versión corta arranca en el destello y corre más rápido.
    private var tNow: CGFloat { return skip + CGFloat((CACurrentMediaTime() - t0) * 1000) * speed }
    convenience init(frame: CGRect, skip: CGFloat, speed: CGFloat) { self.init(frame: frame); self.skip = skip; self.speed = speed }
    private let logo = UIImage(named: "LogoLyricVox")
    private let sig = UIImage(named: "LogoMikes")

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.black
        isOpaque = true
        var s: UInt64 = 7
        func rnd() -> CGFloat { s = (s * 16807) % 2147483647; return CGFloat(s) / 2147483647 }
        let n = max(220, min(420, Int(UIScreen.main.bounds.width * UIScreen.main.bounds.height / 1500)))
        for i in 0..<n {
            let k = rnd()
            let hue: CGFloat = k < 0.1 ? 340 + rnd() * 18 : (k < 0.82 ? 6 + rnd() * 34 : 40 + rnd() * 14)
            let wh = rnd() < 0.1
            let l = wh ? 0.86 : 0.52 + rnd() * 0.14
            let col = UIColor(hue: (hue.truncatingRemainder(dividingBy: 360)) / 360, saturation: wh ? 0.4 : 1, brightness: wh ? 1 : min(1, l + 0.45), alpha: 1)
            parts.append(P(arm: i % 5, r: pow(rnd(), 0.62), a: (rnd() - 0.5) * 0.5, w: 0.7 + rnd() * 1.6, col: col))
        }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            t0 = CACurrentMediaTime()
            link = CADisplayLink(target: self, selector: #selector(step))
            link?.add(to: .main, forMode: .common)
        } else { link?.invalidate(); link = nil }
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { finish() }

    private func finish() {
        if finished { return }
        finished = true
        link?.invalidate(); link = nil
        UIView.animate(withDuration: 0.2, animations: { self.alpha = 0 }, completion: { _ in self.removeFromSuperview(); self.onDone?() })
    }
    @objc private func step() {
        if Double(tNow) >= total { finish(); return }
        setNeedsDisplay()
    }

    private func cl(_ v: CGFloat, _ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat { return v < a ? a : (v > b ? b : v) }
    private func sm(_ v0: CGFloat) -> CGFloat { let v = cl(v0); return v * v * (3 - 2 * v) }
    private func eo(_ v: CGFloat) -> CGFloat { return 1 - pow(1 - cl(v), 3) }
    private func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) -> CGColor { return UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: max(0, min(1, a))).cgColor }

    private func radial(_ cg: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ cols: [CGColor], _ locs: [CGFloat]) {
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: locs) else { return }
        cg.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: max(1, r), options: [])
    }

    /// Destello de cuatro puntas con brillo suave, rayo horizontal y rotación lenta. s = largo de los brazos.
    private func sparkle(_ cg: CGContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ a: CGFloat, _ rot: CGFloat) {
        if a <= 0.01 || s < 1 { return }
        cg.saveGState()
        cg.setBlendMode(.plusLighter)
        radial(cg, x, y, s * 1.8, [rgba(255, 238, 196, a * 0.5), rgba(255, 160, 60, a * 0.16), rgba(255, 60, 0, 0)], [0, 0.35, 1])
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgba(255, 246, 225, 0), rgba(255, 246, 225, a * 0.75), rgba(255, 246, 225, 0)] as CFArray, locations: [0, 0.5, 1]) {
            cg.saveGState()
            cg.clip(to: CGRect(x: x - s * 3.4, y: y - 0.8, width: s * 6.8, height: 1.6))
            cg.drawLinearGradient(g, start: CGPoint(x: x - s * 3.4, y: y), end: CGPoint(x: x + s * 3.4, y: y), options: [])
            cg.restoreGState()
        }
        cg.setBlendMode(.normal)
        cg.setFillColor(rgba(255, 251, 238, a))
        let layers: [(CGFloat, CGFloat)] = [(0, 1), (45, 0.5)]
        for (k, sc) in layers {
            cg.saveGState()
            cg.translateBy(x: x, y: y); cg.rotate(by: (rot + k) * CGFloat.pi / 180)
            let rr: [CGFloat] = [s * sc, s * 0.8 * sc, s * sc, s * 0.8 * sc]
            let path = CGMutablePath()
            for i in 0..<4 {
                let a0 = CGFloat(i) * CGFloat.pi / 2, a1 = CGFloat(i + 1) * CGFloat.pi / 2, am = a0 + CGFloat.pi / 4
                if i == 0 { path.move(to: CGPoint(x: cos(a0) * rr[0], y: sin(a0) * rr[0])) }
                path.addQuadCurve(to: CGPoint(x: cos(a1) * rr[(i + 1) % 4], y: sin(a1) * rr[(i + 1) % 4]), control: CGPoint(x: -cos(am) * s * 0.1 * sc, y: -sin(am) * s * 0.1 * sc))
            }
            path.closeSubpath()
            cg.addPath(path); cg.fillPath()
            cg.restoreGState()
        }
        cg.restoreGState()
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let t = tNow
        cg.interpolationQuality = .high
        let W = bounds.width, H = bounds.height, cx = W / 2, cy = H / 2
        let R = H * 0.64, VT: CGFloat = 2000
        cg.setFillColor(UIColor.black.cgColor); cg.fill(bounds)
        cg.setBlendMode(.plusLighter)
        if t < 2900 {
            let u = cl(t / VT), e = sm(u)
            func pos(_ q: P, _ tt: CGFloat) -> CGPoint {
                let uu = cl(tt / VT), ee = sm(uu)
                let rad = q.r * R * (1 - 0.985 * pow(ee, 1.15))
                let ang = q.a + CGFloat(q.arm) * CGFloat.pi * 2 / 5 + 2.2 * log(1 + q.r * 4) * (1 - uu * 0.3) + 15 * pow(uu, 1.7) * (0.6 + 0.4 * (1 - q.r))
                return CGPoint(x: cx + cos(ang) * rad * 1.12, y: cy + sin(ang) * rad)
            }
            let cols: [(CGFloat, CGFloat, CGFloat)] = [(255, 90, 0), (255, 190, 30), (230, 20, 70)]
            for i in 0..<3 {
                let an = t * 0.0021 * (1 + CGFloat(i) * 0.3) + CGFloat(i) * 2.1, rd = (1 - e) * R * 0.5
                let bx = cx + cos(an) * rd, by = cy + sin(an) * rd, rr = R * 0.55 * (1 - 0.55 * e)
                let al = 0.2 * min(1, t / 400) * (1 - sm((t - 1900) / 600))
                let c = cols[i]
                radial(cg, bx, by, rr, [rgba(c.0, c.1, c.2, al), rgba(0, 0, 0, 0)], [0, 1])
            }
            if t < 2300 {
                cg.setLineCap(.round)
                let fa = cl(t / 300) * (1 - sm((u - 0.9) / 0.1))
                if fa > 0.01 {
                    for q in parts {
                        let path = CGMutablePath()
                        var o = pos(q, t - 150)
                        path.move(to: o)
                        for k in stride(from: 6, through: 0, by: -1) {
                            let n = pos(q, t - CGFloat(k) * 22)
                            path.addQuadCurve(to: CGPoint(x: (o.x + n.x) / 2, y: (o.y + n.y) / 2), control: o)
                            o = n
                        }
                        path.addLine(to: o)
                        cg.addPath(path); cg.setStrokeColor(q.col.withAlphaComponent(fa * 0.22).cgColor); cg.setLineWidth(q.w * 3.4); cg.strokePath()
                        cg.addPath(path); cg.setStrokeColor(q.col.withAlphaComponent(fa * 0.85).cgColor); cg.setLineWidth(q.w * 1.1); cg.strokePath()
                        let h = pos(q, t)
                        cg.setFillColor(rgba(255, 244, 220, fa))
                        cg.fillEllipse(in: CGRect(x: h.x - q.w * 0.9, y: h.y - q.w * 0.9, width: q.w * 1.8, height: q.w * 1.8))
                    }
                }
            }
            let cr = H * (0.035 + 0.2 * pow(u, 3))
            radial(cg, cx, cy, cr * 2.4, [rgba(255, 246, 220, 0.35 + 0.65 * u), rgba(255, 140, 20, 0.25 + 0.4 * u), rgba(255, 60, 0, 0)], [0, 0.35, 1])
        }
        // onda de choque
        let fr = (t - 1950) / 800
        if fr > 0 && fr < 1 {
            cg.setStrokeColor(rgba(255, 200, 120, (1 - fr) * 0.9)); cg.setLineWidth(9 * (1 - fr) + 1)
            var rr = fr * hypot(cx, cy) * 1.1
            cg.strokeEllipse(in: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2))
            cg.setStrokeColor(rgba(255, 90, 20, (1 - fr) * 0.6)); cg.setLineWidth(20 * (1 - fr) + 1)
            rr = fr * hypot(cx, cy) * 0.8
            cg.strokeEllipse(in: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2))
        }
        // aura de marca
        let au = 0.2 * sm((t - 2200) / 500) * (1 - sm((t - 3800) / 1600))
        if au > 0.005 { radial(cg, cx, cy, H * 0.7, [rgba(255, 110, 20, au), rgba(255, 60, 0, 0)], [0, 1]) }
        let bl = 0.42 * sm((t - 2250) / 450) * (1 - sm((t - 3000) / 1500))
        if bl > 0.005 {
            let lw0 = min(W - 60, 270), by = cy - 40
            radial(cg, cx, by, lw0 * 0.85, [rgba(255, 150, 50, bl), rgba(255, 90, 10, bl * 0.3), rgba(255, 60, 0, 0)], [0, 0.45, 1])
        }
        cg.setBlendMode(.normal)
        // nombre + etiqueta APP
        let tw = eo((t - 2250) / 750)
        if tw > 0 {
            let lw = min(W - 60, 270), lh = lw * 720 / 4846
            let ly = cy - 40
            let sc = 1.3 - 0.3 * tw
            cg.saveGState()
            cg.translateBy(x: cx, y: ly); cg.scaleBy(x: sc, y: sc)
            let lx0 = -lw / 2, ly0 = -lh / 2
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
            logo?.draw(in: CGRect(x: lx0, y: ly0, width: lw, height: lh), blendMode: .normal, alpha: tw)
            let su = (t - 3050) / 900
            if su > 0 && su < 1 {
                let bx = lx0 + lw * (-0.2 + 1.4 * sm(su))
                cg.saveGState()
                cg.setBlendMode(.sourceAtop)
                cg.clip(to: CGRect(x: lx0 - 6, y: ly0 - 6, width: lw + 12, height: lh + 12))
                if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgba(255, 244, 225, 0), rgba(255, 244, 225, 0.84), rgba(255, 244, 225, 0)] as CFArray, locations: [0, 0.5, 1]) {
                    cg.drawLinearGradient(g, start: CGPoint(x: bx - lw * 0.09, y: ly0), end: CGPoint(x: bx + lw * 0.09, y: ly0 + lh * 0.3), options: [])
                }
                cg.restoreGState()
            }
            cg.endTransparencyLayer()
            cg.restoreGState()
            let pill = CGRect(x: cx - 27, y: cy + 4 - 11, width: 54, height: 22)
            var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
            Theme.acc.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
            cg.setFillColor(UIColor(red: ar, green: ag, blue: ab, alpha: tw).cgColor)
            cg.addPath(UIBezierPath(roundedRect: pill, cornerRadius: 10).cgPath); cg.fillPath()
            let attrs: [NSAttributedString.Key: Any] = [.font: Theme.title(14, "Bold"), .foregroundColor: UIColor.black.withAlphaComponent(tw)]
            let sz = ("APP" as NSString).size(withAttributes: attrs)
            ("APP" as NSString).draw(at: CGPoint(x: pill.midX - sz.width / 2, y: pill.midY - sz.height / 2), withAttributes: attrs)
        }
        // firma Mike's Customs: se escribe con borde suave y una luz que la acompaña, brilla y suelta una estrella
        if let sg = sig, t >= 3000 {
            let sw: CGFloat = 150, sh = sw * sg.size.height / sg.size.width
            let dst = CGRect(x: cx - sw / 2, y: cy + 90 - sh / 2, width: sw, height: sh)
            let pp = cl((t - 3000) / 1300)
            let sp = (t - 4350) / 1250
            let ex = dst.minX + sw * 1.16 * sm(pp) - sw * 0.08
            let box = dst.insetBy(dx: -8, dy: -8)
            cg.saveGState()
            cg.interpolationQuality = .high
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
            sg.draw(in: dst)
            if pp < 1, let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgba(255, 255, 255, 1), rgba(255, 255, 255, 0)] as CFArray, locations: [0, 1]) {
                cg.saveGState()
                cg.setBlendMode(.destinationIn)
                cg.clip(to: box)
                cg.drawLinearGradient(g, start: CGPoint(x: ex - sw * 0.09, y: 0), end: CGPoint(x: ex, y: 0), options: [.drawsAfterEndLocation])
                cg.restoreGState()
            }
            if sp > 0 && sp < 1 {
                let bx = dst.minX + sw * (-0.15 + 1.3 * sm(sp))
                cg.saveGState()
                cg.setBlendMode(.sourceAtop)
                if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgba(255, 250, 235, 0), rgba(255, 250, 235, 0.92), rgba(255, 250, 235, 0)] as CFArray, locations: [0, 0.5, 1]) {
                    cg.clip(to: dst)
                    cg.drawLinearGradient(g, start: CGPoint(x: bx - sw * 0.12, y: 0), end: CGPoint(x: bx + sw * 0.12, y: 0), options: [])
                }
                cg.restoreGState()
            }
            cg.endTransparencyLayer()
            cg.restoreGState()
            // luz de la «pluma» mientras se escribe
            if pp > 0.01 && pp < 0.99 {
                let g = max(0, sin(CGFloat.pi * pp))
                cg.saveGState()
                cg.setBlendMode(.plusLighter)
                radial(cg, ex - sw * 0.04, dst.midY, sh * 0.6, [rgba(255, 214, 150, g * 0.55), rgba(255, 120, 30, g * 0.15), rgba(255, 60, 0, 0)], [0, 0.4, 1])
                cg.restoreGState()
            }
            // destellos pequeños sobre las letras
            let tws: [(CGFloat, CGFloat, CGFloat)] = [(0.2, 0.3, 4500), (0.58, 0.68, 4850), (0.9, 0.22, 5200)]
            for (fx, fy, st) in tws {
                let u = (t - st) / 650
                if u > 0 && u < 1 { let b = sin(CGFloat.pi * u); sparkle(cg, dst.minX + sw * fx, dst.minY + sh * fy, 3 + 6 * b, b, u * 50) }
            }
            // la estrella final
            let sr = (t - 5150) / 1000
            if sr > 0 && sr < 1 {
                let b = sin(CGFloat.pi * pow(sr, 0.8))
                sparkle(cg, dst.maxX - sw * 0.08, dst.minY + sh * 0.35, 9 + 24 * b, b, sr * 70)
            }
        }
        // destello blanco
        let ff = (t - 1850) / 700
        if ff > 0 && ff < 1 { cg.setFillColor(rgba(255, 255, 255, sin(CGFloat.pi * pow(ff, 0.7)) * 0.85)); cg.fill(bounds) }
        // salida
        let out = sm((t - (CGFloat(total) - 450)) / 450)
        if out > 0 { cg.setFillColor(rgba(0, 0, 0, out)); cg.fill(bounds) }
    }
}
