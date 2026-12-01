import UIKit

/// Diálogos propios de LyricVox: sustituyen a UIAlertController con el lenguaje de las ventanas de información
/// de StageVox (vidrio oscuro cálido, borde de acento, título en acento con mayúsculas espaciadas, botones solo
/// contorno). Escenario = esquinas redondeadas con halo, Panel = casi rectas, Minimal = rectas con filete fino.
/// API compatible con UIAlertController/UIAlertAction para poder cambiarlos sin tocar la lógica de las pantallas.

final class DAction {
    enum Style { case `default`, cancel, destructive }
    let title: String
    let style: Style
    let handler: ((DAction) -> Void)?
    init(title: String?, style: Style, handler: ((DAction) -> Void)? = nil) {
        self.title = title ?? ""
        self.style = style
        self.handler = handler
    }
}

/// Anillo de acento que gira (indicador de «trabajando»), dibujado sin SF Symbols para que funcione en iOS 12.
final class SpinView: UIView {
    private let ring = CAShapeLayer()
    private let arc = CAShapeLayer()
    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }
    private func setup() {
        for l in [ring, arc] {
            l.fillColor = UIColor.clear.cgColor
            l.lineWidth = 3.2
            l.lineCap = .round
            layer.addSublayer(l)
        }
        ring.strokeColor = UIColor(white: 1, alpha: 0.2).cgColor
        arc.strokeColor = Theme.acc.cgColor
        arc.strokeEnd = 0.28
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let r = min(bounds.width, bounds.height) / 2 - 2
        let p = UIBezierPath(arcCenter: CGPoint(x: bounds.midX, y: bounds.midY), radius: r, startAngle: -CGFloat.pi / 2, endAngle: CGFloat.pi * 1.5, clockwise: true)
        ring.frame = bounds; arc.frame = bounds
        ring.path = p.cgPath; arc.path = p.cgPath
        if arc.animation(forKey: "spin") == nil {
            let a = CABasicAnimation(keyPath: "transform.rotation.z")
            a.fromValue = 0
            a.toValue = Double.pi * 2
            a.duration = 0.9
            a.repeatCount = Float.infinity
            arc.add(a, forKey: "spin")
        }
    }
}

final class DAlert: UIViewController, UITextFieldDelegate {
    enum Style { case alert, actionSheet }

    var message: String? {
        didSet { msgLabel.text = message; msgLabel.isHidden = (message ?? "").isEmpty }
    }
    private(set) var textFields: [UITextField]?
    private var actions: [DAction] = []
    private let alertStyle: Style
    private let titleLabel = UILabel()
    private let msgLabel = UILabel()
    private let card = UIView()
    private var centerY: NSLayoutConstraint?

    init(title: String?, message: String?, preferredStyle: Style) {
        alertStyle = preferredStyle
        super.init(nibName: nil, bundle: nil)
        self.title = title
        self.message = message
        msgLabel.text = message
        msgLabel.isHidden = (message ?? "").isEmpty
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }
    deinit { NotificationCenter.default.removeObserver(self) }

    func addAction(_ a: DAction) { actions.append(a) }

    func addTextField(configurationHandler: ((UITextField) -> Void)? = nil) {
        let tf = UITextField()
        configurationHandler?(tf)
        if textFields == nil { textFields = [] }
        textFields?.append(tf)
    }

    // MARK: construcción

    private var th: String { return Theme.th }
    private var radius: CGFloat { return th == "a" ? 14 : (th == "b" ? 4 : 0) }
    private var inner: CGFloat { return th == "a" ? 10 : (th == "b" ? 2 : 0) }
    private var bw: CGFloat { return th == "c" ? 1 : 1.5 }

    override func viewDidLoad() {
        super.viewDidLoad()
        let acc = Theme.acc
        view.backgroundColor = UIColor(white: 0, alpha: th == "c" ? 0.88 : (th == "b" ? 0.76 : 0.66))

        let back = UIControl(frame: view.bounds)
        back.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        back.addTarget(self, action: #selector(scrimTap), for: .touchUpInside)
        view.addSubview(back)

        card.backgroundColor = UIColor(red: 12.0 / 255.0, green: 8.0 / 255.0, blue: 2.0 / 255.0, alpha: th == "c" ? 0.96 : 0.89)
        card.layer.cornerRadius = radius
        card.layer.borderWidth = bw
        card.layer.borderColor = acc.withAlphaComponent(th == "c" ? 0.59 : 0.82).cgColor
        if th == "a" {
            card.layer.shadowColor = acc.cgColor
            card.layer.shadowOpacity = 0.25
            card.layer.shadowRadius = 14
            card.layer.shadowOffset = CGSize.zero
        }
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)
        let cy = card.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        centerY = cy
        let wide = card.widthAnchor.constraint(equalToConstant: 400)
        wide.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor), cy, wide,
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 400),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16)
        ])

        let pad: CGFloat = th == "a" ? 18 : (th == "b" ? 16 : 20)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: pad),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -pad),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: pad),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -pad)
        ])

        // título y texto
        titleLabel.numberOfLines = 0
        titleLabel.attributedText = NSAttributedString(string: (title ?? "").uppercased(), attributes: [.font: Theme.title(14, "Bold"), .foregroundColor: acc, .kern: 1.4])
        titleLabel.isHidden = (title ?? "").isEmpty
        msgLabel.numberOfLines = 0
        msgLabel.font = Theme.body(14.5)
        msgLabel.textColor = UIColor.white

        let busy = actions.isEmpty && textFields == nil
        if busy {
            let sp = SpinView()
            sp.translatesAutoresizingMaskIntoConstraints = false
            sp.widthAnchor.constraint(equalToConstant: 34).isActive = true
            sp.heightAnchor.constraint(equalToConstant: 34).isActive = true
            let col = UIStackView(arrangedSubviews: [titleLabel, msgLabel])
            col.axis = .vertical
            col.spacing = 2
            let row = UIStackView(arrangedSubviews: [sp, col])
            row.axis = .horizontal
            row.spacing = 14
            row.alignment = .center
            stack.addArrangedSubview(row)
        } else {
            stack.addArrangedSubview(titleLabel)
            stack.addArrangedSubview(msgLabel)
            for tf in textFields ?? [] { styleField(tf); stack.addArrangedSubview(tf); stack.setCustomSpacing(12, after: msgLabel.isHidden ? titleLabel : msgLabel) }
            buildButtons(in: stack)
        }

        NotificationCenter.default.addObserver(self, selector: #selector(kb(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !Prefs.lite {
            card.alpha = 0
            card.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
            UIView.animate(withDuration: 0.16) { self.card.alpha = 1; self.card.transform = CGAffineTransform.identity }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        textFields?.first?.becomeFirstResponder()
    }

    private func styleField(_ tf: UITextField) {
        let acc = Theme.acc
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.heightAnchor.constraint(equalToConstant: 44).isActive = true
        tf.font = Theme.body(16)
        tf.textColor = UIColor.white
        tf.keyboardAppearance = .dark
        tf.tintColor = acc
        tf.backgroundColor = UIColor(white: 0, alpha: 0.47)
        tf.layer.cornerRadius = inner
        tf.layer.borderWidth = 1
        tf.layer.borderColor = acc.withAlphaComponent(0.59).cgColor
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        tf.leftViewMode = .always
        tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        tf.rightViewMode = .always
        if let ph = tf.placeholder { tf.attributedPlaceholder = NSAttributedString(string: ph, attributes: [.foregroundColor: Theme.dim]) }
        tf.delegate = self
        tf.returnKeyType = .done
    }

    private func isDanger(_ a: DAction) -> Bool {
        return a.style == .destructive || a.title.hasPrefix("Borrar") || a.title.hasPrefix("Quitar")
    }

    /// Contorno gris = neutro, acento = principal, rojo = peligro.
    private func styled(_ a: DAction, row: Bool) -> UIButton {
        let acc = Theme.acc
        let b = UIButton(type: .custom)
        let danger = isDanger(a)
        let neutral = a.style == .cancel
        let col: UIColor = danger ? Theme.danger : (neutral ? UIColor(white: 0.53, alpha: 1) : acc)
        var text = a.title
        let on = text.hasPrefix("✓ ")
        if on { text = "✓  " + String(text.dropFirst(2)) }
        b.layer.cornerRadius = inner
        b.layer.borderWidth = (row && !on) ? 1 : bw
        b.heightAnchor.constraint(equalToConstant: row ? 46 : 44).isActive = true
        if row {
            b.setAttributedTitle(NSAttributedString(string: text, attributes: [.font: Theme.body(16, bold: on), .foregroundColor: on ? acc : (danger ? Theme.danger : UIColor.white)]), for: .normal)
            b.contentHorizontalAlignment = .left
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
            b.backgroundColor = on ? acc.withAlphaComponent(0.22) : UIColor(white: 1, alpha: 0.16)
            b.layer.borderColor = (on ? acc : col.withAlphaComponent(danger ? 0.55 : 0.28)).cgColor
        } else {
            b.setAttributedTitle(NSAttributedString(string: text.uppercased(), attributes: [.font: Theme.title(15, "Bold"), .foregroundColor: neutral ? UIColor.white : col, .kern: 1.2]), for: .normal)
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
            b.backgroundColor = neutral ? UIColor.clear : col.withAlphaComponent(0.11)
            b.layer.borderColor = col.cgColor
        }
        b.titleLabel?.lineBreakMode = .byTruncatingTail
        b.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
        b.addTarget(self, action: #selector(down(_:)), for: .touchDown)
        b.addTarget(self, action: #selector(up(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        if let i = actions.firstIndex(where: { $0 === a }) { b.tag = i }
        return b
    }

    private func buildButtons(in stack: UIStackView) {
        let cancel = actions.first(where: { $0.style == .cancel })
        let others = actions.filter { $0.style != .cancel }
        let listMode = alertStyle == .actionSheet || others.count > 2
        if listMode {
            let rows = UIStackView()
            rows.axis = .vertical
            rows.spacing = 6
            rows.translatesAutoresizingMaskIntoConstraints = false
            for a in others { rows.addArrangedSubview(styled(a, row: true)) }
            let scroll = UIScrollView()
            scroll.showsVerticalScrollIndicator = false
            scroll.translatesAutoresizingMaskIntoConstraints = false
            scroll.addSubview(rows)
            let maxH = UIScreen.main.bounds.height * 0.5
            let fit = scroll.heightAnchor.constraint(equalTo: rows.heightAnchor)
            fit.priority = UILayoutPriority(999)
            NSLayoutConstraint.activate([
                rows.topAnchor.constraint(equalTo: scroll.topAnchor),
                rows.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
                rows.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
                rows.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
                rows.widthAnchor.constraint(equalTo: scroll.widthAnchor),
                scroll.heightAnchor.constraint(lessThanOrEqualToConstant: maxH), fit
            ])
            stack.addArrangedSubview(scroll)
            stack.setCustomSpacing(12, after: scroll)
            if let c = cancel {
                stack.addArrangedSubview(styled(c, row: false))
                stack.setCustomSpacing(12, after: scroll)
            }
        } else {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 10
            row.distribution = .fillEqually
            for a in actions { row.addArrangedSubview(styled(a, row: false)) }
            stack.addArrangedSubview(row)
            stack.setCustomSpacing(16, after: stack.arrangedSubviews[stack.arrangedSubviews.count - 2])
        }
    }

    // MARK: acciones

    @objc private func down(_ b: UIButton) { b.alpha = 0.55 }
    @objc private func up(_ b: UIButton) { b.alpha = 1 }

    @objc private func tapped(_ b: UIButton) {
        guard b.tag >= 0 && b.tag < actions.count else { return }
        run(actions[b.tag])
    }

    private func run(_ a: DAction) {
        view.endEditing(true)
        dismiss(animated: !Prefs.lite, completion: { a.handler?(a) })
    }

    @objc private func scrimTap() {
        if actions.isEmpty && textFields == nil { return }   // «trabajando…» no se cierra tocando fuera
        if let c = actions.first(where: { $0.style == .cancel }) { run(c) } else { dismiss(animated: !Prefs.lite, completion: nil) }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let p = actions.last(where: { $0.style != .cancel }) { run(p) }
        return true
    }

    @objc private func kb(_ n: Notification) {
        guard let f = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let local = view.convert(f, from: nil)
        let overlap = max(0, view.bounds.maxY - local.minY)
        centerY?.constant = -overlap / 2
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
    }
}
