// Form.swift — LyricVox iOS
// Objeto Help con textos contextuales + clase Form constructora de filas de ajustes.
// Equivalente a Form.kt en la versión Android.

import UIKit
import ObjectiveC

// MARK: - Help

struct Help {
    static let texts: [String: (String, String)] = [
        "guia": ("GUÍA RÁPIDA",
            "1. BIBLIOTECA: agrega tus canciones (pega la letra, importa un archivo o carga la de ejemplo).\n" +
            "2. Mete las canciones en un setlist en el orden en que las vas a cantar.\n" +
            "3. ESCENARIO: abre la canción y usa play/pausa. Las flechas suben o bajan una línea, y las de los lados cambian de canción.\n" +
            "4. El botón Aa cambia el tamaño, el brillo y el modo de la letra.\n" +
            "5. AJUSTES: colores, modo ligero y respaldo de tus canciones."),
        "letra": ("AJUSTES DE LETRA",
            "Modo: CONTINUO deja correr toda la letra con scroll; POR LÍNEA resalta la línea que toca cantar.\n\n" +
            "Tamaño y brillo: si la letra no se lee desde lejos, sube el tamaño y el brillo.\n\n" +
            "Seguir la frase: la letra avanza sola con la canción.\n\n" +
            "Metrónomo: un destello, un sonido o una vibración al ritmo (BPM) de la canción."),
        "apar": ("APARIENCIA",
            "Cambia el estilo, los colores y el fondo animado. Si el fondo te distrae, baja la intensidad o apágalo.\n\n" +
            "Alto contraste deja el fondo negro y la letra en blanco: es lo mejor con luz fuerte de escenario."),
        "perf": ("RENDIMIENTO",
            "El modo ligero quita animaciones y brillos para que la app vaya fluida en equipos viejos y gaste menos batería. En AUTOMÁTICO se activa solo cuando hace falta.\n\n" +
            "La introducción es la animación del inicio; se aplica al reiniciar la app."),
        "envio": ("PASAR CANCIONES",
            "ENVIAR BIBLIOTECA manda tus letras y setlists a otro dispositivo con LyricVox. RESPALDO COMPLETO guarda además tus ajustes: úsalo como copia de seguridad.\n\n" +
            "Para recibir, usa IMPORTAR y elige el archivo. Lo que ya tienes no se duplica."),
        "bpm": ("BPM Y TONALIDAD",
            "BPM es la velocidad de la canción y la tonalidad es su «nota base». La app los busca sola desde la pantalla de la canción. La clave gratuita solo hace falta para la tonalidad."),
        "deck": ("DECK (OPCIONAL)",
            "Solo si tienes una Deck. Escribe su dirección y el PIN de 6 números para que se mantengan sincronizadas. Si no tienes una, ignora esta parte: LyricVox funciona solo.")
    ]

    static func show(_ key: String) {
        let (title, body) = texts[key] ?? texts["guia"]!
        Dlg.info(title, body)
    }
}

// MARK: - Form

/// Lista de ajustes con encabezados de sección y filas (interruptor, contador, deslizador, opciones…).
/// Equivalente a Form(c: Context) en Android.
final class Form {

    let scroll = UIScrollView()
    let box = UIStackView()

    init() {
        scroll.backgroundColor = .clear
        scroll.alwaysBounceVertical = true
        box.axis = .vertical
        box.spacing = 0
        box.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(box)
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: scroll.topAnchor),
            box.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            box.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            box.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -40),
            box.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])
    }

    func clear() {
        box.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    // MARK: header

    @discardableResult
    func header(_ title: String, help: String? = nil) -> UIView {
        let h = UIStackView()
        h.axis = .horizontal
        h.alignment = .center
        h.layoutMargins = UIEdgeInsets(top: 18, left: 16, bottom: 6, right: 8)
        h.isLayoutMarginsRelativeArrangement = true

        let lbl = UILabel()
        lbl.text = title
        lbl.font = Theme.title(13, "Bold")
        lbl.textColor = Theme.acc
        let attr = NSMutableAttributedString(string: title)
        attr.addAttribute(.kern, value: 1.5, range: NSRange(location: 0, length: title.count))
        lbl.attributedText = attr
        lbl.setContentHuggingPriority(.defaultLow, for: .horizontal)
        h.addArrangedSubview(lbl)

        if let helpKey = help {
            let q = UILabel()
            q.text = "?"
            q.font = Theme.title(16)
            q.textColor = Theme.acc
            q.textAlignment = .center
            q.isUserInteractionEnabled = true
            q.widthAnchor.constraint(equalToConstant: 36).isActive = true
            q.heightAnchor.constraint(equalToConstant: 28).isActive = true
            q.layer.cornerRadius = 4
            q.layer.borderWidth = 1
            q.layer.borderColor = Theme.acc.cgColor
            q.clipsToBounds = true
            let tapQ = UITapGestureRecognizer(target: HelpDispatch.shared, action: #selector(HelpDispatch.onTap(_:)))
            q.addGestureRecognizer(tapQ)
            HelpDispatch.shared.register(view: q, key: helpKey)
            h.addArrangedSubview(q)
        }

        box.addArrangedSubview(h)
        return h
    }

    // MARK: footer

    func footer(_ text: String) {
        let v = UILabel()
        v.text = text
        v.font = Theme.body(12)
        v.textColor = Theme.dim
        v.numberOfLines = 0
        v.translatesAutoresizingMaskIntoConstraints = false
        let wrap = UIView()
        wrap.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 6),
            v.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            v.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            v.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -4)
        ])
        box.addArrangedSubview(wrap)
    }

    // MARK: row (genérica)

    @discardableResult
    func row(_ title: String, right: UIView? = nil, detail: String? = nil,
              onTap: (() -> Void)? = nil, titleColor: UIColor? = nil) -> UIView {
        let r = UIView()
        r.backgroundColor = Theme.cell
        r.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true

        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = Theme.title(16)
        titleLbl.textColor = titleColor ?? Theme.text
        titleLbl.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        r.addSubview(titleLbl)
        NSLayoutConstraint.activate([
            titleLbl.leadingAnchor.constraint(equalTo: r.leadingAnchor, constant: 16),
            titleLbl.centerYAnchor.constraint(equalTo: r.centerYAnchor)
        ])

        var rightAnchor = r.trailingAnchor
        let rightConst: CGFloat = -12

        if let right = right {
            right.translatesAutoresizingMaskIntoConstraints = false
            right.setContentHuggingPriority(.required, for: .horizontal)
            r.addSubview(right)
            NSLayoutConstraint.activate([
                right.trailingAnchor.constraint(equalTo: r.trailingAnchor, constant: -12),
                right.centerYAnchor.constraint(equalTo: r.centerYAnchor)
            ])
            rightAnchor = right.leadingAnchor
        }

        if let detail = detail {
            let dLbl = UILabel()
            dLbl.text = detail
            dLbl.font = Theme.body(15)
            dLbl.textColor = Theme.acc
            dLbl.textAlignment = .right
            dLbl.numberOfLines = 2
            dLbl.setContentHuggingPriority(.required, for: .horizontal)
            dLbl.translatesAutoresizingMaskIntoConstraints = false
            r.addSubview(dLbl)
            NSLayoutConstraint.activate([
                dLbl.trailingAnchor.constraint(equalTo: r.trailingAnchor, constant: rightConst),
                dLbl.centerYAnchor.constraint(equalTo: r.centerYAnchor),
                dLbl.leadingAnchor.constraint(greaterThanOrEqualTo: titleLbl.trailingAnchor, constant: 8)
            ])
        } else {
            titleLbl.trailingAnchor.constraint(lessThanOrEqualTo: rightAnchor, constant: right != nil ? -8 : -12).isActive = true
        }

        let sep = UIView()
        sep.backgroundColor = Theme.line
        sep.translatesAutoresizingMaskIntoConstraints = false
        r.addSubview(sep)
        NSLayoutConstraint.activate([
            sep.leadingAnchor.constraint(equalTo: r.leadingAnchor, constant: 16),
            sep.trailingAnchor.constraint(equalTo: r.trailingAnchor),
            sep.bottomAnchor.constraint(equalTo: r.bottomAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5)
        ])

        if let onTap = onTap {
            r.isUserInteractionEnabled = true
            let tap = UITapGestureRecognizer(target: RowDispatch.shared, action: #selector(RowDispatch.onTap(_:)))
            r.addGestureRecognizer(tap)
            RowDispatch.shared.register(view: r, action: onTap)
        }

        box.addArrangedSubview(r)
        return r
    }

    // MARK: toggle

    func toggle(_ title: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        let s = UISwitch()
        s.isOn = get()
        s.onTintColor = Theme.acc
        s.addAction(UIAction { _ in set(s.isOn) }, for: .valueChanged)
        row(title, right: s)
    }

    // MARK: stepper

    func stepper(_ title: String, lo: Int, hi: Int,
                 get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        let container = UIStackView()
        container.axis = .horizontal
        container.spacing = 6
        container.alignment = .center

        let valLbl = UILabel()
        valLbl.text = "\(get())"
        valLbl.font = Theme.title(17)
        valLbl.textColor = Theme.acc
        valLbl.textAlignment = .center
        valLbl.widthAnchor.constraint(equalToConstant: 30).isActive = true

        func makeBtn(_ symbol: String, delta: Int) -> UIView {
            let b = UILabel()
            b.text = symbol
            b.font = Theme.title(22)
            b.textColor = Theme.acc
            b.textAlignment = .center
            b.isUserInteractionEnabled = true
            b.widthAnchor.constraint(equalToConstant: 44).isActive = true
            b.heightAnchor.constraint(equalToConstant: 36).isActive = true
            b.layer.cornerRadius = 8
            b.layer.borderWidth = 1
            b.layer.borderColor = Theme.line.cgColor
            b.clipsToBounds = true
            let tap = UITapGestureRecognizer(target: StepDispatch.shared, action: #selector(StepDispatch.onTap(_:)))
            b.addGestureRecognizer(tap)
            StepDispatch.shared.register(view: b) {
                let n = max(lo, min(hi, get() + delta))
                set(n)
                valLbl.text = "\(n)"
            }
            return b
        }

        container.addArrangedSubview(makeBtn("−", delta: -1))
        container.addArrangedSubview(valLbl)
        container.addArrangedSubview(makeBtn("+", delta: 1))
        row(title, right: container)
    }

    // MARK: slider

    func slider(_ title: String, max: Int, get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        let r = row(title)
        let s = UISlider()
        s.minimumValue = 0
        s.maximumValue = Float(max)
        s.value = Float(get())
        s.minimumTrackTintColor = Theme.acc
        s.maximumTrackTintColor = UIColor(white: 0.2, alpha: 1)
        s.addAction(UIAction { _ in if s.isTracking { set(Int(s.value)) } }, for: .valueChanged)
        s.translatesAutoresizingMaskIntoConstraints = false
        r.addSubview(s)
        NSLayoutConstraint.activate([
            s.trailingAnchor.constraint(equalTo: r.trailingAnchor, constant: -12),
            s.centerYAnchor.constraint(equalTo: r.centerYAnchor),
            s.widthAnchor.constraint(equalToConstant: 150)
        ])
    }

    // MARK: segment

    func segment(_ title: String, items: [String], get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        let seg = UIStackView()
        seg.axis = .horizontal
        seg.spacing = 3
        var btns: [UILabel] = []

        func paint() {
            let cur = get()
            for (i, b) in btns.enumerated() {
                b.textColor = i == cur ? .black : Theme.acc
                b.backgroundColor = i == cur ? Theme.acc : .clear
                b.layer.borderColor = Theme.acc.cgColor
            }
        }

        for (i, name) in items.enumerated() {
            let b = UILabel()
            b.text = name
            b.font = Theme.title(13)
            b.textColor = Theme.acc
            b.textAlignment = .center
            b.isUserInteractionEnabled = true
            b.layer.cornerRadius = 6
            b.layer.borderWidth = 1
            b.clipsToBounds = true
            let pad: CGFloat = 10
            b.translatesAutoresizingMaskIntoConstraints = false
            b.heightAnchor.constraint(equalToConstant: 32).isActive = true
            b.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            // Padding manual con attributed string
            let padded = NSMutableAttributedString(string: "  \(name)  ")
            b.attributedText = padded
            let tap = UITapGestureRecognizer(target: SegDispatch.shared, action: #selector(SegDispatch.onTap(_:)))
            b.addGestureRecognizer(tap)
            let iCopy = i
            SegDispatch.shared.register(view: b) {
                set(iCopy)
                paint()
            }
            btns.append(b)
            seg.addArrangedSubview(b)
            _ = pad  // suppress warning
        }
        paint()

        if items.count >= 3 {
            // Poner segmento debajo del título
            let wrap = UIView()
            wrap.backgroundColor = Theme.cell
            let titleLbl = UILabel()
            titleLbl.text = title
            titleLbl.font = Theme.title(16)
            titleLbl.textColor = Theme.text
            titleLbl.translatesAutoresizingMaskIntoConstraints = false
            seg.translatesAutoresizingMaskIntoConstraints = false
            let sep = UIView()
            sep.backgroundColor = Theme.line
            sep.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(titleLbl); wrap.addSubview(seg); wrap.addSubview(sep)
            NSLayoutConstraint.activate([
                titleLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 10),
                titleLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
                titleLbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -12),
                seg.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 8),
                seg.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
                seg.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -10),
                sep.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
                sep.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                sep.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5)
            ])
            box.addArrangedSubview(wrap)
        } else {
            row(title, right: seg)
        }
    }

    // MARK: choice

    func choice(_ title: String, opts: [String], get: @escaping () -> Int,
                set: @escaping (Int) -> Void, after: @escaping () -> Void = {}) {
        let idx = get().clamped(to: 0...(opts.count - 1))
        row(title, detail: opts[idx], onTap: {
            let cur = get()
            let marked = opts.enumerated().map { i, o in (i == cur ? "✓ " : "") + o }
            Dlg.choose(title, options: marked) { i in set(i); after() }
        })
    }

    // MARK: info

    func info(_ title: String, detail: String) {
        let r = row(title, detail: detail)
        // Cambiar color del detalle a dim
        for sub in r.subviews {
            if let lbl = sub as? UILabel, lbl.textAlignment == .right {
                lbl.textColor = Theme.dim
            }
        }
    }

    // MARK: action

    func action(_ title: String, danger: Bool = false, go: @escaping () -> Void) {
        let color: UIColor = danger ? Theme.danger : Theme.acc
        row(title, onTap: go, titleColor: color)
    }

    // MARK: field

    func field(_ title: String, hint: String,
               get: @escaping () -> String, set: @escaping (String) -> Void,
               inputType: UIKeyboardType = .default) {
        let r = row(title)
        let e = UITextField()
        e.placeholder = hint
        e.text = get()
        e.font = Theme.body(16)
        e.textColor = Theme.text
        e.tintColor = Theme.acc
        e.keyboardType = inputType
        e.backgroundColor = .clear
        e.translatesAutoresizingMaskIntoConstraints = false
        e.addAction(UIAction { _ in set(e.text ?? "") }, for: .editingChanged)
        r.addSubview(e)
        NSLayoutConstraint.activate([
            e.trailingAnchor.constraint(equalTo: r.trailingAnchor, constant: -12),
            e.centerYAnchor.constraint(equalTo: r.centerYAnchor),
            e.widthAnchor.constraint(equalToConstant: 190)
        ])
    }
}

// MARK: - Dispatch helpers internos

private final class HelpDispatch: NSObject {
    static let shared = HelpDispatch()
    private var map: [ObjectIdentifier: String] = [:]
    func register(view: UIView, key: String) { map[ObjectIdentifier(view)] = key }
    @objc func onTap(_ g: UITapGestureRecognizer) {
        guard let v = g.view, let k = map[ObjectIdentifier(v)] else { return }
        Help.show(k)
    }
}

private final class RowDispatch: NSObject {
    static let shared = RowDispatch()
    private var map: [ObjectIdentifier: () -> Void] = [:]
    func register(view: UIView, action: @escaping () -> Void) { map[ObjectIdentifier(view)] = action }
    @objc func onTap(_ g: UITapGestureRecognizer) {
        guard let v = g.view else { return }
        map[ObjectIdentifier(v)]?()
    }
}

private final class StepDispatch: NSObject {
    static let shared = StepDispatch()
    private var map: [ObjectIdentifier: () -> Void] = [:]
    func register(view: UIView, action: @escaping () -> Void) { map[ObjectIdentifier(view)] = action }
    @objc func onTap(_ g: UITapGestureRecognizer) {
        guard let v = g.view else { return }
        map[ObjectIdentifier(v)]?()
    }
}

private final class SegDispatch: NSObject {
    static let shared = SegDispatch()
    private var map: [ObjectIdentifier: () -> Void] = [:]
    func register(view: UIView, action: @escaping () -> Void) { map[ObjectIdentifier(view)] = action }
    @objc func onTap(_ g: UITapGestureRecognizer) {
        guard let v = g.view else { return }
        map[ObjectIdentifier(v)]?()
    }
}

// MARK: - Comparable clamped helper

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}
