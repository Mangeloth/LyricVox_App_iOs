// IconBtn.swift — LyricVox iOS
// Botón de ícono dibujado en canvas (▲▼▶❚❚«»). Respeta el tema activo (a/b/c).
// Equivalente a IconBtn.kt en la versión Android.

import UIKit

/// Botón de ícono dibujado en canvas. Se configura con la propiedad `icon`.
/// El estilo de dibujo cambia con Theme.th: "a"=Escenario (relleno+redondeado),
/// "b"=Panel (contorno+cuadrado), "c"=Minimal (contorno fino).
final class IconBtn: UIView {

    enum Icon {
        case up        // ▲ flecha arriba
        case down      // ▼ flecha abajo
        case play      // ▶ reproducir
        case pause     // ❚❚ pausa
        case prev      // «« anterior
        case next      // »» siguiente
    }

    var icon: Icon = .play { didSet { setNeedsDisplay() } }
    var onTap: (() -> Void)?

    // Color base del ícono (por defecto accent del tema)
    var tintOverride: UIColor? { didSet { setNeedsDisplay() } }

    private var iconColor: UIColor { tintOverride ?? Theme.acc }
    private var isPressed = false

    // MARK: - Init

    init(icon: Icon, size: CGFloat = 44) {
        self.icon = icon
        super.init(frame: CGRect(x: 0, y: 0, width: size, height: size))
        backgroundColor = .clear
        isUserInteractionEnabled = true
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.clear(rect)

        let th = Theme.th          // "a", "b", "c"
        let filled = (th == "a")   // Escenario: relleno; Panel/Minimal: contorno
        let rounded = (th == "a")  // Solo Escenario tiene esquinas redondeadas en el fondo
        let lineWidth: CGFloat = th == "c" ? 1.5 : 2.0
        let alpha: CGFloat = isPressed ? 0.5 : 1.0
        let color = iconColor.withAlphaComponent(alpha)

        // Fondo en Escenario: disco de color acento tenue
        if th == "a" {
            let bgColor = iconColor.withAlphaComponent(0.12)
            bgColor.setFill()
            let r = min(rect.width, rect.height) / 2
            let path = UIBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), cornerRadius: rounded ? r : 4)
            path.fill()
        }

        // Dibujar el ícono
        ctx.setStrokeColor(color.cgColor)
        ctx.setFillColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let cx = rect.midX
        let cy = rect.midY
        let s = min(rect.width, rect.height) * 0.32  // escala del símbolo

        switch icon {
        case .up:
            drawTriangle(ctx: ctx, cx: cx, cy: cy - s * 0.1, s: s, up: true, filled: filled, lineWidth: lineWidth)
        case .down:
            drawTriangle(ctx: ctx, cx: cx, cy: cy + s * 0.1, s: s, up: false, filled: filled, lineWidth: lineWidth)
        case .play:
            drawPlay(ctx: ctx, cx: cx + s * 0.1, cy: cy, s: s, filled: filled, lineWidth: lineWidth)
        case .pause:
            drawPause(ctx: ctx, cx: cx, cy: cy, s: s, filled: filled, lineWidth: lineWidth)
        case .prev:
            drawPrevNext(ctx: ctx, cx: cx, cy: cy, s: s, forward: false, filled: filled, lineWidth: lineWidth)
        case .next:
            drawPrevNext(ctx: ctx, cx: cx, cy: cy, s: s, forward: true, filled: filled, lineWidth: lineWidth)
        }
    }

    // MARK: - Icon Shapes

    private func drawTriangle(ctx: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat,
                               up: Bool, filled: Bool, lineWidth: CGFloat) {
        let path = UIBezierPath()
        let h = s * 1.0
        let w = s * 1.1
        if up {
            path.move(to: CGPoint(x: cx, y: cy - h))
            path.addLine(to: CGPoint(x: cx + w, y: cy + h * 0.5))
            path.addLine(to: CGPoint(x: cx - w, y: cy + h * 0.5))
        } else {
            path.move(to: CGPoint(x: cx, y: cy + h))
            path.addLine(to: CGPoint(x: cx + w, y: cy - h * 0.5))
            path.addLine(to: CGPoint(x: cx - w, y: cy - h * 0.5))
        }
        path.close()
        if filled { path.fill() } else { path.lineWidth = lineWidth; path.stroke() }
    }

    private func drawPlay(ctx: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat,
                          filled: Bool, lineWidth: CGFloat) {
        let path = UIBezierPath()
        let h = s * 1.1
        let w = s * 0.95
        path.move(to: CGPoint(x: cx - w * 0.5, y: cy - h))
        path.addLine(to: CGPoint(x: cx + w, y: cy))
        path.addLine(to: CGPoint(x: cx - w * 0.5, y: cy + h))
        path.close()
        if filled { path.fill() } else { path.lineWidth = lineWidth; path.stroke() }
    }

    private func drawPause(ctx: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat,
                           filled: Bool, lineWidth: CGFloat) {
        let w = s * 0.45
        let h = s * 1.1
        let gap = s * 0.4
        // Barra izquierda
        let leftRect = CGRect(x: cx - gap - w, y: cy - h, width: w, height: h * 2)
        // Barra derecha
        let rightRect = CGRect(x: cx + gap, y: cy - h, width: w, height: h * 2)
        if filled {
            UIBezierPath(roundedRect: leftRect, cornerRadius: w * 0.3).fill()
            UIBezierPath(roundedRect: rightRect, cornerRadius: w * 0.3).fill()
        } else {
            let lp = UIBezierPath(roundedRect: leftRect, cornerRadius: w * 0.3)
            lp.lineWidth = lineWidth; lp.stroke()
            let rp = UIBezierPath(roundedRect: rightRect, cornerRadius: w * 0.3)
            rp.lineWidth = lineWidth; rp.stroke()
        }
    }

    private func drawPrevNext(ctx: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat,
                               forward: Bool, filled: Bool, lineWidth: CGFloat) {
        // Dos triángulos apuntando en la misma dirección
        let gap: CGFloat = s * 0.55
        let tw = s * 0.6
        let th = s * 0.9

        func tri(atX x: CGFloat) {
            let path = UIBezierPath()
            if forward {
                path.move(to: CGPoint(x: x, y: cy - th))
                path.addLine(to: CGPoint(x: x + tw, y: cy))
                path.addLine(to: CGPoint(x: x, y: cy + th))
            } else {
                path.move(to: CGPoint(x: x, y: cy - th))
                path.addLine(to: CGPoint(x: x - tw, y: cy))
                path.addLine(to: CGPoint(x: x, y: cy + th))
            }
            path.close()
            if filled { path.fill() } else { path.lineWidth = lineWidth; path.stroke() }
        }

        if forward {
            tri(atX: cx - gap * 0.5)
            tri(atX: cx + gap * 0.5)
        } else {
            tri(atX: cx + gap * 0.5)
            tri(atX: cx - gap * 0.5)
        }
    }

    // MARK: - Touch

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        isPressed = true
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        isPressed = false
        setNeedsDisplay()
        if let touch = touches.first, bounds.contains(touch.location(in: self)) {
            onTap?()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isPressed = false
        setNeedsDisplay()
    }
}
