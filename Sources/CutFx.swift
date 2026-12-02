import UIKit

/// Configuración del recorte: forma, posición y tamaño por orientación, y el aro que lo rodea
/// (pulso, contador circular seccionado o ambos). Geometría en coordenadas «locales» (teléfono en vertical,
/// borde del recorte arriba): x en % a lo largo del borde; y, w, h en puntos.
struct CutCfg: Codable {
    var mode = 0                          // 0 automático · 1 círculo · 2 gota · 3 isla · 4 renglón · 5 notch
    var x: [Double] = [50, 50]
    var y: [Double] = [14, 14]
    var w: [Double] = [34, 34]
    var h: [Double] = [34, 34]
    var gap = 4                           // separación del aro
    var thick = 3                         // grosor del aro
    var cmode = 1                         // 0 apagado · 1 solo pulso · 2 solo contador · 3 ambos
    var fill = 0                          // 0 se llena 1-2-3-4 · 1 un tiempo a la vez
    var beats = 4                         // tiempos por compás (2…8)
    var inten = 100                       // intensidad 20…100
    var white = false                     // aro blanco (estilo ColorOS) en vez del acento

    init() {}

    private enum CodingKeys: String, CodingKey { case mode, x, y, w, h, gap, thick, cmode, fill, beats, inten, white }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = min(5, max(0, (try c.decodeIfPresent(Int.self, forKey: .mode)) ?? 0))
        func arr(_ k: CodingKeys, _ d: [Double]) -> [Double] { if let a = try? c.decodeIfPresent([Double].self, forKey: k), a.count >= 2 { return a }; return d }
        x = arr(.x, x); y = arr(.y, y); w = arr(.w, w); h = arr(.h, h)
        gap = min(20, max(0, (try c.decodeIfPresent(Int.self, forKey: .gap)) ?? 4))
        thick = min(10, max(1, (try c.decodeIfPresent(Int.self, forKey: .thick)) ?? 3))
        cmode = min(3, max(0, (try c.decodeIfPresent(Int.self, forKey: .cmode)) ?? 1))
        fill = min(1, max(0, (try c.decodeIfPresent(Int.self, forKey: .fill)) ?? 0))
        beats = min(8, max(2, (try c.decodeIfPresent(Int.self, forKey: .beats)) ?? 4))
        inten = min(100, max(20, (try c.decodeIfPresent(Int.self, forKey: .inten)) ?? 100))
        white = (try c.decodeIfPresent(Bool.self, forKey: .white)) ?? false
    }

    var counter: Bool { return cmode == 2 || cmode == 3 }
    var pulse: Bool { return cmode == 1 || cmode == 3 }

    static let names = ["Automático", "Círculo", "Gota", "Isla", "Renglón", "Notch"]
    static let modes = ["Apagado", "Solo pulso", "Solo contador", "Ambos"]
    /// Gota y notch cuelgan del borde; las demás flotan.
    static func attached(_ m: Int) -> Bool { return m == 2 || m == 5 }
    /// Medidas de partida de cada forma.
    static func defaults(_ m: Int) -> (w: Double, h: Double, y: Double) {
        switch m {
        case 1: return (34, 34, 14)
        case 2: return (30, 30, 0)
        case 3: return (96, 30, 10)
        case 4: return (150, 12, 8)
        case 5: return (150, 28, 0)
        default: return (34, 34, 14)
        }
    }
}

/// Contorno muestreado del aro (en coordenadas de pantalla).
final class Outline {
    let pts: [CGPoint]; let cum: [CGFloat]; let len: CGFloat; let closed: Bool
    init(pts: [CGPoint], cum: [CGFloat], closed: Bool) { self.pts = pts; self.cum = cum; self.len = cum.last ?? 0; self.closed = closed }

    private func idx(_ s: CGFloat) -> Int {
        var lo = 0, hi = cum.count - 1
        while lo < hi { let m = (lo + hi) / 2; if cum[m] < s { lo = m + 1 } else { hi = m } }
        return lo
    }
    /// Punto a la distancia s del inicio.
    func at(_ s0: CGFloat) -> CGPoint {
        let s = min(max(s0, 0), len); let i = max(1, idx(s))
        let a = cum[i - 1], b = cum[i]; let t = b > a ? (s - a) / (b - a) : 0
        let p0 = pts[i - 1], p1 = pts[i]
        return CGPoint(x: p0.x + (p1.x - p0.x) * t, y: p0.y + (p1.y - p0.y) * t)
    }
    func path(_ s0: CGFloat, _ s1: CGFloat) -> UIBezierPath {
        let p = UIBezierPath(); p.move(to: at(s0))
        var i = max(1, idx(s0)); if cum[i] <= s0 { i += 1 }
        while i < cum.count && cum[i] < s1 { p.addLine(to: pts[i]); i += 1 }
        p.addLine(to: at(s1))
        return p
    }
}

/// Recorte de pantalla: aproximado a partir de las zonas seguras en automático (iOS no da la forma exacta)
/// o dibujado a mano en el editor (zona virtual si el teléfono no tiene recorte).
enum Cutout {
    /// Rotación del teléfono: 0, 90, 180 o 270 (el borde de la cámara queda arriba, a la izquierda, abajo o a la derecha).
    static func currentRot() -> Int {
        switch UIApplication.shared.statusBarOrientation {
        case .landscapeRight: return 90      // el borde superior del teléfono queda a la izquierda
        case .landscapeLeft: return 270
        case .portraitUpsideDown: return 180
        default: return 0
        }
    }
    static func landscape(_ rot: Int) -> Bool { return rot == 90 || rot == 270 }

    /// Rectángulo del recorte superior que dan las zonas seguras; nil si no hay (iPad, iPhone con botón, horizontal).
    static func rect(in b: CGRect, safe: UIEdgeInsets) -> CGRect? {
        guard b.width < b.height, safe.top >= 40 else { return nil }
        if safe.top >= 54 { return CGRect(x: b.midX - 62.5, y: 11, width: 125, height: 37) }      // isla dinámica
        return CGRect(x: b.midX - 95, y: 0, width: 190, height: min(34, safe.top - 8))               // notch
    }

    // Local (teléfono vertical, borde arriba) ⇄ pantalla actual de ancho W y alto H.
    static func toScreen(_ lx: CGFloat, _ ly: CGFloat, _ rot: Int, _ W: CGFloat, _ H: CGFloat) -> CGPoint {
        let lw = min(W, H)
        switch rot {
        case 90: return CGPoint(x: ly, y: lw - lx)
        case 270: return CGPoint(x: W - ly, y: lx)
        case 180: return CGPoint(x: W - lx, y: H - ly)
        default: return CGPoint(x: lx, y: ly)
        }
    }
    static func toLocal(_ sx: CGFloat, _ sy: CGFloat, _ rot: Int, _ W: CGFloat, _ H: CGFloat) -> CGPoint {
        let lw = min(W, H)
        switch rot {
        case 90: return CGPoint(x: lw - sy, y: sx)
        case 270: return CGPoint(x: sy, y: W - sx)
        case 180: return CGPoint(x: W - sx, y: H - sy)
        default: return CGPoint(x: sx, y: sy)
        }
    }
    private static func box(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }
    static func rectToLocal(_ r: CGRect, _ rot: Int, _ W: CGFloat, _ H: CGFloat) -> CGRect {
        return box(toLocal(r.minX, r.minY, rot, W, H), toLocal(r.maxX, r.maxY, rot, W, H))
    }
    static func rectToScreen(_ r: CGRect, _ rot: Int, _ W: CGFloat, _ H: CGFloat) -> CGRect {
        return box(toScreen(r.minX, r.minY, rot, W, H), toScreen(r.maxX, r.maxY, rot, W, H))
    }

    /// Forma deducida del recuadro del sistema (modo automático).
    static func kindOfSystem(_ local: CGRect) -> Int {
        if local.minY <= 2 { return local.width <= local.height * 1.8 ? 2 : 5 }
        return local.width <= local.height * 1.5 ? 1 : 3
    }
    static func kind(_ cfg: CutCfg, _ local: CGRect) -> Int { return cfg.mode != 0 ? cfg.mode : kindOfSystem(local) }

    /// Recuadro local de una forma manual para la orientación o (0 vertical, 1 horizontal).
    static func manualLocal(_ cfg: CutCfg, _ o: Int, _ lw: CGFloat) -> CGRect {
        let cx = lw * CGFloat(cfg.x[o]) / 100
        let w = CGFloat(cfg.w[o]); let h = CGFloat(cfg.mode == 1 ? cfg.w[o] : cfg.h[o])
        let top: CGFloat = CutCfg.attached(cfg.mode) ? 0 : CGFloat(cfg.y[o])
        return CGRect(x: cx - w / 2, y: top, width: w, height: h)
    }

    /// Recuadro del recorte en pantalla. Automático: el del sistema (sys) con el ajuste manual; manual: la forma dibujada.
    static func resolve(_ cfg: CutCfg, sys: CGRect?, rot: Int, W: CGFloat, H: CGFloat) -> CGRect? {
        if cfg.mode == 0 { return sys?.offsetBy(dx: CGFloat(Prefs.haloDx), dy: CGFloat(Prefs.haloDy)) }
        if W <= 0 || H <= 0 { return nil }
        return rectToScreen(manualLocal(cfg, landscape(rot) ? 1 : 0, min(W, H)), rot, W, H)
    }

    private final class B {
        var v = [CGPoint](); var x: CGFloat = 0; var y: CGFloat = 0; let step: CGFloat
        init(_ step: CGFloat) { self.step = step }
        func start(_ px: CGFloat, _ py: CGFloat) { v.append(CGPoint(x: px, y: py)); x = px; y = py }
        func line(_ x1: CGFloat, _ y1: CGFloat) {
            let n = max(1, Int(ceil(hypot(x1 - x, y1 - y) / step)))
            let x0 = x, y0 = y
            for i in 1...n { let t = CGFloat(i) / CGFloat(n); v.append(CGPoint(x: x0 + (x1 - x0) * t, y: y0 + (y1 - y0) * t)) }
            x = x1; y = y1
        }
        func arc(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ a0: CGFloat, _ a1: CGFloat) {
            let n = max(1, Int(ceil(abs(a1 - a0) * CGFloat.pi / 180 * r / step)))
            for i in 1...n {
                let a = (a0 + (a1 - a0) * CGFloat(i) / CGFloat(n)) * CGFloat.pi / 180
                x = cx + r * cos(a); y = cy + r * sin(a); v.append(CGPoint(x: x, y: y))
            }
        }
    }

    /// Aro alrededor de la forma (lr = recuadro local). Cerrado para formas flotantes (empieza arriba y gira a la derecha);
    /// abierto para gota y notch: baja por un lado, rodea por debajo y sube por el otro hasta el borde.
    static func outline(_ kind: Int, _ lr: CGRect, gap g: CGFloat, rot: Int, W: CGFloat, H: CGFloat) -> Outline {
        let att = CutCfg.attached(kind)
        let l = lr.minX - g, r = lr.maxX + g, b = lr.maxY + g
        let t = att ? lr.minY : lr.minY - g
        let ew = r - l, eh = b - t
        var rad: CGFloat
        switch kind {
        case 1: rad = min(ew, eh) / 2
        case 2: rad = ew / 2
        case 3, 4: rad = eh / 2
        default: rad = min(14 + g, eh / 2)
        }
        rad = min(rad, min(ew, eh * (att ? 1 : 2)) / 2)
        let bd = B(3)
        let cx = (l + r) / 2
        if !att {
            bd.start(cx, t); bd.line(r - rad, t); bd.arc(r - rad, t + rad, rad, -90, 0)
            bd.line(r, b - rad); bd.arc(r - rad, b - rad, rad, 0, 90)
            bd.line(l + rad, b); bd.arc(l + rad, b - rad, rad, 90, 180)
            bd.line(l, t + rad); bd.arc(l + rad, t + rad, rad, 180, 270); bd.line(cx, t)
        } else {
            let rr = min(rad, eh)
            bd.start(l, t); bd.line(l, b - rr); bd.arc(l + rr, b - rr, rr, 180, 90)
            bd.line(r - rr, b); bd.arc(r - rr, b - rr, rr, 90, 0); bd.line(r, t)
        }
        var pts = [CGPoint](); var cum = [CGFloat]()
        for (i, p) in bd.v.enumerated() {
            let s = toScreen(p.x, p.y, rot, W, H)
            pts.append(s)
            if i == 0 { cum.append(0) } else { cum.append(cum[i - 1] + hypot(s.x - pts[i - 1].x, s.y - pts[i - 1].y)) }
        }
        return Outline(pts: pts, cum: cum, closed: !att)
    }
}

/// Luz que respira, aro del recorte (pulso, contador o ambos), onda al cambiar de sección y cuenta «ENTRA».
/// Va entre el fondo y la letra. En modo ligero solo queda la luz fija y el aro sin brillo.
final class CutFx: UIView {
    var cut: CGRect? { didSet { setNeedsDisplay() } }
    var accent = Theme.acc { didSet { setNeedsDisplay() } }
    var glow = true
    var waveOn = true
    var lite = false
    var cfg = CutCfg()
    var rot = 0
    var playing = false
    private var bpos = 0, bcount = 4
    private var cdN = 0, cdTotal = 4
    private var beatStrong = false
    private var flashT0 = 0.0
    private struct Ring { let t0: Double; let dur: Double; let strong: Bool }
    private var rings = [Ring]()
    private var lastBeat = 0.0
    private var beatSec = 0.6
    private var olKey = ""
    private var ol: Outline?

    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = UIColor.clear; isUserInteractionEnabled = false }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    private var beatOn: Bool { return cfg.pulse }

    /// Empezó el tiempo pos (0…beats‑1) del compás. El compás late en el aro (discreto); las ondas quedan para el cambio de sección.
    func beat(pos: Int, beats: Int, sec: Double) {
        lastBeat = CACurrentMediaTime(); beatSec = min(1.5, max(0.2, sec))
        bpos = pos; bcount = min(8, max(2, beats)); beatStrong = pos == 0
    }

    /// Cuenta de entrada «ENTRA»: n = tiempos que faltan (0 = sin cuenta) de un total.
    func count(_ n: Int, total: Int) { cdN = n; cdTotal = min(8, max(1, total)) }

    func wave() {
        guard waveOn, !lite, cut != nil else { return }
        let n = CACurrentMediaTime(); flashT0 = n
        rings.append(Ring(t0: n, dur: 1.4, strong: true)); rings.append(Ring(t0: n + 0.16, dur: 1.4, strong: false))
    }

    var active: Bool {
        return cut != nil && (!rings.isEmpty || (!lite && glow) || (beatOn && !lite) || cdN > 0 || (cfg.counter && playing) || CACurrentMediaTime() - flashT0 < 1)
    }

    private func col(_ c: UIColor, _ a: CGFloat) -> CGColor { return c.withAlphaComponent(max(0, min(1, a))).cgColor }

    override func draw(_ rect: CGRect) {
        guard let r = cut, let cg = UIGraphicsGetCurrentContext() else { return }
        let cx = r.midX
        let cy = r.minY <= 2 && r.width > 70 ? r.midY * 0.6 : r.midY
        let now = CACurrentMediaTime()
        var cr: CGFloat = 0, cgc: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 0
        accent.getRed(&cr, green: &cgc, blue: &cb, alpha: &ca)
        // Zona del recorte: las ondas quedan dentro, para no distraer de la letra.
        let zone = CGRect(x: r.midX - max(r.width, 120) * 1.1, y: 0, width: max(r.width, 120) * 2.2, height: r.maxY + 22)
        // Luz: elipse que se desvanece sola (sin borde duro): ancha sobre el recorte y baja poco hacia la letra.
        if glow {
            let breathe = lite ? 1.0 : 0.88 + 0.12 * sin(now / 1.2 * Double.pi)
            let cols = [UIColor(red: cr, green: cgc, blue: cb, alpha: 0.42 * CGFloat(breathe)).cgColor, UIColor(red: cr, green: cgc, blue: cb, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) {
                let rx = zone.width * 0.5, ry = max(40, (r.maxY + 14) * 1.15)
                cg.saveGState()
                cg.translateBy(x: cx, y: cy)
                cg.scaleBy(x: 1, y: ry / rx)
                cg.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: rx, options: [])
                cg.restoreGState()
            }
        }
        cg.saveGState()
        cg.addPath(UIBezierPath(roundedRect: zone, cornerRadius: 26).cgPath); cg.clip()
        rings.removeAll { now - $0.t0 >= $0.dur }
        let reach = max(zone.width, zone.height) * 0.5
        for g in rings {
            let t = CGFloat((now - g.t0) / g.dur)
            if t < 0 { continue }
            cg.setLineWidth(g.strong ? 3 : 2)
            cg.setStrokeColor(UIColor(red: cr, green: cgc, blue: cb, alpha: (1 - t) * (g.strong ? 0.6 : 0.35)).cgColor)
            let rad = reach * (g.strong ? 1.0 : 0.8) * t + 4
            cg.strokeEllipse(in: CGRect(x: cx - rad, y: cy - rad, width: rad * 2, height: rad * 2))
        }
        cg.restoreGState()
        drawRing(cg, r, now)
    }

    /// Aro que rodea la cámara, como el halo de ColorOS al cambiar de cámara. Tres usos: pulso (todo el aro late con el
    /// compás), contador (el aro se parte en tantos tramos como tiempos y se van encendiendo) o ambos; en la cuenta
    /// «ENTRA» el mismo aro cuenta 1‑2‑3‑4.
    private func drawRing(_ cg: CGContext, _ r: CGRect, _ now: Double) {
        let W = bounds.width, H = bounds.height
        let lr = Cutout.rectToLocal(r, rot, W, H)
        let kind = Cutout.kind(cfg, lr)
        let ph = CGFloat(min(1, max(0, (now - lastBeat) / beatSec)))
        let env = CGFloat(exp(Double(-ph) * 5.2))
        let flash: CGFloat = (!lite && waveOn) ? CGFloat(1 - min(1, max(0, (now - flashT0) / 0.9))) : 0
        let counting = cdN > 0 && cfg.counter
        let seg = counting || (cfg.counter && playing)
        // Recuadro del aro: el del sistema es mayor que el hueco de una cámara pequeña, se ajusta (solo automático).
        var bx = lr
        if cfg.mode == 0 && lr.width < 90 {
            let k = CGFloat(min(100, max(20, Prefs.haloSz))) / 100
            let hw = lr.width * k / 2, hh = lr.height * k / 2
            bx = CutCfg.attached(kind) ? CGRect(x: lr.midX - hw, y: lr.minY, width: hw * 2, height: hh * 2)
                                       : CGRect(x: lr.midX - hw, y: lr.midY - hh, width: hw * 2, height: hh * 2)
        }
        let key = "\(kind)|\(bx.minX)|\(bx.minY)|\(bx.maxX)|\(bx.maxY)|\(cfg.gap)|\(rot)|\(W)|\(H)"
        if key != olKey || ol == nil { ol = Cutout.outline(kind, bx, gap: CGFloat(cfg.gap), rot: rot, W: W, H: H); olKey = key }
        guard let o = ol, o.len > 1 else { return }
        let inten = CGFloat(cfg.inten) / 100
        let th = CGFloat(cfg.thick)
        var cr: CGFloat = 0, cgc: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 0
        accent.getRed(&cr, green: &cgc, blue: &cb, alpha: &ca)
        let core: UIColor = cfg.white ? UIColor.white : UIColor(red: (1 + cr) / 2, green: (1 + cgc) / 2, blue: (1 + cb) / 2, alpha: 1)
        cg.setLineCap(.round); cg.setLineJoin(.round)
        func stroke(_ s0: CGFloat, _ s1: CGFloat, _ al: CGFloat) {
            if al <= 0.02 { return }
            let p = o.path(s0, s1)
            if lite { cg.setLineWidth(th); cg.setStrokeColor(col(core, al * inten)); cg.addPath(p.cgPath); cg.strokePath(); return }
            for (m, la) in [(CGFloat(3.5), CGFloat(0.10)), (1.9, 0.22), (1, 0.9)] {
                cg.setLineWidth(th * m * (0.7 + 0.3 * al))
                cg.setStrokeColor(col(m > 1 ? accent : core, la * al * inten))
                cg.addPath(p.cgPath); cg.strokePath()
            }
        }
        if !seg {
            // Un solo aro entero: pulso con el compás (o tenue), y encendido fuerte al cambiar de sección.
            var s: CGFloat = (beatOn && !lite) ? 0.25 + 0.75 * env * (beatStrong ? 1 : 0.65) : ((glow || beatOn) ? 0.3 : 0)
            s = max(s, flash)
            stroke(0, o.len, s)
            return
        }
        let n = counting ? cdTotal : bcount
        let lit = counting ? cdTotal - cdN : bpos           // tramo activo (0…n‑1)
        let pad: CGFloat = n > 1 ? max(3, th * 1.3) : 0
        let fill = counting || cfg.fill == 0
        for i in 0..<n {
            let on = fill ? i <= lit : i == lit
            let cur = i == lit
            var al: CGFloat = on ? (cur ? 0.8 : 0.55) : 0.14
            if cur && !counting && beatOn && !lite { al = min(1, 0.6 + 0.4 * env) }
            else if cur && counting && !lite { al = min(1, 0.7 + 0.3 * env) }
            al = on ? max(al, flash) : max(al, flash * 0.6)
            let s0 = o.len * CGFloat(i) / CGFloat(n) + pad / 2, s1 = o.len * CGFloat(i + 1) / CGFloat(n) - pad / 2
            stroke(s0, s1, al)
        }
    }
}
