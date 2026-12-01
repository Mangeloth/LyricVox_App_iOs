import UIKit

/// Recorte de pantalla aproximado a partir de las zonas seguras (iOS no da la forma exacta).
enum Cutout {
    /// Rectángulo del recorte superior en coordenadas de la vista; nil si no hay (iPad, iPhone con botón, horizontal).
    static func rect(in b: CGRect, safe: UIEdgeInsets) -> CGRect? {
        guard b.width < b.height, safe.top >= 40 else { return nil }
        if safe.top >= 54 { return CGRect(x: b.midX - 62.5, y: 11, width: 125, height: 37) }      // isla dinámica
        return CGRect(x: b.midX - 95, y: 0, width: 190, height: min(34, safe.top - 8))               // notch
    }
}

/// Luz que respira, pulso con el compás, onda al cambiar de sección y aro de acento alrededor de una isla.
/// Va entre el fondo y la letra. En modo ligero solo queda la luz fija.
final class CutFx: UIView {
    var cut: CGRect? { didSet { setNeedsDisplay() } }
    var accent = Theme.acc { didSet { setNeedsDisplay() } }
    var glow = true
    var beatOn = true
    var waveOn = true
    var lite = false
    private struct Ring { let t0: Double; let dur: Double; let strong: Bool }
    private var rings = [Ring]()
    private var lastBeat = 0.0
    private var beatSec = 0.6

    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = UIColor.clear; isUserInteractionEnabled = false }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    private var floating: Bool { return (cut?.minY ?? 0) > 2 }

    func pulse(strong: Bool, beat: Double) {
        lastBeat = CACurrentMediaTime(); beatSec = min(1.5, max(0.2, beat))
        guard beatOn, !lite, cut != nil else { return }
        rings.append(Ring(t0: lastBeat, dur: strong ? 1.1 : 0.8, strong: strong))
        if rings.count > 4 { rings.removeFirst() }
    }

    func wave() {
        guard waveOn, !lite, cut != nil else { return }
        let n = CACurrentMediaTime()
        rings.append(Ring(t0: n, dur: 1.4, strong: true)); rings.append(Ring(t0: n + 0.16, dur: 1.4, strong: false))
    }

    var active: Bool { return cut != nil && (!rings.isEmpty || (!lite && glow) || (floating && beatOn && !lite)) }

    override func draw(_ rect: CGRect) {
        guard var r = cut, let cg = UIGraphicsGetCurrentContext() else { return }
        r = r.offsetBy(dx: CGFloat(Prefs.haloDx), dy: CGFloat(Prefs.haloDy))
        let cx = r.midX
        let cy = r.minY <= 2 ? r.midY * 0.6 : r.midY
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
        if floating {
            // Halo: aro de acento pegado al contorno de la cámara; late con cada tiempo.
            let ph: CGFloat = beatOn && !lite ? CGFloat(1 - min(1, max(0, (now - lastBeat) / beatSec))) : 0.4
            cg.setLineWidth(2 + 1.5 * ph)
            cg.setStrokeColor(UIColor(red: cr, green: cgc, blue: cb, alpha: 0.35 + 0.65 * ph).cgColor)
            let grow = 2 + CGFloat(Prefs.haloSz - 55) / 10
            let h = r.insetBy(dx: -grow, dy: -grow)
            let p = UIBezierPath(roundedRect: h, cornerRadius: min(h.width, h.height) / 2)
            cg.addPath(p.cgPath); cg.strokePath()
        }
    }
}
