import UIKit

/// Una línea de letra con la decoración de cada estilo (Escenario / Panel / Minimal).
final class LineView: UIView {
    let label = UILabel()
    private let grad = CAGradientLayer()
    private let bar = CALayer()
    private let top = CALayer()
    private let bot = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.numberOfLines = 0
        addSubview(label)
        layer.insertSublayer(grad, at: 0)
        layer.addSublayer(bar)
        layer.addSublayer(top)
        layer.addSublayer(bot)
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    func decorate(theme: String, current: Bool, acc: UIColor) {
        grad.isHidden = true; bar.isHidden = true; top.isHidden = true; bot.isHidden = true
        guard current else { return }
        if theme == "a" {
            grad.isHidden = false; bar.isHidden = false
            grad.colors = [acc.withAlphaComponent(0.28).cgColor, acc.withAlphaComponent(0).cgColor]
            bar.backgroundColor = acc.cgColor
        } else if theme == "b" {
            top.isHidden = false; bot.isHidden = false
            top.backgroundColor = acc.withAlphaComponent(0.7).cgColor
            bot.backgroundColor = acc.withAlphaComponent(0.7).cgColor
            grad.isHidden = false
            grad.colors = [UIColor(white: 1, alpha: 0.10).cgColor, UIColor(white: 1, alpha: 0.02).cgColor]
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let padL: CGFloat = 14, padR: CGFloat = 14
        label.frame = CGRect(x: padL, y: 4, width: bounds.width - padL - padR, height: bounds.height - 8)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        grad.frame = bounds
        bar.frame = CGRect(x: 0, y: 0, width: 4, height: bounds.height)
        top.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 1.5)
        bot.frame = CGRect(x: 0, y: bounds.height - 1.5, width: bounds.width, height: 1.5)
        CATransaction.commit()
    }
}

/// Escenario: visor de letras a pantalla completa (incluida la zona del notch) con fondo animado,
/// cuenta regresiva, seguimiento de frase y metrónomo.
final class StageVC: UIViewController {
    private let eng = StageEngine()
    private let bg = BackgroundView()
    private let content = UIView()
    private let titleL = UILabel()
    private let artistL = UILabel()
    private let secL = UILabel()
    private let fx = CutFx()
    private var cutR: CGRect?
    private var lastSecKey = -1
    private let chipBox = UIView()
    private var chips: [UIButton] = []
    private let lyrics = UIView()
    private let scroll = UIScrollView()
    private var views: [Int: LineView] = [:]
    private var secLabels: [UILabel] = []
    private let footPill = UILabel()
    private let nextL = UILabel()
    private let cdBox = UIView()
    private let cdNum = UILabel()
    private let cdTxt = UILabel()
    private let emptyL = UILabel()
    private let beatBar = UIView()
    private let fpsL = UILabel()
    private let progressTrack = UIView()
    private let progressFill = UIView()
    private let progressThumb = UIView()
    private var scrubbing = false
    private let ctrl = UIView()
    private var btns: [IconBtn] = []
    private let btnAa = UIButton(type: .custom)
    private let btnSetlist = UIButton(type: .custom)
    private var setlistSheet: SetlistSheet?
    private var link: CADisplayLink?
    private var vw = Prefs.vw
    private var look = Prefs.look
    private var loadedId = -1
    private var loadedHash = ""
    private var paintedN = -1
    private var cdShown = -2
    private var dragAcc: CGFloat = 0
    private var accent = Theme.acc
    private var frames = 0
    private var fpsT = 0.0
    private var measureT = 0.0
    private var measureN = 0

    private let SZ: [CGFloat] = [20, 26, 32, 40, 50, 64]
    private let BR: [CGFloat] = [1, 0.75, 0.55, 0.35]
    private let PV: [CGFloat] = [0.12, 0.27, 0.4, 0.52]

    override var prefersStatusBarHidden: Bool { return true }
    override var prefersHomeIndicatorAutoHidden: Bool { return true }
    override var preferredStatusBarStyle: UIStatusBarStyle { return .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black
        extendedLayoutIncludesOpaqueBars = true
        edgesForExtendedLayout = .all
        view.addSubview(bg)
        view.addSubview(fx)
        view.addSubview(content)
        content.addSubview(lyrics)
        lyrics.clipsToBounds = true
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceVertical = false
        scroll.isHidden = true
        lyrics.addSubview(scroll)
        lyrics.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragLyrics(_:))))

        titleL.font = Theme.title(20, "Bold")
        titleL.textColor = accent
        titleL.adjustsFontSizeToFitWidth = true
        titleL.minimumScaleFactor = 0.6
        content.addSubview(titleL)
        artistL.font = Theme.title(13, "SemiBold"); artistL.textColor = accent; artistL.alpha = 0.75; artistL.lineBreakMode = .byTruncatingTail; artistL.isHidden = true
        content.addSubview(artistL)
        secL.font = Theme.title(11, "Bold")
        secL.textColor = UIColor.black
        secL.textAlignment = .center
        secL.layer.cornerRadius = 9
        secL.layer.masksToBounds = true
        secL.isHidden = true
        content.addSubview(secL)
        content.addSubview(chipBox)

        footPill.font = Theme.title(13, "Bold")
        footPill.textAlignment = .center
        footPill.layer.cornerRadius = 11
        footPill.layer.masksToBounds = true
        content.addSubview(footPill)
        nextL.font = Theme.title(14, "SemiBold")
        nextL.textColor = Theme.dim
        nextL.textAlignment = .right
        content.addSubview(nextL)

        cdBox.backgroundColor = UIColor(white: 0, alpha: 0.55)
        cdBox.layer.cornerRadius = 14
        cdBox.isHidden = true
        cdNum.font = Theme.title(28, "Bold")
        cdNum.textAlignment = .center
        cdNum.textColor = UIColor.white
        cdTxt.font = Theme.title(15, "Bold")
        cdTxt.textAlignment = .left
        cdTxt.adjustsFontSizeToFitWidth = true
        cdBox.addSubview(cdNum)
        cdBox.addSubview(cdTxt)
        content.addSubview(cdBox)

        emptyL.numberOfLines = 0
        emptyL.textAlignment = .center
        emptyL.textColor = Theme.dim
        emptyL.font = Theme.body(17)
        content.addSubview(emptyL)

        beatBar.alpha = 0
        content.addSubview(beatBar)
        fpsL.font = Theme.body(11)
        fpsL.textColor = Theme.ok
        content.addSubview(fpsL)

        // Barra de avance
        progressTrack.backgroundColor = UIColor(white: 1, alpha: 0.18)
        progressTrack.layer.cornerRadius = 2
        content.addSubview(progressTrack)
        progressFill.layer.cornerRadius = 2
        progressTrack.addSubview(progressFill)
        progressThumb.backgroundColor = UIColor.white
        progressThumb.layer.cornerRadius = 6
        progressTrack.addSubview(progressThumb)
        let panProg = UIPanGestureRecognizer(target: self, action: #selector(scrubProgress(_:)))
        progressTrack.addGestureRecognizer(panProg)
        let tapProg = UITapGestureRecognizer(target: self, action: #selector(tapProgress(_:)))
        progressTrack.addGestureRecognizer(tapProg)
        progressTrack.isUserInteractionEnabled = true

        content.addSubview(ctrl)
        let kinds: [IconBtn.Kind] = [.prevSong, .up, .play, .down, .nextSong]
        let acts: [Selector] = [#selector(prevSong), #selector(prevLine), #selector(playTap), #selector(nextLine), #selector(nextSong)]
        for i in 0..<kinds.count {
            let b = IconBtn(kind: kinds[i])
            b.addTarget(self, action: acts[i], for: .touchUpInside)
            ctrl.addSubview(b)
            btns.append(b)
        }
        let up = UILongPressGestureRecognizer(target: self, action: #selector(prevSec(_:)))
        btns[1].addGestureRecognizer(up)
        let dn = UILongPressGestureRecognizer(target: self, action: #selector(nextSec(_:)))
        btns[3].addGestureRecognizer(dn)

        for (b, t) in [(btnAa, "Aa"), (btnSetlist, "☰")] {
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = Theme.title(18, "Bold")
            b.setTitleColor(UIColor.white, for: .normal)
            b.backgroundColor = UIColor(white: 1, alpha: 0.14)
            b.layer.cornerRadius = 10
            content.addSubview(b)
        }
        btnAa.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        btnSetlist.addTarget(self, action: #selector(openSetlist), for: .touchUpInside)

        NotificationCenter.default.addObserver(self, selector: #selector(storeChanged), name: .storeChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(prefsChanged), name: .prefsChanged, object: nil)
        applyPrefs()
        reloadSong(force: true)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = true
        Metronome.shared.prepare()
        Hub.shared.target = self
        applyPrefs()
        reloadSong(force: false)
        link = CADisplayLink(target: self, selector: #selector(tickFrame(_:)))
        link?.add(to: .main, forMode: .common)
        setNeedsStatusBarAppearanceUpdate()
        if #available(iOS 11.0, *) { setNeedsUpdateOfHomeIndicatorAutoHidden() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if Hub.shared.target === self { Hub.shared.target = nil }
        eng.pause()
        link?.invalidate()
        link = nil
        UIApplication.shared.isIdleTimerDisabled = false
        setlistSheet?.dismiss(); setlistSheet = nil
    }

    @objc private func openSetlist() {
        let sheet = SetlistSheet(currentSongId: loadedId) { [weak self] songId in
            self?.setlistSheet = nil
            Store.shared.setCurrent(songId)
        }
        setlistSheet = sheet
        sheet.show(in: view)
    }

    // MARK: datos

    @objc private func storeChanged() { if isViewLoaded { reloadSong(force: false) } }

    @objc private func prefsChanged() {
        if isViewLoaded { applyPrefs(); rebuild(animated: false) }
    }

    private func applyPrefs() {
        vw = Prefs.vw
        look = Prefs.look
        bg.look = look
        bg.lite = Prefs.lite
        fpsL.isHidden = !Prefs.showFPS
        accent = look.cyc == 1 && !Prefs.lite ? Anim.cycleAccent(look.pal) : Color.hex(look.acc)
        content.alpha = BR[max(0, min(3, vw.br))]
        for b in btns { b.restyle() }
        for b in [btnAa, btnSetlist] {
            switch look.th {
            case "b": b.backgroundColor = UIColor(white: 0, alpha: 0.35); b.layer.cornerRadius = 3; b.layer.borderWidth = 1.5; b.layer.borderColor = Theme.line.cgColor
            case "c": b.backgroundColor = UIColor.clear; b.layer.cornerRadius = 0; b.layer.borderWidth = 0
            default: b.backgroundColor = UIColor(white: 1, alpha: 0.14); b.layer.cornerRadius = 10; b.layer.borderWidth = 0
            }
        }
        fx.cfg = Prefs.cutCfg; fx.beatsOn = vw.mt == 1 || vw.mt == 3; fx.waveOn = Prefs.cutSec; fx.lite = Prefs.lite; fx.accent = accent; fx.setNeedsDisplay()
        view.setNeedsLayout()
    }

    private func reloadSong(force: Bool) {
        let store = Store.shared
        let list = store.stageSongs
        var s = store.song(store.lib.cur).flatMap { song in list.contains(where: { $0.id == song.id }) ? song : nil }
        if s == nil { s = list.first }
        let h = s.map { Merge.sh($0) } ?? ""
        if !force && s?.id == loadedId && h == loadedHash { return }
        loadedId = s?.id ?? -1
        loadedHash = h
        eng.load(s)
        paintedN = -1
        rebuild(animated: false)
    }

    // MARK: controles

    @objc private func playTap() {
        eng.toggle()
        paintedN = -1
        updatePlayUI()
        rebuild(animated: false)
    }

    @objc private func prevLine() { eng.step(-1); paintedN = -1; rebuild(animated: true) }
    @objc private func nextLine() { eng.step(1); paintedN = -1; rebuild(animated: true) }
    @objc private func prevSec(_ g: UILongPressGestureRecognizer) { if g.state == .began { eng.goSec(-1); paintedN = -1; rebuild(animated: true) } }
    @objc private func nextSec(_ g: UILongPressGestureRecognizer) { if g.state == .began { eng.goSec(1); paintedN = -1; rebuild(animated: true) } }
    @objc private func prevSong() { goSong(-1) }
    @objc private func nextSong() { goSong(1) }

    private func goSong(_ d: Int) {
        let list = Store.shared.stageSongs
        guard let i = list.firstIndex(where: { $0.id == loadedId }) else { if let f = list.first { Store.shared.setCurrent(f.id) }; return }
        let j = i + d
        guard j >= 0 && j < list.count else { return }
        Store.shared.setCurrent(list[j].id)
    }


    @objc private func openSettings() {
        let vc = AppearanceVC(stageOnly: true)
        let nav = UINavigationController(rootViewController: vc)
        vc.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Listo", style: .done, target: self, action: #selector(closeSettings))
        nav.modalPresentationStyle = .overFullScreen
        present(nav, animated: true, completion: nil)
    }

    @objc private func closeSettings() { dismiss(animated: true, completion: nil) }

    private func updatePlayUI() {
        btns[2].kind = eng.playing ? .pause : .play
        btns[2].active = eng.playing
        footPill.text = eng.playing ? "AUTO" : "PAUSA"
        footPill.backgroundColor = eng.playing ? accent : UIColor(white: 1, alpha: 0.16)
        footPill.textColor = eng.playing ? UIColor.black : UIColor.white
    }

    // MARK: cuadro a cuadro

    @objc private func tickFrame(_ l: CADisplayLink) {
        bg.tick()
        if look.cyc == 1 && !Prefs.lite {
            accent = Anim.cycleAccent(look.pal)
            titleL.textColor = accent
            if frames % 3 == 0 { updatePlayUI() }
        }
        if eng.tick() { paintedN = -1; rebuild(animated: true) }
        updateProgress()
        // fraseo
        if vw.ph == 1, let lv = views[eng.line], eng.playing {
            let words = eng.text(eng.line).split(separator: " ").count
            let n = eng.painted(words: words)
            if n != paintedN { paintedN = n; paintLine(lv, upTo: n) }
        }
        // cuenta regresiva
        if let c = eng.countdown() {
            if c.n != cdShown { cdShown = c.n; cdNum.text = String(c.n); cdTxt.text = c.label; cdTxt.textColor = accent; fromCut() }
            cdBox.isHidden = false
            fx.count(c.n, total: 4)
            secL.alpha = 0
        } else {
            fx.count(0, total: 4)
            if !cdBox.isHidden { cdBox.isHidden = true; cdShown = -2; secL.alpha = 1 }
        }
        fx.playing = eng.playing
        // metrónomo
        if let b = eng.newBeat() {
            let bpb = Prefs.cutCfg.beats
            let acc = b % bpb == 0
            fx.beat(pos: b % bpb, beats: bpb, sec: eng.beat)
            if vw.mt == 2 || vw.mt == 3 { Metronome.shared.click(accent: acc) }
            if vw.mt == 4 && acc { Metronome.shared.vibrate() }
            if (vw.mt == 1 || vw.mt == 3) && !(fx.cut != nil && fx.cfg.cmode != 0) {
                beatBar.backgroundColor = acc ? UIColor.white : accent
                beatBar.alpha = 1
                UIView.animate(withDuration: eng.beat * 0.6, delay: 0, options: [.allowUserInteraction], animations: { self.beatBar.alpha = 0 }, completion: nil)
            }
        }
        if look.bpm == 1 && !Prefs.lite && eng.playing { bg.pulse = CGFloat(0.7 + 0.3 * (1 - eng.beatPhase())) } else if bg.pulse != 1 { bg.pulse = 1 }
        if fx.active && (frames % 2 == 0 || !Prefs.lite) { fx.setNeedsDisplay() }
        // FPS
        frames += 1
        let now = CACurrentMediaTime()
        if fpsT == 0 { fpsT = now; measureT = now }
        if now - fpsT >= 1 {
            let f = Double(frames) / (now - fpsT)
            if Prefs.showFPS { fpsL.text = String(format: "%.0f FPS%@", f, Prefs.lite ? " · ligero" : ""); fpsL.sizeToFit() }
            if Prefs.perf == "auto" && !Prefs.slow && look.fx == 1 && !Prefs.lite && now - measureT > 4 {
                measureN += 1
                if f < 24 { Prefs.slow = true }
            }
            frames = 0; fpsT = now
        }
    }

    // MARK: construcción de la letra

    private func lineFont(_ cur: Bool, _ s: CGFloat) -> UIFont {
        let base = SZ[max(0, min(5, vw.sz - 1))] * scale
        return Theme.title((cur ? base : base * 0.7) * s, cur ? "Bold" : "SemiBold")
    }

    private var scale: CGFloat {
        let m = min(view.bounds.width, view.bounds.height)
        return max(0.9, min(1.9, m / 390))
    }

    private var align: NSTextAlignment { return vw.al == 0 ? .left : (vw.al == 2 ? .right : .center) }

    private func attr(_ text: String, _ font: UIFont, _ color: UIColor, paintN: Int = 0) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.alignment = align
        p.lineBreakMode = vw.fit == 1 ? .byWordWrapping : .byTruncatingTail
        let base: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: p]
        let out = NSMutableAttributedString(string: text, attributes: base)
        if paintN > 0 {
            let ns = text as NSString
            var ends = [Int]()
            var inWord = false
            for i in 0..<ns.length {
                let c = ns.character(at: i)
                let sp = c == 32 || c == 10 || c == 9
                if !sp { inWord = true } else if inWord { inWord = false; ends.append(i) }
            }
            if inWord { ends.append(ns.length) }
            if !ends.isEmpty {
                let end = ends[min(paintN, ends.count) - 1]
                out.addAttribute(.foregroundColor, value: accent, range: NSRange(location: 0, length: end))
            }
        }
        return out
    }

    private func paintLine(_ lv: LineView, upTo n: Int) {
        lv.label.attributedText = attr(eng.text(eng.line), lv.label.font ?? lineFont(true, 1), curColor(), paintN: n)
    }

    private func curColor() -> UIColor { return UIColor.white }

    private func otherColor() -> UIColor {
        if look.th == "c" { return UIColor(red: 0.227, green: 0.227, blue: 0.227, alpha: 1) }
        return vw.dim == 1 ? UIColor(white: 1, alpha: 0.38) : UIColor(white: 0.87, alpha: 1)
    }

    private func height(_ t: String, _ f: UIFont, _ w: CGFloat) -> CGFloat {
        let r = (t.isEmpty ? " " : t as NSString).boundingRect(with: CGSize(width: w, height: 10000), options: [.usesLineFragmentOrigin], attributes: [.font: f], context: nil)
        return ceil(r.height) + 10
    }

    private func clearLines() {
        for (_, v) in views { v.removeFromSuperview() }
        views = [:]
        for l in secLabels { l.removeFromSuperview() }
        secLabels = []
    }

    private func rebuild(animated: Bool) {
        guard isViewLoaded else { return }
        titleL.text = (eng.song?.t ?? "").uppercased()
        titleL.textColor = accent
        let kern = NSAttributedString(string: titleL.text ?? "", attributes: [.font: titleL.font as Any, .foregroundColor: accent, .kern: 1.5])
        titleL.attributedText = kern
        artistL.text = eng.song?.a ?? ""; artistL.textColor = accent
        view.setNeedsLayout()
        updatePlayUI()
        rebuildChips()
        let empty = eng.flat.isEmpty
        emptyL.isHidden = !empty
        if empty {
            emptyL.text = Store.shared.lib.songs.isEmpty ? "No hay canciones.\nAgrega una en BIBLIOTECA (botón ＋)." : (eng.song == nil ? "Elige una canción en BIBLIOTECA." : "Esta canción todavía no tiene letra.\nEscríbela en BIBLIOTECA.")
        }
        // siguiente
        let list = Store.shared.stageSongs
        if let i = list.firstIndex(where: { $0.id == loadedId }), eng.sec >= max(0, eng.secCount - 1) {
            nextL.text = i + 1 < list.count ? "SIGUIENTE: " + list[i + 1].t : "FIN DEL SETLIST"
        } else { nextL.text = "" }
        layoutLyrics(animated: animated)
        if eng.playing && vw.ph == 1 { paintedN = -1 }
        secL.text = eng.secCount > 0 ? eng.secName(eng.line) + " · " + String(eng.sec + 1) + "/" + String(eng.secCount) : ""
        let key = loadedId * 1000 + eng.sec
        if lastSecKey >= 0 && key != lastSecKey && lastSecKey / 1000 == loadedId { fx.wave() }
        lastSecKey = key
        Hub.shared.beat(force: false)
    }

    private func rebuildChips() {
        for c in chips { c.removeFromSuperview() }
        chips = []
        guard eng.secCount > 0 else { return }
        let start = (eng.sec / 4) * 4
        for s in start..<min(eng.secCount, start + 4) {
            let b = UIButton(type: .custom)
            let on = s == eng.sec
            b.setTitle(eng.song?.secs[s].n, for: .normal)
            b.titleLabel?.font = Theme.title(13, "Bold")
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.6
            b.tag = s
            b.setTitleColor(on ? UIColor.black : UIColor(white: 1, alpha: 0.75), for: .normal)
            b.backgroundColor = on ? accent : UIColor(white: 1, alpha: look.th == "c" ? 0.06 : 0.14)
            b.layer.cornerRadius = look.th == "b" ? 4 : 13
            b.addTarget(self, action: #selector(chipTap(_:)), for: .touchUpInside)
            chipBox.addSubview(b)
            chips.append(b)
        }
        layoutChips()
    }

    @objc private func chipTap(_ b: UIButton) {
        eng.go(eng.firstLine(of: b.tag))
        paintedN = -1
        rebuild(animated: true)
    }

    private func layoutChips() {
        let n = chips.count
        guard n > 0 else { return }
        let gap: CGFloat = 6
        let w = (chipBox.bounds.width - gap * CGFloat(n - 1)) / CGFloat(n)
        for (i, c) in chips.enumerated() { c.frame = CGRect(x: CGFloat(i) * (w + gap), y: 0, width: w, height: chipBox.bounds.height) }
    }

    private func layoutLyrics(animated: Bool) {
        let area = lyrics.bounds
        guard area.width > 10, area.height > 10 else { return }
        if eng.flat.isEmpty { clearLines(); scroll.isHidden = true; return }
        if vw.un == 1 { layoutUniform(area, animated: animated) } else { layoutFocus(area, animated: animated) }
    }

    private func style(_ lv: LineView, _ i: Int, cur: Bool, font: UIFont) {
        lv.label.attributedText = attr(eng.text(i), font, cur ? curColor() : otherColor())
        lv.label.font = font
        lv.decorate(theme: look.th, current: cur, acc: accent)
        if !vw.fit.boolValue { lv.label.numberOfLines = 1; lv.label.lineBreakMode = .byTruncatingTail } else { lv.label.numberOfLines = 0 }
    }

    /// Título a la izquierda; el artista a su lado solo si cabe (si es largo termina en «…»; en pantallas chicas se oculta).
    private func placeTitle(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) {
        let art = eng.song?.a ?? ""
        let nat = ((titleL.text ?? "") as NSString).size(withAttributes: [.font: Theme.title(20, "Bold"), .kern: 1.5]).width + 6
        let room = w - nat - 10
        if !titleL.isHidden && !art.isEmpty && room >= 70 && nat < w {
            titleL.frame = CGRect(x: x, y: y, width: nat, height: h)
            artistL.frame = CGRect(x: x + nat + 10, y: y, width: room, height: h); artistL.isHidden = false
        } else { titleL.frame = CGRect(x: x, y: y, width: w, height: h); artistL.isHidden = true }
    }

    private func layoutFocus(_ area: CGRect, animated: Bool) {
        scroll.isHidden = true
        // Ocultar todos los secLabels existentes; se reutilizarán abajo en lugar de crear nuevos.
        for l in secLabels { l.isHidden = true }
        var secLabelIdx = 0
        let w = area.width - 28
        // auto-ajuste: baja el tamaño hasta que la línea actual cabe en 2 renglones (mínimo 0.6)
        var s: CGFloat = 1
        if vw.fit == 1 {
            let t = eng.text(eng.line)
            while s > 0.6 {
                let f = lineFont(true, s)
                if height(t, f, w) <= f.lineHeight * 2.3 + 10 { break }
                s -= 0.05
            }
        }
        let first = max(0, eng.line - vw.pv)
        var items: [(i: Int, y: CGFloat, h: CGFloat, tag: Bool)] = []
        var heights: [Int: CGFloat] = [:]
        var i = first
        var y: CGFloat = 0
        while i < eng.flat.count && y < area.height * 1.6 {
            let cur = i == eng.line
            let f = lineFont(cur, s)
            let h = vw.fit == 1 ? height(eng.text(i), f, w) : f.lineHeight + 10
            heights[i] = h
            let tg = eng.flat[i].idx == 0 || i == first
            if tg { y += 22 }
            items.append((i, y, h, tg))
            y += h + 6
            i += 1
        }
        // la línea actual queda fija a una altura según las líneas de contexto
        let frac: CGFloat = [0.14, 0.22, 0.3, 0.38][max(0, min(3, vw.pv))]   // letra anclada arriba
        let curY = items.first { $0.i == eng.line }?.y ?? 0
        let curH = heights[eng.line] ?? 0
        let shift = area.height * frac - (curY + curH / 2)
        var keep = Set<Int>()
        for it in items {
            let fy = it.y + shift
            if fy + it.h < -10 || fy > area.height + 10 { continue }
            keep.insert(it.i)
            let cur = it.i == eng.line
            if it.tag {
                let tl: UILabel
                if secLabelIdx < secLabels.count {
                    tl = secLabels[secLabelIdx]
                    tl.isHidden = false
                } else {
                    tl = UILabel()
                    lyrics.addSubview(tl)
                    secLabels.append(tl)
                }
                secLabelIdx += 1
                tl.text = eng.secName(it.i).uppercased()
                tl.font = Theme.title(12, "Bold"); tl.textColor = accent; tl.alpha = cur ? 0.95 : 0.6
                tl.textAlignment = vw.al == 0 ? .left : (vw.al == 2 ? .right : .center)
                tl.frame = CGRect(x: 14, y: fy - 22, width: area.width - 28, height: 20)
            }
            let font = lineFont(cur, s)
            let target = CGRect(x: 0, y: fy, width: area.width, height: it.h)
            var lv = views[it.i]
            let isNew = lv == nil
            if lv == nil { lv = LineView(); lyrics.addSubview(lv!); views[it.i] = lv; lv!.frame = target; lv!.alpha = 0 }
            style(lv!, it.i, cur: cur, font: font)
            if animated && !isNew {
                UIView.animate(withDuration: 0.18, animations: { lv!.frame = target; lv!.alpha = 1 })
            } else if animated {
                UIView.animate(withDuration: 0.18, animations: { lv!.alpha = 1 })
                lv!.frame = target
            } else { lv!.frame = target; lv!.alpha = 1 }
        }
        for (k, v) in views where !keep.contains(k) { v.removeFromSuperview(); views[k] = nil }
    }

    private func layoutUniform(_ area: CGRect, animated: Bool) {
        for (_, v) in views { v.removeFromSuperview() }
        views = [:]
        for l in secLabels { l.removeFromSuperview() }
        secLabels = []
        scroll.isHidden = false
        scroll.frame = area
        let w = area.width - 28
        var y: CGFloat = 8
        var curTop: CGFloat = 0
        var lastSec = -1
        let f = lineFont(true, 1)
        for i in 0..<eng.flat.count {
            let sc = eng.flat[i].sec
            if sc != lastSec {
                lastSec = sc
                let l = UILabel()
                l.text = eng.secName(i)
                l.font = Theme.title(13, "Bold")
                l.textColor = accent
                l.frame = CGRect(x: 14, y: y + 6, width: w, height: 18)
                scroll.addSubview(l)
                secLabels.append(l)
                y += 28
            }
            let h = height(eng.text(i), f, w)
            let lv = LineView()
            lv.frame = CGRect(x: 0, y: y, width: area.width, height: h)
            style(lv, i, cur: i == eng.line, font: f)
            scroll.addSubview(lv)
            views[i] = lv
            if i == eng.line { curTop = y }
            y += h + 4
        }
        scroll.contentSize = CGSize(width: area.width, height: y + area.height)
        let off = max(0, curTop - area.height * PV[max(0, min(3, vw.pv))])
        scroll.setContentOffset(CGPoint(x: 0, y: off), animated: animated)
    }

    // MARK: disposición

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let b = view.bounds
        bg.frame = b
        content.frame = b
        let ins = view.window?.safeAreaInsets ?? view.safeAreaInsets
        let m: CGFloat = 16
        let left = max(ins.left, 0) + m, right = b.width - max(ins.right, 0) - m
        fx.frame = b
        let rot = Cutout.currentRot()
        let cut = Cutout.resolve(Prefs.cutCfg, sys: Cutout.rect(in: b, safe: ins), rot: rot, W: b.width, H: b.height)
        cutR = cut
        fx.rot = rot
        fx.cut = cut
        let bw: CGFloat = 46, bh: CGFloat = 34
        let btnLeft = right - bw
        let setlistLeft = right - bw * 2 - 6   // botón setlist a la izquierda de Aa
        // Con recorte arriba (notch, isla): título a un lado, sección al otro y el fondo llega hasta arriba.
        var strip = false
        if Prefs.cutFit, let c = cut, c.minX - 8 - left >= 60, btnLeft - 8 - (c.maxX + 8) >= 0 { strip = true }
        bg.origin = (cut != nil && Prefs.cutBg) ? CGPoint(x: cut!.midX / b.width, y: cut!.midY / b.height) : nil
        let showHdr = vw.hdr == 1
        titleL.isHidden = !showHdr
        artistL.isHidden = true
        chipBox.isHidden = !showHdr
        let topY: CGFloat
        let rowH: CGFloat
        if strip, let c = cut {
            topY = 4
            rowH = max(bh, c.maxY + 4 - topY)
            let by = topY + (rowH - bh) / 2
            btnAa.frame = CGRect(x: btnLeft, y: by, width: bw, height: bh)
            btnSetlist.frame = CGRect(x: setlistLeft, y: by, width: bw, height: bh)
            placeTitle(x: left, y: topY, w: c.minX - 8 - left, h: rowH)
            let sx = c.maxX + 8
            let room = setlistLeft - 8 - sx
            secL.isHidden = !(showHdr && eng.secCount > 0 && room >= 40)
            secL.backgroundColor = accent
            secL.frame = CGRect(x: sx, y: topY + (rowH - 24) / 2, width: min(130, max(0, room)), height: 24)
        } else {
            topY = ins.top + 8
            rowH = bh
            btnAa.frame = CGRect(x: btnLeft, y: topY, width: bw, height: bh)
            btnSetlist.frame = CGRect(x: setlistLeft, y: topY, width: bw, height: bh)
            placeTitle(x: left, y: topY, w: max(60, setlistLeft - left - 8), h: bh)
            secL.isHidden = true
        }
        var lyTop = topY + rowH + 6
        if showHdr {
            chipBox.frame = CGRect(x: left, y: lyTop, width: right - left, height: 28)
            layoutChips()
            lyTop += 28 + 10
        }
        let botInset = view.safeAreaInsets.bottom
        let ctrlH: CGFloat = 54
        ctrl.frame = CGRect(x: left, y: b.height - botInset - ctrlH - 8, width: right - left, height: ctrlH)
        let bwid = (ctrl.bounds.width - 8 * 4) / 5
        for (i, bt) in btns.enumerated() { bt.frame = CGRect(x: CGFloat(i) * (bwid + 8), y: 0, width: bwid, height: ctrlH) }
        let showF = vw.ftr == 1
        footPill.isHidden = !showF
        nextL.isHidden = !showF
        // Reservar espacio para la barra de avance (4px + 6px margen superior + 6px margen inferior = 16px)
        var lyBottom = ctrl.frame.minY - 8 - 4 - 6
        if showF {
            footPill.frame = CGRect(x: left, y: lyBottom - 24, width: 70, height: 24)
            nextL.frame = CGRect(x: left + 78, y: lyBottom - 24, width: right - left - 78, height: 24)
            lyBottom -= 32
        }
        lyrics.frame = CGRect(x: max(ins.left, 0), y: lyTop, width: b.width - max(ins.left, 0) - max(ins.right, 0), height: max(40, lyBottom - lyTop))
        scroll.frame = lyrics.bounds
        emptyL.frame = CGRect(x: left, y: lyrics.frame.midY - 60, width: right - left, height: 120)
        // Conteo ENTRA compacto: ocupa el lugar de la sección (junto al recorte) o una pastilla arriba de la letra
        let cdw: CGFloat = 150, cdh: CGFloat = 34
        if strip, let c = cut {
            cdBox.frame = CGRect(x: c.maxX + 8, y: topY + (rowH - cdh) / 2, width: min(cdw, btnLeft - 8 - (c.maxX + 8)), height: cdh)
        } else {
            cdBox.frame = CGRect(x: b.midX - cdw / 2, y: lyTop + 4, width: cdw, height: cdh)
        }
        cdNum.frame = CGRect(x: 8, y: 0, width: 34, height: cdh)
        cdTxt.frame = CGRect(x: 44, y: 0, width: max(10, cdBox.bounds.width - 50), height: cdh)
        cdNum.textAlignment = .center
        beatBar.frame = CGRect(x: 0, y: 0, width: b.width, height: 4)
        fpsL.frame = CGRect(x: left, y: b.height - botInset - 2 - 12, width: 120, height: 12)
        // Barra de avance: encima de los controles, ancho completo del área de letra
        let progH: CGFloat = 4
        let progY = ctrl.frame.minY - progH - 6
        progressTrack.frame = CGRect(x: left, y: progY, width: right - left, height: progH)
        progressTrack.layer.cornerRadius = progH / 2
        updateProgress()
        layoutLyrics(animated: false)
    }

    /// El número de «ENTRA» aparece con un fundido suave, sin viajar por la pantalla.
    private func fromCut() {
        cdBox.layer.removeAllAnimations()
        guard !Prefs.lite else { cdBox.transform = .identity; cdBox.alpha = 1; return }
        let d = min(0.7, max(0.25, eng.beat * 0.7))
        cdBox.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        cdBox.alpha = 0
        UIView.animate(withDuration: d, delay: 0, options: [.curveEaseOut], animations: { self.cdBox.transform = .identity; self.cdBox.alpha = 1 }, completion: nil)
    }

    // MARK: barra de avance

    private func progressDuration() -> Double {
        guard !eng.flat.isEmpty else { return 0 }
        for i in stride(from: eng.flat.count - 1, through: 0, by: -1) {
            if let t = eng.ts[i] { return t + eng.beat * 4 }
        }
        return Double(eng.flat.count) * 4 * eng.beat
    }

    private func updateProgress() {
        let dur = progressDuration()
        guard dur > 0, !scrubbing else { return }
        let frac = CGFloat(min(1, max(0, eng.elapsed() / dur)))
        let tw = progressTrack.bounds.width
        progressFill.frame = CGRect(x: 0, y: 0, width: tw * frac, height: progressTrack.bounds.height)
        progressFill.backgroundColor = accent
        let tx = max(0, min(tw - 12, tw * frac - 6))
        progressThumb.frame = CGRect(x: tx, y: (progressTrack.bounds.height - 12) / 2, width: 12, height: 12)
        progressThumb.isHidden = !eng.playing
    }

    private func scrubTo(fraction: CGFloat) {
        let dur = progressDuration()
        guard dur > 0 else { return }
        let frac = max(0, min(1, fraction))
        let target = eng.flat.indices.min(by: { abs(eng.timeOf($0) - frac * dur) < abs(eng.timeOf($1) - frac * dur) }) ?? 0
        eng.go(target)
        paintedN = -1
        // actualizar fill manualmente mientras scrub
        let tw = progressTrack.bounds.width
        progressFill.frame = CGRect(x: 0, y: 0, width: tw * frac, height: progressTrack.bounds.height)
        progressFill.backgroundColor = accent
        let tx = max(0, min(tw - 12, tw * frac - 6))
        progressThumb.frame = CGRect(x: tx, y: (progressTrack.bounds.height - 12) / 2, width: 12, height: 12)
        rebuild(animated: true)
    }

    @objc private func tapProgress(_ g: UITapGestureRecognizer) {
        let x = g.location(in: progressTrack).x
        scrubTo(fraction: x / max(1, progressTrack.bounds.width))
    }

    @objc private func scrubProgress(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            scrubbing = true
            progressThumb.isHidden = false
        case .changed:
            let x = g.location(in: progressTrack).x
            scrubTo(fraction: x / max(1, progressTrack.bounds.width))
        case .ended, .cancelled:
            scrubbing = false
        default: break
        }
    }

    /// Arrastrar la letra en modo por línea: cada ~46 pt cambia de línea (arriba = siguiente).
    @objc private func dragLyrics(_ g: UIPanGestureRecognizer) {
        guard scroll.isHidden else { return }
        switch g.state {
        case .began: dragAcc = 0
        case .changed:
            dragAcc += g.translation(in: lyrics).y; g.setTranslation(.zero, in: lyrics)
            while dragAcc <= -46 { dragAcc += 46; eng.step(1); paintedN = -1; rebuild(animated: true) }
            while dragAcc >= 46 { dragAcc -= 46; eng.step(-1); paintedN = -1; rebuild(animated: true) }
        default: dragAcc = 0
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { _ in self.view.setNeedsLayout() }, completion: nil)
    }
}

private extension Int {
    var boolValue: Bool { return self != 0 }
}

// MARK: enlace Wi-Fi (WearVox Hardware / Deck)

extension StageVC: HubTarget {
    func hubCommand(_ k: String, _ i: Int) {
        guard isViewLoaded else { return }
        switch k {
        case "next", "prev":
            let j = eng.line + (k == "next" ? 1 : -1)
            if j >= 0 && j < eng.flat.count && eng.flat[j].sec == eng.sec { eng.go(j); paintedN = -1; rebuild(animated: true) }
        case "play": playTap()
        case "sec":
            if i == 0 { goSong(-1) } else if i == 3 { goSong(1) }
            else if i == 1 { eng.goSec(-1); paintedN = -1; rebuild(animated: true) }
            else if i == 2 { eng.goSec(1); paintedN = -1; rebuild(animated: true) }
        case "sn": goSong(1)
        case "sp": goSong(-1)
        default: break
        }
    }

    func hubBeat() -> [String: Any] {
        let list = Store.shared.stageSongs
        let si = list.firstIndex(where: { $0.id == loadedId })
        let l = "<i class=\"ic l\"></i>", r = "<i class=\"ic r\"></i>"
        var secs = [String]()
        secs.append((si ?? 0) > 0 ? l + l + "CANC" : "<s>INI</s>")
        secs.append(l + "SECC")
        secs.append("SECC" + r)
        if let si = si, si < list.count - 1 { secs.append("CANC" + r + r) } else { secs.append("<s>FIN</s>") }
        let first = eng.firstLine(of: eng.sec)
        let cur = eng.line - first
        var lines = [[String: Any]]()
        if !eng.flat.isEmpty {
            var k = max(0, cur - vw.pv)
            while k <= cur + 3 && first + k < eng.flat.count && eng.flat[first + k].sec == eng.sec {
                lines.append(["x": eng.text(first + k), "c": k == cur, "s": 1, "l": 1, "h": 0, "k": k])
                k += 1
            }
        }
        return ["play": eng.playing, "line": cur, "secs": secs, "song": eng.song?.t ?? "", "lines": lines]
    }
}

/// Botón con el icono dibujado (no depende de la tipografía, así nunca sale en blanco).
/// Cambia de forma con el estilo: Escenario = tecla blanda con relleno, Panel = tecla de chasis con borde e icono en contorno,
/// Minimal = solo el icono, fino, sin fondo.
final class IconBtn: UIButton {
    enum Kind { case prevSong, nextSong, up, down, play, pause }
    var kind: Kind { didSet { setNeedsDisplay() } }
    var fg = UIColor.white { didSet { setNeedsDisplay() } }
    /// Marca el botón de reproducir cuando está sonando.
    var active = false { didSet { restyle() } }

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        isOpaque = false
        contentMode = .redraw
        restyle()
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    /// Vuelve a pintar el botón con el estilo y el acento actuales.
    func restyle() {
        let acc = Theme.acc
        switch Theme.th {
        case "b":
            layer.cornerRadius = 3; layer.borderWidth = 1.5
            layer.borderColor = (active ? acc : Theme.line).cgColor
            backgroundColor = active ? acc.withAlphaComponent(0.18) : UIColor(white: 0, alpha: 0.35)
            fg = active ? acc : Theme.text
        case "c":
            layer.cornerRadius = 0; layer.borderWidth = 0
            backgroundColor = UIColor.clear
            fg = active ? acc : UIColor(white: 1, alpha: 0.85)
        default:
            layer.cornerRadius = 14; layer.borderWidth = 0
            backgroundColor = active ? acc : UIColor(white: 1, alpha: 0.12)
            fg = active ? UIColor.black : UIColor.white
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        cg.setFillColor(fg.cgColor)
        cg.setStrokeColor(fg.cgColor)
        let outline = Theme.th != "a"
        cg.setLineWidth(Theme.th == "c" ? 1.6 : 2.2)
        cg.setLineJoin(.round)
        let c = CGPoint(x: bounds.midX, y: bounds.midY)
        let u = min(bounds.width, bounds.height) * (Theme.th == "c" ? 0.24 : 0.2)
        func tri(_ pts: [CGPoint]) {
            cg.beginPath(); cg.move(to: pts[0]); for q in pts.dropFirst() { cg.addLine(to: q) }; cg.closePath()
            if outline { cg.strokePath() } else { cg.fillPath() }
        }
        func bar(_ r: CGRect) { if outline { cg.stroke(r) } else { cg.fill(r) } }
        switch kind {
        case .play: tri([CGPoint(x: c.x - u * 0.8, y: c.y - u * 1.1), CGPoint(x: c.x - u * 0.8, y: c.y + u * 1.1), CGPoint(x: c.x + u * 1.1, y: c.y)])
        case .pause:
            bar(CGRect(x: c.x - u * 0.9, y: c.y - u, width: u * 0.65, height: u * 2))
            bar(CGRect(x: c.x + u * 0.25, y: c.y - u, width: u * 0.65, height: u * 2))
        case .up: tri([CGPoint(x: c.x - u * 1.1, y: c.y + u * 0.7), CGPoint(x: c.x + u * 1.1, y: c.y + u * 0.7), CGPoint(x: c.x, y: c.y - u * 0.8)])
        case .down: tri([CGPoint(x: c.x - u * 1.1, y: c.y - u * 0.7), CGPoint(x: c.x + u * 1.1, y: c.y - u * 0.7), CGPoint(x: c.x, y: c.y + u * 0.8)])
        case .prevSong:
            bar(CGRect(x: c.x - u * 1.1, y: c.y - u, width: u * 0.35, height: u * 2))
            tri([CGPoint(x: c.x + u * 1.1, y: c.y - u), CGPoint(x: c.x + u * 1.1, y: c.y + u), CGPoint(x: c.x - u * 0.6, y: c.y)])
        case .nextSong:
            bar(CGRect(x: c.x + u * 0.75, y: c.y - u, width: u * 0.35, height: u * 2))
            tri([CGPoint(x: c.x - u * 1.1, y: c.y - u), CGPoint(x: c.x - u * 1.1, y: c.y + u), CGPoint(x: c.x + u * 0.6, y: c.y)])
        }
    }
}
