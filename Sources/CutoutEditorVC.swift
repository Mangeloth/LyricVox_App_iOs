import UIKit

/// Botón − / + que repite mientras se mantiene pulsado (para ajustar con precisión).
final class StepButton: UIButton {
    var step: (() -> Void)?
    private var delayT: Timer?
    private var repT: Timer?

    func setup(_ t: String) {
        setTitle(t, for: .normal)
        titleLabel?.font = Theme.title(22, "Bold")
        setTitleColor(Theme.acc, for: .normal)
        backgroundColor = Theme.bg
        layer.cornerRadius = 8; layer.borderWidth = 1; layer.borderColor = Theme.line.cgColor
        addTarget(self, action: #selector(down), for: .touchDown)
        addTarget(self, action: #selector(up), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }
    @objc private func down() {
        step?()
        delayT = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: false) { [weak self] _ in
            self?.repT = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in self?.step?() }
        }
    }
    @objc private func up() { delayT?.invalidate(); repT?.invalidate(); delayT = nil; repT = nil }
    deinit { delayT?.invalidate(); repT?.invalidate() }
}

/// Editor en vivo del recorte de pantalla. El menú (con scroll) ocupa el 80 % de la pantalla, del lado contrario al
/// recorte; el 20 % restante, junto al borde de la cámara, queda siempre visible con el aro latiendo al tempo para ver
/// cada cambio al instante. Se puede arrastrar el aro con el dedo en esa franja. Edita la orientación actual.
final class CutoutEditorVC: UIViewController, UIGestureRecognizerDelegate {
    private let fx = CutFx()
    private let sample = UILabel()
    private let panel = UIView()
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var cfg = CutCfg()
    private var bpm = 100
    private var link: CADisplayLink?
    private var t0 = 0.0
    private var lastB = -1
    private var entraT0 = 0.0
    private var syncers = [() -> Void]()
    private var dragX = 0.0, dragY = 0.0, dragDx = 0, dragDy = 0
    private var bodyW: CGFloat = 0
    private var built = false

    override var prefersStatusBarHidden: Bool { return true }
    override var preferredStatusBarStyle: UIStatusBarStyle { return .lightContent }
    private var o: Int { return Cutout.landscape(Cutout.currentRot()) ? 1 : 0 }

    override func viewDidLoad() {
        super.viewDidLoad()
        cfg = Prefs.cutCfg
        view.backgroundColor = UIColor.black
        fx.accent = Theme.acc; fx.glow = Prefs.cutLight; fx.waveOn = false; fx.lite = Prefs.lite; fx.playing = true
        view.addSubview(fx)
        sample.text = "Letra de ejemplo\nasí se verá el aro"
        sample.numberOfLines = 2; sample.textAlignment = .center
        sample.font = Theme.title(16, "SemiBold"); sample.textColor = UIColor(white: 1, alpha: 0.45)
        view.addSubview(sample)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.delegate = self
        view.addGestureRecognizer(pan)

        panel.backgroundColor = UIColor(white: 0.04, alpha: 0.96)
        view.addSubview(panel)
        let bar = UIView(); bar.tag = 77
        let ttl = UILabel(); ttl.text = "EDITAR RECORTE"; ttl.font = Theme.title(15, "Bold"); ttl.textColor = Theme.acc
        let cancel = barButton("Cancelar", primary: false); cancel.addAction { [weak self] in self?.close(save: false) }
        let ok = barButton("Guardar", primary: true); ok.addAction { [weak self] in self?.close(save: true) }
        for v in [ttl, cancel, ok] { v.translatesAutoresizingMaskIntoConstraints = false; bar.addSubview(v) }
        NSLayoutConstraint.activate([
            ttl.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 14), ttl.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            ok.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -12), ok.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            ok.widthAnchor.constraint(equalToConstant: 92), ok.heightAnchor.constraint(equalToConstant: 38),
            cancel.trailingAnchor.constraint(equalTo: ok.leadingAnchor, constant: -8), cancel.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            cancel.widthAnchor.constraint(equalToConstant: 92), cancel.heightAnchor.constraint(equalToConstant: 38)
        ])
        bar.frame = CGRect(x: 0, y: 0, width: 100, height: 54)
        panel.addSubview(bar)
        panel.addSubview(scroll)
        stack.axis = .vertical; stack.spacing = 6
        scroll.addSubview(stack)
    }

    private func barButton(_ t: String, primary: Bool) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(t, for: .normal); b.titleLabel?.font = Theme.title(14, "Bold")
        b.setTitleColor(primary ? UIColor.black : Theme.acc, for: .normal)
        b.backgroundColor = primary ? Theme.acc : UIColor.clear
        b.layer.cornerRadius = 8; b.layer.borderWidth = 1; b.layer.borderColor = Theme.acc.cgColor
        return b
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
        t0 = CACurrentMediaTime(); lastB = -1
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: RunLoop.main, forMode: RunLoop.Mode.common)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        link?.invalidate(); link = nil
        navigationController?.setNavigationBarHidden(false, animated: false)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || isBeingDismissed {
            // Rompe los ciclos controles → cierres → este controlador.
            syncers.removeAll()
            for v in stack.arrangedSubviews { stack.removeArrangedSubview(v); v.removeFromSuperview() }
        }
    }

    private func close(save: Bool) {
        if save { Prefs.cutCfg = cfg }
        if let n = navigationController { n.popViewController(animated: true) } else { dismiss(animated: true, completion: nil) }
    }

    // MARK: disposición — 80 % menú del lado contrario al borde del recorte, 20 % de vista en vivo junto a él

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !built { built = true; buildBody() }
        let b = view.bounds
        fx.frame = b
        let rot = Cutout.currentRot()
        switch rot {
        case 90: panel.frame = CGRect(x: b.width * 0.2, y: 0, width: b.width * 0.8, height: b.height)
        case 270: panel.frame = CGRect(x: 0, y: 0, width: b.width * 0.8, height: b.height)
        case 180: panel.frame = CGRect(x: 0, y: 0, width: b.width, height: b.height * 0.8)
        default: panel.frame = CGRect(x: 0, y: b.height * 0.2, width: b.width, height: b.height * 0.8)
        }
        sample.frame = CGRect(x: 0, y: 0, width: 260, height: 50); sample.center = CGPoint(x: b.midX, y: b.midY)
        let pw = panel.bounds.width, ph = panel.bounds.height
        let bottomPad = max(view.safeAreaInsets.bottom, 10)
        if let bar = panel.viewWithTag(77) { bar.frame = CGRect(x: 0, y: 0, width: pw, height: 54) }
        scroll.frame = CGRect(x: 0, y: 54, width: pw, height: ph - 54)
        let sw = pw - 24
        if abs(sw - bodyW) > 1 {
            bodyW = sw
            stack.frame = CGRect(x: 12, y: 0, width: sw, height: 10)
        }
        let h = stack.systemLayoutSizeFitting(CGSize(width: sw, height: 10000), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        stack.frame = CGRect(x: 12, y: 0, width: sw, height: h)
        scroll.contentSize = CGSize(width: pw, height: h + bottomPad + 20)
        refresh()
    }

    private func sysRect() -> CGRect? {
        return Cutout.rect(in: view.bounds, safe: view.window?.safeAreaInsets ?? view.safeAreaInsets)
    }

    private func refresh() {
        let b = view.bounds
        fx.cfg = cfg; fx.rot = Cutout.currentRot()
        fx.cut = Cutout.resolve(cfg, sys: sysRect(), rot: fx.rot, W: b.width, H: b.height)
        for s in syncers { s() }
        fx.setNeedsDisplay()
    }

    // MARK: arrastrar el aro

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return !panel.frame.contains(touch.location(in: view))
    }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        if g.state == .began { dragX = cfg.x[o]; dragY = cfg.y[o]; dragDx = Prefs.haloDx; dragDy = Prefs.haloDy }
        let t = g.translation(in: view)
        let dsx = Double(t.x), dsy = Double(t.y)
        if cfg.mode == 0 {
            Prefs.haloDx = min(120, max(-120, dragDx + Int(dsx))); Prefs.haloDy = min(120, max(-120, dragDy + Int(dsy)))
        } else {
            let lw = Double(min(view.bounds.width, view.bounds.height))
            let dl: (Double, Double)
            switch Cutout.currentRot() {
            case 90: dl = (-dsy, dsx)
            case 270: dl = (dsy, -dsx)
            case 180: dl = (-dsx, -dsy)
            default: dl = (dsx, dsy)
            }
            cfg.x[o] = min(100, max(0, dragX + dl.0 / lw * 100))
            if !CutCfg.attached(cfg.mode) { cfg.y[o] = min(120, max(0, dragY + dl.1)) }
        }
        refresh()
    }

    // MARK: tempo de prueba

    @objc private func tick() {
        let now = CACurrentMediaTime(); let beatSec = 60.0 / Double(bpm)
        let b = Int((now - t0) / beatSec)
        if b != lastB { lastB = b; fx.beat(pos: b % cfg.beats, beats: cfg.beats, sec: beatSec) }
        if entraT0 > 0 {
            let k = Int((now - entraT0) / beatSec)
            if k >= 4 { entraT0 = 0; fx.count(0, total: 4); sample.text = "Letra de ejemplo\nasí se verá el aro" }
            else { fx.count(4 - k, total: 4); sample.text = "ENTRA  " + String(4 - k) }
        }
        fx.setNeedsDisplay()
    }

    // MARK: controles

    private func heading(_ t: String) {
        let l = UILabel(); l.text = t; l.font = Theme.title(13, "Bold"); l.textColor = Theme.dim
        let w = UIView(); l.translatesAutoresizingMaskIntoConstraints = false; w.addSubview(l)
        NSLayoutConstraint.activate([l.leadingAnchor.constraint(equalTo: w.leadingAnchor), l.topAnchor.constraint(equalTo: w.topAnchor, constant: 12), l.bottomAnchor.constraint(equalTo: w.bottomAnchor, constant: -2)])
        stack.addArrangedSubview(w)
    }

    private func note(_ t: String) {
        let l = UILabel(); l.text = t; l.numberOfLines = 0; l.font = Theme.body(12); l.textColor = Theme.dim
        stack.addArrangedSubview(l)
    }

    private func chips(_ items: [String], _ get: @escaping () -> Int, _ set: @escaping (Int) -> Void) {
        let hs = UIScrollView(); hs.showsHorizontalScrollIndicator = false
        hs.translatesAutoresizingMaskIntoConstraints = false
        hs.heightAnchor.constraint(equalToConstant: 38).isActive = true
        var btns = [UIButton](); var x: CGFloat = 0
        func paint() {
            let g = get()
            for (i, b) in btns.enumerated() {
                b.setTitleColor(i == g ? UIColor.black : Theme.acc, for: .normal)
                b.backgroundColor = i == g ? Theme.acc : Theme.bg
            }
        }
        for (i, n) in items.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(n, for: .normal); b.titleLabel?.font = Theme.title(13, "Bold")
            b.layer.cornerRadius = 8; b.layer.borderWidth = 1; b.layer.borderColor = Theme.line.cgColor
            let w = (n as NSString).size(withAttributes: [.font: Theme.title(13, "Bold")]).width + 26
            b.frame = CGRect(x: x, y: 0, width: w, height: 36); x += w + 6
            b.addAction { [weak self] in set(i); self?.refresh() }
            hs.addSubview(b); btns.append(b)
        }
        hs.contentSize = CGSize(width: x, height: 36)
        syncers.append(paint); paint()
        stack.addArrangedSubview(hs)
    }

    /// Slider con botones − / + (mantener pulsado repite) para ajustar con precisión.
    private func sRow(_ label: String, _ lo: Int, _ hi: Int, _ get: @escaping () -> Int, _ set: @escaping (Int) -> Void, unit: String = "") {
        let row = UIView(); row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 40).isActive = true
        let lab = UILabel(); lab.text = label; lab.font = Theme.body(13); lab.textColor = Theme.text; lab.adjustsFontSizeToFitWidth = true; lab.minimumScaleFactor = 0.7
        let minus = StepButton(type: .custom); minus.setup("−")
        let plus = StepButton(type: .custom); plus.setup("+")
        let sl = UISlider(); sl.minimumValue = Float(lo); sl.maximumValue = Float(hi); sl.tintColor = Theme.acc
        let vt = UILabel(); vt.font = Theme.title(13, "Bold"); vt.textColor = Theme.acc; vt.textAlignment = .right
        for v in [lab, minus, plus, sl, vt] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; row.addSubview(v) }
        NSLayoutConstraint.activate([
            lab.leadingAnchor.constraint(equalTo: row.leadingAnchor), lab.widthAnchor.constraint(equalToConstant: 92), lab.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            minus.leadingAnchor.constraint(equalTo: lab.trailingAnchor, constant: 2), minus.widthAnchor.constraint(equalToConstant: 38), minus.heightAnchor.constraint(equalToConstant: 38), minus.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            vt.trailingAnchor.constraint(equalTo: row.trailingAnchor), vt.widthAnchor.constraint(equalToConstant: 56), vt.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            plus.trailingAnchor.constraint(equalTo: vt.leadingAnchor, constant: -4), plus.widthAnchor.constraint(equalToConstant: 38), plus.heightAnchor.constraint(equalToConstant: 38), plus.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            sl.leadingAnchor.constraint(equalTo: minus.trailingAnchor, constant: 6), sl.trailingAnchor.constraint(equalTo: plus.leadingAnchor, constant: -6), sl.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ])
        let stepBy: (Int) -> Void = { [weak self] d in set(min(hi, max(lo, get() + d))); self?.refresh() }
        minus.step = { stepBy(-1) }
        plus.step = { stepBy(1) }
        sl.addAction(.valueChanged) { [weak self, weak sl] in guard let sl = sl else { return }; set(Int(sl.value.rounded())); self?.refresh() }
        syncers.append { let v = min(hi, max(lo, get())); sl.value = Float(v); vt.text = String(v) + unit }
        stack.addArrangedSubview(row)
    }

    private func textButton(_ t: String, _ go: @escaping () -> Void) -> UIButton {
        let b = barButton(t, primary: false); b.addAction { go() }
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return b
    }

    private func setShape(_ m: Int) {
        if m != 0 {
            let b = view.bounds; let rot = Cutout.currentRot()
            let df = CutCfg.defaults(m)
            var nx = 50.0, nw = df.w, nh = df.h, ny = df.y
            if let sys = sysRect() {
                let l = Cutout.rectToLocal(sys, rot, b.width, b.height); let lw = Double(min(b.width, b.height))
                nx = min(100, max(0, Double(l.midX) / lw * 100))
                nw = max(df.w * 0.5, Double(l.width) + 4); nh = max(df.h * 0.5, Double(l.height) + 4)
                if m == 1 { nw = max(nw, nh); nh = nw }
                ny = CutCfg.attached(m) ? 0 : max(0, Double(l.minY) - 2)
            }
            for i in 0...1 { cfg.x[i] = nx; cfg.w[i] = nw; cfg.h[i] = nh; cfg.y[i] = ny }
        }
        cfg.mode = m
        rebuild()
    }

    private func rebuild() {
        let y = scroll.contentOffset.y
        buildBody()
        view.setNeedsLayout(); view.layoutIfNeeded()
        scroll.contentOffset = CGPoint(x: 0, y: y)
        refresh()
    }

    private func buildBody() {
        for v in stack.arrangedSubviews { stack.removeArrangedSubview(v); v.removeFromSuperview() }
        syncers.removeAll()
        let land = o == 1
        heading("FORMA")
        chips(CutCfg.names, { self.cfg.mode }, { self.setShape($0) })
        var hint: String
        if cfg.mode == 0 && sysRect() == nil { hint = "Este teléfono no da un recorte en esta orientación: elige una forma y se crea una zona virtual donde dibujar el aro." }
        else if cfg.mode == 0 { hint = "Se usa el recorte aproximado que da iOS. Arrastra en la franja visible o usa los sliders para centrar el aro sobre la cámara." }
        else { hint = "Arrastra en la franja visible hasta que el aro rodee la cámara, y afina con − / +." }
        hint += "\nEditando orientación " + (land ? "horizontal" : "vertical") + " (gira el teléfono para la otra)."
        note(hint)

        heading("POSICIÓN Y TAMAÑO")
        if cfg.mode == 0 {
            sRow("A lo largo", -120, 120, { Prefs.haloDx }, { Prefs.haloDx = $0 }, unit: " pt")
            sRow("Arriba/abajo", -120, 120, { Prefs.haloDy }, { Prefs.haloDy = $0 }, unit: " pt")
            sRow("Tamaño", 20, 100, { Prefs.haloSz }, { Prefs.haloSz = $0 }, unit: " %")
        } else {
            let oo = o
            let lwd = max(100, Int(min(view.bounds.width, view.bounds.height)))
            sRow("A lo largo", 0, lwd, { Int((self.cfg.x[oo] * Double(lwd) / 100).rounded()) }, { self.cfg.x[oo] = Double($0) * 100 / Double(lwd) }, unit: " pt")
            if !CutCfg.attached(cfg.mode) { sRow("Dist. al borde", 0, 120, { Int(self.cfg.y[oo]) }, { self.cfg.y[oo] = Double($0) }, unit: " pt") }
            sRow("Ancho", 6, 260, { Int(self.cfg.w[oo]) }, { self.cfg.w[oo] = Double($0) }, unit: " pt")
            if cfg.mode != 1 { sRow("Alto", 6, 90, { Int(self.cfg.h[oo]) }, { self.cfg.h[oo] = Double($0) }, unit: " pt") }
        }
        sRow("Separación", 0, 20, { self.cfg.gap }, { self.cfg.gap = $0 }, unit: " pt")
        sRow("Grosor", 1, 10, { self.cfg.thick }, { self.cfg.thick = $0 }, unit: " pt")

        heading("PULSO Y CONTADOR")
        chips(CutCfg.modes, { self.cfg.cmode }, { self.cfg.cmode = $0 })
        chips(["Se llena 1‑2‑3‑4", "Un tiempo a la vez"], { self.cfg.fill }, { self.cfg.fill = $0 })
        sRow("Tiempos/compás", 2, 8, { self.cfg.beats }, { self.cfg.beats = $0 })
        sRow("Intensidad", 20, 100, { self.cfg.inten }, { self.cfg.inten = $0 }, unit: " %")
        sRow("Tempo de prueba", 40, 240, { self.bpm }, { self.bpm = $0 }, unit: " bpm")
        chips(["Aro de acento", "Aro blanco"], { self.cfg.white ? 1 : 0 }, { self.cfg.white = $0 == 1 })

        heading("PRUEBAS")
        let r = UIStackView(); r.axis = .horizontal; r.spacing = 8; r.distribution = .fillEqually
        r.addArrangedSubview(textButton("Probar «ENTRA»") { [weak self] in
            guard let s = self else { return }
            s.entraT0 = CACurrentMediaTime()
            if !s.cfg.counter { s.cfg.cmode = 2; s.refresh() }
        })
        r.addArrangedSubview(textButton("Restablecer") { [weak self] in
            guard let s = self else { return }
            s.cfg = CutCfg(); Prefs.haloDx = 0; Prefs.haloDy = 0; s.rebuild()
        })
        stack.addArrangedSubview(r)
        note("La app nunca dibuja dentro del recorte, solo alrededor. Sin guardar no cambia nada (salvo el ajuste del modo automático, que se aplica al mover).")
        syncers.forEach { $0() }
    }
}
