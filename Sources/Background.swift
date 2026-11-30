import UIKit

/// Fondo animado: 12 columnas × 6 filas que se estiran a toda la pantalla (mismas 9 animaciones y 7 paletas de LyricVox App).
enum Anim {
    static let palettes: [[[Double]]] = [
        [[0, 0, 0], [120, 0, 0], [255, 80, 0], [255, 220, 70]],
        [[0, 0, 28], [0, 45, 220], [0, 210, 255], [220, 250, 255]],
        [[18, 0, 70], [40, 0, 220], [130, 0, 255], [255, 70, 220]],
        [[0, 8, 35], [0, 45, 180], [0, 180, 230], [0, 245, 210]],
        [[0, 18, 0], [0, 150, 35], [120, 255, 0], [255, 235, 0]],
        [[100, 0, 0], [255, 65, 0], [255, 0, 155], [150, 0, 255]],
        [[55, 60, 70], [170, 180, 195], [190, 235, 255], [255, 255, 255]]
    ]
    static let names = ["FIRE", "MONITOR", "PULSE", "PRISM", "COMET", "SCANNER", "WAVE", "RAIN", "CLÁSICA"]
    static let palNames = ["FIRE", "ICE", "UV", "OCEAN", "TOXIC", "SUNSET", "STAGE"]

    private static func cl(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { return max(a, min(b, x)) }
    private static func fr(_ x: Double) -> Double { return x - floor(x) }

    /// Valor 0…1 de la columna i en el instante t (milisegundos).
    static func value(_ a: Int, _ i: Double, _ t: Double) -> Double {
        switch a {
        case 0: return cl(0.45 + 0.5 * sin(t / 130 + i * 1.7) * sin(t / 77 + i * 2.3)) * (1 - abs(i - 5.5) / 9)
        case 1:
            let L = 0.55 + 0.35 * sin(t / 350) * sin(t / 110)
            return i / 11 < L ? 0.25 + 0.75 * i / 11 : (abs(i / 11 - L - 0.02) < 0.05 ? 1 : 0)
        case 2: return cl(1 - abs(abs(i - 5.5) - (t / 130).truncatingRemainder(dividingBy: 7)) / 1.6)
        case 3: return ((Int(floor(i / 2 + t / 260)) % 2 != 0) ? 0.9 : 0.05) * (0.4 + 0.6 * i / 11)
        case 4: return cl(1 - abs(i - (11 - abs((t / 110).truncatingRemainder(dividingBy: 22) - 11))) / 4)
        case 5: return cl(1 - abs(i - (11 - abs((t / 90).truncatingRemainder(dividingBy: 22) - 11))) / 1.8)
        case 6: return 0.5 + 0.5 * sin(i * 0.6 + t / 250) * sin(t / 900 + i * 0.2)
        case 7:
            let r = fr(sin(i * 91.3 + floor(t / 160) * 17.1) * 43758.5)
            return r > 0.78 ? 1 - fr(t / 160) * 0.8 : 0
        default:
            let g = fr(i / 33 + t / 9000) * 6
            return g <= 3 ? g / 3 : (6 - g) / 3
        }
    }

    /// Color de la paleta p para un valor x entre 0 y 1.
    static func color(_ x: Double, _ p: Int) -> (r: Double, g: Double, b: Double) {
        let pal = palettes[max(0, min(palettes.count - 1, p))]
        let v = cl(x) * 3
        let i = min(2, Int(v))
        let f = v - Double(i)
        let a = pal[i], b = pal[i + 1]
        return ((a[0] + (b[0] - a[0]) * f).rounded(), (a[1] + (b[1] - a[1]) * f).rounded(), (a[2] + (b[2] - a[2]) * f).rounded())
    }

    /// Acento que cambia solo con la paleta (opción «acento cambia solo»).
    static func cycleAccent(_ p: Int) -> UIColor {
        let t = CACurrentMediaTime() * 1000
        let c = color(0.4 + 0.6 * (0.5 + 0.5 * sin(t / 2500)), p)
        return UIColor(red: CGFloat(c.r / 255), green: CGFloat(c.g / 255), blue: CGFloat(c.b / 255), alpha: 1)
    }
}

final class BackgroundView: UIView {
    private let img = CALayer()
    private var lastDraw = 0.0
    var look = Look() { didSet { lastDraw = 0; refresh() } }
    var lite = false { didSet { lastDraw = 0; refresh() } }
    var pulse: CGFloat = 1 { didSet { applyOpacity() } }
    /// Atenuación global (pantallas de lista); 1 = escenario.
    var dim: CGFloat = 1 { didSet { applyOpacity() } }
    /// Origen de la luz (0…1 en ancho y alto) cuando hay un recorte arriba; nil = el fondo de siempre (brilla desde abajo).
    var origin: CGPoint? { didSet { if oldValue != origin { lastDraw = 0; refresh() } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = UIColor.black
        img.magnificationFilter = CALayerContentsFilter.linear
        img.contentsGravity = CALayerContentsGravity.resize
        layer.addSublayer(img)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        img.frame = bounds
        CATransaction.commit()
    }

    private func applyOpacity() {
        let K: [String: Double] = ["a": 1, "b": 0.8, "c": 0.7]
        var o = look.fx == 1 ? Double(look.inten) / 100 * (K[look.th] ?? 1) : 0
        o *= Double(dim)
        if look.bpm == 1 && !lite { o *= Double(pulse) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        img.opacity = Float(o)
        CATransaction.commit()
    }

    func refresh() { draw(force: true); applyOpacity() }

    /// Llamar en cada cuadro; solo redibuja cuando toca (25 fps, o 1 por segundo en modo ligero).
    func tick() {
        let now = CACurrentMediaTime()
        let every = (look.fx == 1 && !lite) ? 0.04 : 1.0
        if now - lastDraw < every { return }
        draw(force: false)
    }

    private func draw(force: Bool) {
        lastDraw = CACurrentMediaTime()
        guard look.fx == 1 else { img.contents = nil; applyOpacity(); return }
        let t = lite ? 3000 : CACurrentMediaTime() * 1000
        var cols = [(Double, Double, Double, Double)]()
        let o = origin
        let shift = o != nil ? 5.5 - Double(o!.x) * 11 : 0
        for i in 0..<12 {
            let x = max(0, min(1, Anim.value(look.ani, Double(i) - shift, t)))
            let c = Anim.color(x, look.pal)
            cols.append((c.r, c.g, c.b, x))
        }
        var px = [UInt8](repeating: 0, count: 12 * 6 * 4)
        for r in 0..<6 {
            let h = o != nil ? max(0, min(1, 1 - abs((Double(r) + 0.5) / 6 - Double(o!.y)))) : (Double(r) + 0.5) / 6
            for i in 0..<12 {
                let o = (r * 12 + i) * 4
                let a = min(1.0, cols[i].3 * pow(h, 1.4) * 1.15)
                // alfa premultiplicado
                px[o] = UInt8(max(0, min(255, cols[i].0 * a)))
                px[o + 1] = UInt8(max(0, min(255, cols[i].1 * a)))
                px[o + 2] = UInt8(max(0, min(255, cols[i].2 * a)))
                px[o + 3] = UInt8(max(0, min(255, 255 * a)))
            }
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        px.withUnsafeMutableBytes { raw in
            if let ctx = CGContext(data: raw.baseAddress, width: 12, height: 6, bitsPerComponent: 8, bytesPerRow: 48, space: cs, bitmapInfo: info.rawValue),
               let cg = ctx.makeImage() {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                img.contents = cg
                CATransaction.commit()
            }
        }
        applyOpacity()
    }
}
