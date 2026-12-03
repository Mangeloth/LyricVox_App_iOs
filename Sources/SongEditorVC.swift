import UIKit
import AVFoundation

/// Editor de una canción: datos, letra con secciones, acordes y herramientas (LRCLIB, BPM/tono, análisis de audio).
final class SongEditorVC: UIViewController, UITextViewDelegate, UITextFieldDelegate, UIDocumentPickerDelegate {
    private let id: Int
    private var song: Song
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let fTitle = UITextField(), fArtist = UITextField(), fBpm = UITextField(), fOff = UITextField(), fDur = UITextField(), fNotes = UITextField()
    private let bFolder = UIButton(type: .system), bKey = UIButton(type: .system)
    private let mode = UISegmentedControl(items: ["Mayor", "Menor"])
    private let tvLyrics = UITextView(), tvChords = UITextView()
    private let chordsBox = UIStackView()
    private let info = UILabel()
    private let status = UILabel()
    private var lyricsDirty = false
    private var timer: Timer?
    private var picking = false
    private var progressAlert: DAlert?
    private let dataBox = UIStackView()
    private let dataBtn = UIButton(type: .system)
    private var lyricsH: NSLayoutConstraint?
    private var dock: UIVisualEffectView?
    private var dockBottom: NSLayoutConstraint?
    private let dockH: CGFloat = 58

    init(id: Int) {
        self.id = id
        self.song = Store.shared.song(id) ?? Song(id: id, t: "SIN TÍTULO")
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    // MARK: construcción

    private func label(_ t: String) -> UILabel {
        let l = UILabel()
        l.text = t
        l.font = Theme.title(12, "SemiBold")
        l.textColor = Theme.dim
        l.numberOfLines = 0
        return l
    }

    private func style(_ f: UITextField, _ ph: String, _ kb: UIKeyboardType = .default) {
        f.placeholder = ph
        f.attributedPlaceholder = NSAttributedString(string: ph, attributes: [.foregroundColor: Theme.dim])
        f.font = Theme.body(17)
        f.textColor = Theme.text
        f.backgroundColor = Theme.cell
        f.borderStyle = .none
        f.layer.cornerRadius = 8
        f.layer.borderWidth = 1
        f.layer.borderColor = Theme.line.cgColor
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        f.leftViewMode = .always
        f.keyboardType = kb
        f.keyboardAppearance = .dark
        f.delegate = self
        f.heightAnchor.constraint(equalToConstant: 42).isActive = true
        f.addTarget(self, action: #selector(changed), for: .editingChanged)
    }

    private func button(_ t: String, _ sel: Selector, primary: Bool = false, danger: Bool = false) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(t, for: .normal)
        b.titleLabel?.font = Theme.title(16, "SemiBold")
        b.setTitleColor(primary ? UIColor.black : (danger ? Theme.danger : Theme.acc), for: .normal)
        b.backgroundColor = primary ? Theme.acc : Theme.cell
        b.layer.cornerRadius = 8
        b.layer.borderWidth = primary ? 0 : 1
        b.layer.borderColor = (danger ? Theme.danger : Theme.line).cgColor
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        b.addTarget(self, action: sel, for: .touchUpInside)
        return b
    }

    private func row(_ views: [UIView]) -> UIStackView {
        let r = UIStackView(arrangedSubviews: views)
        r.axis = .horizontal
        r.spacing = 8
        r.distribution = .fillEqually
        return r
    }

    private func labeled(_ t: String, _ v: UIView) -> UIStackView {
        let s = UIStackView(arrangedSubviews: [label(t), v])
        s.axis = .vertical
        s.spacing = 4
        return s
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        let themed = ThemedBG(); themed.frame = view.bounds; themed.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(themed)
        title = "CANCIÓN"
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(title: "⋯", style: .plain, target: self, action: #selector(moreTap(_:))),
            UIBarButtonItem(title: "Guardar", style: .done, target: self, action: #selector(saveTap))
        ]
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.keyboardDismissMode = .interactive
        scroll.alwaysBounceVertical = true
        view.addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -40),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32)
        ])

        style(fTitle, "Título", .default)
        style(fArtist, "Artista")
        style(fBpm, "BPM", .numberPad)
        style(fOff, "0", .numbersAndPunctuation)
        style(fDur, "3:45", .numbersAndPunctuation)
        style(fNotes, "Ej. Capo 2 · arranca la batería · bajar medio tono")
        fTitle.autocapitalizationType = .allCharacters
        fArtist.autocapitalizationType = .words

        for b in [bFolder, bKey] {
            b.titleLabel?.font = Theme.body(17)
            b.setTitleColor(Theme.text, for: .normal)
            b.backgroundColor = Theme.cell
            b.layer.cornerRadius = 8
            b.layer.borderWidth = 1
            b.layer.borderColor = Theme.line.cgColor
            b.heightAnchor.constraint(equalToConstant: 42).isActive = true
        }
        bFolder.addTarget(self, action: #selector(pickFolder), for: .touchUpInside)
        bKey.addTarget(self, action: #selector(pickKey), for: .touchUpInside)
        mode.tintColor = Theme.acc
        mode.addTarget(self, action: #selector(changed), for: .valueChanged)

        // Letra primero: título y artista arriba, los demás datos plegados, y las herramientas en la barra de cristal de abajo.
        stack.addArrangedSubview(row([fTitle, fArtist]))
        dataBtn.contentHorizontalAlignment = .left
        dataBtn.titleLabel?.font = Theme.title(14, "SemiBold")
        dataBtn.setTitleColor(Theme.text, for: .normal)
        dataBtn.backgroundColor = Theme.cell
        dataBtn.layer.cornerRadius = 12
        dataBtn.layer.borderWidth = 1
        dataBtn.layer.borderColor = Theme.line.cgColor
        dataBtn.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        dataBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        dataBtn.addTarget(self, action: #selector(toggleData), for: .touchUpInside)
        stack.addArrangedSubview(dataBtn)

        dataBox.axis = .vertical
        dataBox.spacing = 12
        dataBox.addArrangedSubview(row([labeled("CARPETA", bFolder), labeled("TONO", bKey)]))
        dataBox.addArrangedSubview(row([labeled("MODO", mode), labeled("BPM", fBpm)]))
        dataBox.addArrangedSubview(row([labeled("DESFASE (s)", fOff), labeled("DURACIÓN (m:ss)", fDur)]))
        dataBox.addArrangedSubview(labeled("NOTAS (capo, entrada, aviso a la banda…)", fNotes))
        let hint = label("Los tiempos [mm:ss] de una letra de LRCLIB cuentan desde el inicio de la grabación (incluida la intro). Si tu banda empieza distinto, ajusta el desfase: positivo adelanta la letra, negativo la retrasa.")
        hint.font = Theme.body(12)
        dataBox.addArrangedSubview(hint)
        dataBox.addArrangedSubview(button("Primera línea al pulsar PLAY", #selector(noIntro)))
        stack.addArrangedSubview(dataBox)

        chordsBox.axis = .vertical
        chordsBox.spacing = 8
        chordsBox.isHidden = true
        tvChords.font = UIFont(name: "Menlo", size: 14) ?? UIFont.systemFont(ofSize: 14)
        styleText(tvChords, h: 130)
        chordsBox.addArrangedSubview(label("ACORDES (hora y acorde, una por línea. Ej.  0:12 Am)"))
        chordsBox.addArrangedSubview(tvChords)
        chordsBox.addArrangedSubview(row([button("Ver letra con acordes", #selector(viewChords)), button("Borrar acordes", #selector(clearChords), danger: true)]))
        stack.addArrangedSubview(chordsBox)

        stack.addArrangedSubview(label("LETRA — secciones con [CORO]; si una se repite, escribe solo [CORO]; tiempos opcionales con [01:23.45] al inicio de la línea"))
        // Los macros de sección se insertan desde el botón SECCIÓN del dock (siempre visible sobre el teclado).
        tvLyrics.font = UIFont(name: "Menlo", size: 15) ?? UIFont.systemFont(ofSize: 15)
        styleText(tvLyrics, h: 340)
        lyricsH = tvLyrics.constraints.first { $0.firstAttribute == .height }
        stack.addArrangedSubview(tvLyrics)
        info.font = Theme.body(12)
        info.textColor = Theme.dim
        info.numberOfLines = 0
        stack.addArrangedSubview(info)
        status.font = Theme.body(12)
        status.textColor = Theme.ok
        stack.addArrangedSubview(status)

        buildDock()

        NotificationCenter.default.addObserver(self, selector: #selector(kb(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(kb(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        fill()
        dataBox.isHidden = !(fTitle.text ?? "").isEmpty
        updateSummary()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    private func styleText(_ t: UITextView, h: CGFloat) {
        t.backgroundColor = Theme.cell
        t.textColor = Theme.text
        t.layer.cornerRadius = 8
        t.layer.borderWidth = 1
        t.layer.borderColor = Theme.line.cgColor
        t.autocorrectionType = .no
        t.autocapitalizationType = .none
        t.keyboardAppearance = .dark
        t.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        t.delegate = self
        t.heightAnchor.constraint(equalToConstant: h).isActive = true
    }

    @objc private func kb(_ n: Notification) {
        guard let f = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let kbh = n.name == UIResponder.keyboardWillHideNotification ? 0 : max(0, view.bounds.height - view.convert(f, from: nil).minY)
        let dur = (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        dockBottom?.constant = -(kbh > 0 ? kbh + 8 : view.safeAreaInsets.bottom + 8)
        scroll.contentInset.bottom = (kbh > 0 ? kbh : 0) + dockH + 24
        scroll.scrollIndicatorInsets.bottom = scroll.contentInset.bottom
        UIView.animate(withDuration: dur) { self.view.layoutIfNeeded() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // La letra ocupa lo que queda de pantalla debajo de título, datos y herramientas.
        lyricsH?.constant = max(260, view.bounds.height - view.safeAreaInsets.top - 250)
        if dock != nil, dockBottom?.constant == -8 || dockBottom?.constant == nil { dockBottom?.constant = -(view.safeAreaInsets.bottom + 8) }
        if scroll.contentInset.bottom < dockH { scroll.contentInset.bottom = dockH + 24; scroll.scrollIndicatorInsets.bottom = dockH + 24 }
    }

    // MARK: barra de herramientas de cristal

    private func buildDock() {
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
        blur.translatesAutoresizingMaskIntoConstraints = false
        blur.clipsToBounds = true
        switch Theme.th {
        case "b": blur.layer.cornerRadius = 6; blur.layer.borderWidth = 1.5; blur.layer.borderColor = Theme.line.cgColor
        case "c": blur.layer.cornerRadius = 0; blur.layer.borderWidth = 0
        default: blur.layer.cornerRadius = 26; blur.layer.borderWidth = 1; blur.layer.borderColor = UIColor(white: 1, alpha: 0.16).cgColor
        }
        view.addSubview(blur)
        let items: [(String, DockIcon.Kind, Selector)] = [("LETRA", .search, #selector(searchLrc)), ("BPM · TONO", .bpm, #selector(searchMeta)),
                                                          ("AUDIO", .wave, #selector(analyzeAudio)), ("ACORDES", .chord, #selector(chordsTap)),
                                                          ("SECCIÓN", .section, #selector(sectionMenuTap))]
        let st = UIStackView()
        st.axis = .horizontal
        st.distribution = .fillEqually
        st.translatesAutoresizingMaskIntoConstraints = false
        for it in items {
            let b = DockBtn(title: it.0, kind: it.1)
            b.addTarget(self, action: it.2, for: .touchUpInside)
            st.addArrangedSubview(b)
        }
        blur.contentView.addSubview(st)
        let bottom = blur.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        dockBottom = bottom
        dock = blur
        NSLayoutConstraint.activate([
            blur.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            blur.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            blur.heightAnchor.constraint(equalToConstant: dockH),
            bottom,
            st.leadingAnchor.constraint(equalTo: blur.contentView.leadingAnchor, constant: 6),
            st.trailingAnchor.constraint(equalTo: blur.contentView.trailingAnchor, constant: -6),
            st.topAnchor.constraint(equalTo: blur.contentView.topAnchor),
            st.bottomAnchor.constraint(equalTo: blur.contentView.bottomAnchor)
        ])
    }

    @objc private func toggleData() {
        UIView.animate(withDuration: 0.2) { self.dataBox.isHidden = !self.dataBox.isHidden }
        updateSummary()
    }

    private func updateSummary() {
        let s = song
        let t = s.k + " · " + String(s.bpm) + " BPM · " + (s.mn == 1 ? "Menor" : "Mayor") + " · " + mmss(s.dur)
        dataBtn.setTitle(t + "     " + (dataBox.isHidden ? "▾ DATOS" : "▴ DATOS"), for: .normal)
    }

    @objc private func chordsTap() {
        view.endEditing(true)
        toggleChords()
        view.layoutIfNeeded()
        if !chordsBox.isHidden { scroll.scrollRectToVisible(chordsBox.frame, animated: true) }
    }

    @objc private func moreTap(_ b: UIBarButtonItem) {
        view.endEditing(true)
        let a = DAlert(title: nil, message: nil, preferredStyle: .actionSheet)
        a.addAction(DAction(title: "▶ Cargar en el escenario", style: .default, handler: { _ in self.toStage() }))
        a.addAction(DAction(title: "Duplicar en otro tono…", style: .default, handler: { _ in self.dupKey() }))
        a.addAction(DAction(title: "Borrar canción", style: .destructive, handler: { _ in self.del() }))
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.barButtonItem = b
        present(a, animated: true, completion: nil)
    }

    // MARK: datos ↔ pantalla

    private func fill() {
        let s = song
        fTitle.text = (s.t == "NUEVA CANCIÓN" || s.t == "SIN TÍTULO") ? "" : s.t
        fArtist.text = s.a
        bFolder.setTitle("📁 " + s.f, for: .normal)
        bKey.setTitle(s.k, for: .normal)
        mode.selectedSegmentIndex = s.mn == 1 ? 1 : 0
        fBpm.text = String(s.bpm)
        fOff.text = s.off == 0 ? "" : trim(s.off)
        fDur.text = mmss(s.dur)
        fNotes.text = s.nt
        tvLyrics.text = lyricsToText(s)
        tvChords.text = chordsToText(s)
        chordsBox.isHidden = s.ch.isEmpty
        lyricsDirty = false
        title = s.t == "NUEVA CANCIÓN" ? "NUEVA CANCIÓN" : s.t
        updateInfo()
    }

    private func trim(_ v: Double) -> String {
        var x = String(format: "%.2f", v)
        while x.hasSuffix("0") { x.removeLast() }
        if x.hasSuffix(".") { x.removeLast() }
        return x
    }

    private func collect() {
        var s = song
        s.t = (fTitle.text ?? "").trimmingCharacters(in: .whitespaces).uppercased()
        if s.t.isEmpty { s.t = "SIN TÍTULO" }
        s.a = (fArtist.text ?? "").trimmingCharacters(in: .whitespaces)
        s.bpm = max(40, min(240, Int(fBpm.text ?? "") ?? s.bpm))
        s.mn = mode.selectedSegmentIndex
        s.off = max(-120, min(120, Double((fOff.text ?? "").replacingOccurrences(of: ",", with: ".")) ?? 0))
        s.dur = pmmss(fDur.text ?? "")
        s.nt = String((fNotes.text ?? "").prefix(400))
        s.ch = chordsFromText(tvChords.text)
        if lyricsDirty {
            let p = parseLyrics(tvLyrics.text)
            s.secs = p.secs
            if (fTitle.text ?? "").isEmpty, let t = p.title, !t.isEmpty { s.t = t.uppercased(); fTitle.text = s.t }
            if (fArtist.text ?? "").isEmpty, let a = p.artist, !a.isEmpty { s.a = a; fArtist.text = a }
            lyricsDirty = false
        }
        song = s
    }

    private func persist() {
        collect()
        Store.shared.update(song)
        title = song.t
        updateInfo()
        status.text = "Guardado"
    }

    private func updateInfo() {
        updateSummary()
        let n = song.lineCount
        let ts = song.secs.reduce(0) { $0 + $1.l.filter { $0.ts != nil }.count }
        info.text = String(song.secs.count) + " secciones · " + String(n) + " líneas" + (ts > 0 ? " · " + String(ts) + " con tiempo" : "") + (song.ch.isEmpty ? "" : " · " + String(song.ch.count) + " acordes")
    }

    @objc private func changed() {
        status.text = "Editando…"
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: false) { [weak self] _ in self?.persist() }
    }

    func textViewDidChange(_ textView: UITextView) {
        if textView === tvLyrics { lyricsDirty = true }
        changed()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        if isMovingFromParent && Store.shared.song(id) != nil { persist() }
    }

    // MARK: acciones

    @objc private func pickFolder() {
        view.endEditing(true)
        let a = DAlert(title: "Carpeta", message: nil, preferredStyle: .actionSheet)
        for f in Store.shared.lib.fol {
            a.addAction(DAction(title: (f == song.f ? "✓ " : "") + f, style: .default, handler: { _ in
                self.song.f = f
                self.bFolder.setTitle("📁 " + f, for: .normal)
                self.changed()
            }))
        }
        a.addAction(DAction(title: "＋ Nueva carpeta…", style: .default, handler: { _ in
            self.askText("Nueva carpeta", "Nombre de la carpeta") { n in
                self.song.f = n.uppercased()
                self.bFolder.setTitle("📁 " + self.song.f, for: .normal)
                self.changed()
            }
        }))
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.sourceView = bFolder
        a.popoverPresentationController?.sourceRect = bFolder.bounds
        present(a, animated: true, completion: nil)
    }

    @objc private func pickKey() {
        view.endEditing(true)
        let a = DAlert(title: "Tono", message: nil, preferredStyle: .actionSheet)
        for k in KEYS {
            a.addAction(DAction(title: (k == song.k ? "✓ " : "") + k, style: .default, handler: { _ in
                self.song.k = k
                self.bKey.setTitle(k, for: .normal)
                self.changed()
            }))
        }
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.sourceView = bKey
        a.popoverPresentationController?.sourceRect = bKey.bounds
        present(a, animated: true, completion: nil)
    }

    @objc private func insertSection(_ b: UIButton) {
        var n = (b.title(for: .normal) ?? "").replacingOccurrences(of: "+ ", with: "")
        if n == "OTRA" { n = "SECCIÓN" }
        let r = tvLyrics.selectedRange
        let ns = tvLyrics.text as NSString
        var ins = "[" + n + "]\n"
        if r.location > 0 && ns.substring(with: NSRange(location: r.location - 1, length: 1)) != "\n" { ins = "\n\n" + ins }
        else if r.location > 1 && ns.substring(with: NSRange(location: r.location - 2, length: 2)) != "\n\n" { ins = "\n" + ins }
        tvLyrics.text = ns.replacingCharacters(in: r, with: ins)
        tvLyrics.selectedRange = NSRange(location: r.location + (ins as NSString).length, length: 0)
        tvLyrics.becomeFirstResponder()
        lyricsDirty = true
        changed()
    }

    @objc private func sectionMenuTap() {
        let secs = ["INTRO", "VERSO", "PRE-CORO", "CORO", "PUENTE", "SOLO", "FINAL", "OTRA"]
        let a = UIAlertController(title: "Insertar sección", message: nil, preferredStyle: .actionSheet)
        for s in secs {
            a.addAction(UIAlertAction(title: s, style: .default, handler: { _ in
                self.insertSectionNamed(s == "OTRA" ? "SECCIÓN" : s)
            }))
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        if let pop = a.popoverPresentationController { pop.sourceView = view; pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - dockH - 8, width: 0, height: 0) }
        present(a, animated: true, completion: nil)
    }

    private func insertSectionNamed(_ n: String) {
        let r = tvLyrics.selectedRange
        let ns = tvLyrics.text as NSString
        var ins = "[" + n + "]\n"
        if r.location > 0 && ns.substring(with: NSRange(location: r.location - 1, length: 1)) != "\n" { ins = "\n\n" + ins }
        else if r.location > 1 && ns.substring(with: NSRange(location: r.location - 2, length: 2)) != "\n\n" { ins = "\n" + ins }
        tvLyrics.text = ns.replacingCharacters(in: r, with: ins)
        tvLyrics.selectedRange = NSRange(location: r.location + (ins as NSString).length, length: 0)
        tvLyrics.becomeFirstResponder()
        lyricsDirty = true
        changed()
    }

    @objc private func noIntro() {
        view.endEditing(true)
        collect()
        let first = song.secs.flatMap { $0.l }.compactMap { $0.ts }.first
        guard let t = first else { toast("Esta letra no tiene tiempos", "Solo sirve con letras sincronizadas (con [mm:ss.xx])."); return }
        fOff.text = trim((t * 100).rounded() / 100)
        changed()
        toast("Listo", "Desfase de " + trim(t) + " s: la primera línea queda en el momento de pulsar PLAY.")
    }

    @objc private func toggleChords() { chordsBox.isHidden = !chordsBox.isHidden }

    @objc private func clearChords() {
        tvChords.text = ""
        song.ch = []
        changed()
    }

    @objc private func viewChords() {
        collect()
        let vc = UIViewController()
        vc.title = song.t
        vc.view.backgroundColor = Theme.bg
        let tv = UITextView(frame: vc.view.bounds)
        tv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tv.isEditable = false
        tv.backgroundColor = Theme.bg
        tv.textColor = Theme.text
        tv.font = UIFont(name: "Menlo", size: 15) ?? UIFont.systemFont(ofSize: 15)
        let anyTs = song.secs.contains { $0.l.contains { $0.ts != nil } }
        tv.text = (song.ch.isEmpty ? "(sin acordes todavía)\n" : "") + (anyTs ? "" : "(la letra no tiene tiempos: los acordes solo se ven por hora)\n\n") + lyricsWithChords(song)
        tv.textContainerInset = UIEdgeInsets(top: 14, left: 14, bottom: 30, right: 14)
        vc.view.addSubview(tv)
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func dupKey() {
        view.endEditing(true)
        persist()
        let a = DAlert(title: "Duplicar en otro tono", message: "Se crea una copia con los acordes transpuestos.", preferredStyle: .actionSheet)
        for k in KEYS {
            a.addAction(DAction(title: k + (song.mn == 1 ? "m" : ""), style: .default, handler: { _ in
                if let c = Store.shared.duplicate(self.id, key: k, minor: self.song.mn) {
                    self.toast("Copia creada", c.t)
                }
            }))
        }
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.sourceView = view
        a.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 80, width: 1, height: 1)
        present(a, animated: true, completion: nil)
    }

    @objc private func saveTap() {
        view.endEditing(true)
        persist()
        navigationController?.popViewController(animated: true)
    }

    @objc private func toStage() {
        view.endEditing(true)
        persist()
        Store.shared.setCurrent(id)
        tabBarController?.selectedIndex = 0
    }

    @objc private func del() {
        ask("¿Borrar «" + song.t + "»?", "Antes se guarda una copia que puedes restaurar en Ajustes.", ok: "Borrar", destructive: true) {
            self.timer?.invalidate()
            Store.shared.delete([self.id])
            self.navigationController?.popViewController(animated: true)
        }
    }

    // MARK: LRCLIB

    @objc private func searchLrc() {
        view.endEditing(true)
        collect()
        let t = song.t == "SIN TÍTULO" ? "" : song.t
        if t.isEmpty && song.a.isEmpty { toast("Escribe el título o el artista primero"); return }
        let a = DAlert(title: "Buscando en LRCLIB…", message: nil, preferredStyle: .alert)
        present(a, animated: true, completion: nil)
        Online.lrclib(title: t, artist: song.a) { res, err in
            a.dismiss(animated: true) {
                if let e = err { self.toast("No se pudo buscar", e); return }
                if res.isEmpty { self.toast("Sin resultados", "Prueba con otro título o sin el artista."); return }
                let vc = LrcPickVC(results: res) { r, synced in
                    let txt = synced && !r.sync.isEmpty ? r.sync : (r.plain.isEmpty ? r.sync : r.plain)
                    self.tvLyrics.text = txt
                    self.lyricsDirty = true
                    if (self.fTitle.text ?? "").isEmpty && !r.t.isEmpty { self.fTitle.text = r.t.uppercased() }
                    if (self.fArtist.text ?? "").isEmpty { self.fArtist.text = r.a }
                    if r.dur > 0 { self.fDur.text = mmss(Int(r.dur.rounded())) }
                    self.persist()
                    self.navigationController?.popToViewController(self, animated: true)
                }
                self.navigationController?.pushViewController(vc, animated: true)
            }
        }
    }

    // MARK: BPM y tono

    @objc private func searchMeta() {
        view.endEditing(true)
        collect()
        let t = song.t == "SIN TÍTULO" ? "" : song.t
        if t.isEmpty { toast("Escribe el título primero"); return }
        let a = DAlert(title: "Buscando BPM y tono…", message: nil, preferredStyle: .alert)
        present(a, animated: true, completion: nil)
        Online.meta(title: t, artist: song.a) { res, notes in
            a.dismiss(animated: true) {
                let sheet = DAlert(title: res.isEmpty ? "Sin resultados" : "Elige qué aplicar", message: (notes + ["Son datos aproximados: confirma a oído." + (Prefs.gsb.isEmpty ? " Para el tono pega tu clave de GetSongBPM en Ajustes." : "")]).joined(separator: "\n"), preferredStyle: .actionSheet)
                for r in res where r.bpm > 0 || r.k != nil {
                    var d = r.source + ": "
                    if r.bpm > 0 { d += String(r.bpm) + " BPM" }
                    if let k = r.k { d += (r.bpm > 0 ? " · " : "") + k + (r.mn == 1 ? "m" : "") }
                    sheet.addAction(DAction(title: d, style: .default, handler: { _ in
                        if r.bpm > 0 { self.fBpm.text = String(max(40, min(240, r.bpm))) }
                        if let k = r.k { self.song.k = k; self.mode.selectedSegmentIndex = r.mn; self.bKey.setTitle(k, for: .normal) }
                        self.persist()
                    }))
                }
                sheet.addAction(DAction(title: "Cerrar", style: .cancel, handler: nil))
                sheet.popoverPresentationController?.sourceView = self.view
                sheet.popoverPresentationController?.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY - 80, width: 1, height: 1)
                self.present(sheet, animated: true, completion: nil)
            }
        }
    }

    // MARK: análisis de audio

    @objc private func analyzeAudio() {
        view.endEditing(true)
        let p = UIDocumentPickerViewController(documentTypes: ["public.audio"], in: .import)
        p.delegate = self
        picking = true
        present(p, animated: true, completion: nil)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard picking, let u = urls.first else { return }
        picking = false
        let a = DAlert(title: "Analizando…", message: "Leyendo el audio", preferredStyle: .alert)
        progressAlert = a
        present(a, animated: true, completion: nil)
        Analyzer.analyze(url: u, progress: { pr, what in
            a.message = what + " · " + String(Int(pr * 100)) + "%"
        }, done: { r, err in
            a.dismiss(animated: true) {
                guard let r = r else { self.toast("No se pudo analizar", err); return }
                let kn = r.k + (r.mn == 1 ? " menor" : " mayor")
                let K = KEYS
                let rel = r.mn == 1 ? K[((K.firstIndex(of: r.k) ?? 0) + 3) % 12] + " mayor" : K[((K.firstIndex(of: r.k) ?? 0) + 9) % 12] + " menor"
                let n = r.chords.filter { $0.c != "N" }.count
                let msg = (r.bpm > 0 ? String(format: "%.1f BPM", r.bpm) : "sin BPM") + "\nTono parecido: " + rel + " (misma armadura)\nAfinación " + String(r.tuneCents) + " cents · " + String(n) + " cambios de acorde · " + tFmt(r.dur) + "\n\nEs una estimación: revisa los acordes a oído."
                let s = DAlert(title: kn, message: msg, preferredStyle: .alert)
                s.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
                s.addAction(DAction(title: "Aplicar todo", style: .default, handler: { _ in
                    self.song.k = r.k
                    self.mode.selectedSegmentIndex = r.mn
                    self.bKey.setTitle(r.k, for: .normal)
                    if r.bpm > 0 && r.bpmConf >= 0.25 { self.fBpm.text = String(max(40, min(240, Int(r.bpm.rounded())))) }
                    let ch = r.chords.filter { $0.c != "N" }
                    self.tvChords.text = chordsToText({ var q = self.song; q.ch = ch; return q }())
                    self.chordsBox.isHidden = false
                    self.persist()
                }))
                self.present(s, animated: true, completion: nil)
            }
        })
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { picking = false }
}

/// Resultados de LRCLIB: elegir una letra y si se quiere con tiempos o solo el texto.
final class LrcPickVC: UITableViewController {
    private let results: [LrcResult]
    private let pick: (LrcResult, Bool) -> Void

    init(results: [LrcResult], pick: @escaping (LrcResult, Bool) -> Void) {
        self.results = results
        self.pick = pick
        super.init(style: .plain)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "LRCLIB"
        Theme.styleTable(tableView)
        tableView.rowHeight = 62
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return results.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let r = results[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.textLabel?.text = r.t
        c.detailTextLabel?.text = r.a + (r.al.isEmpty ? "" : " · " + r.al) + (r.dur > 0 ? " · " + mmss(Int(r.dur.rounded())) : "") + (r.sync.isEmpty ? " · solo texto" : " · con tiempos")
        c.accessoryType = .disclosureIndicator
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let r = results[indexPath.row]
        if r.sync.isEmpty { pick(r, false); return }
        let a = DAlert(title: r.t, message: "¿Con tiempos para que avance sola, o solo el texto?", preferredStyle: .actionSheet)
        a.addAction(DAction(title: "Con tiempos (sincronizada)", style: .default, handler: { _ in self.pick(r, true) }))
        if !r.plain.isEmpty { a.addAction(DAction(title: "Solo el texto", style: .default, handler: { _ in self.pick(r, false) })) }
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        if let p = a.popoverPresentationController, let cell = tableView.cellForRow(at: indexPath) { p.sourceView = cell; p.sourceRect = cell.bounds }
        present(a, animated: true, completion: nil)
    }
}

/// Iconos de la barra de herramientas, dibujados (no dependen de SF Symbols, que no existen en iOS 12).
enum DockIcon {
    enum Kind { case search, bpm, wave, chord, section }
    static func image(_ k: Kind) -> UIImage {
        let sz = CGSize(width: 24, height: 24)
        let img = UIGraphicsImageRenderer(size: sz).image { _ in
            UIColor.black.setStroke()
            let p = UIBezierPath()
            p.lineWidth = 2; p.lineCapStyle = .round; p.lineJoinStyle = .round
            switch k {
            case .search:
                p.append(UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 13, height: 13)))
                p.move(to: CGPoint(x: 14, y: 14)); p.addLine(to: CGPoint(x: 21, y: 21))
            case .bpm:
                p.move(to: CGPoint(x: 6, y: 21)); p.addLine(to: CGPoint(x: 18, y: 21)); p.addLine(to: CGPoint(x: 15, y: 3)); p.addLine(to: CGPoint(x: 9, y: 3)); p.close()
                p.move(to: CGPoint(x: 12, y: 17)); p.addLine(to: CGPoint(x: 16.5, y: 7))
            case .wave:
                let hs: [CGFloat] = [4, 12, 18, 10, 6]
                for (i, h) in hs.enumerated() { let x = 3 + CGFloat(i) * 4.5; p.move(to: CGPoint(x: x, y: 12 - h / 2)); p.addLine(to: CGPoint(x: x, y: 12 + h / 2)) }
            case .chord:
                for x in [5, 12, 19] as [CGFloat] { p.move(to: CGPoint(x: x, y: 3)); p.addLine(to: CGPoint(x: x, y: 21)) }
                for y in [8, 15] as [CGFloat] { p.move(to: CGPoint(x: 3, y: y)); p.addLine(to: CGPoint(x: 21, y: y)) }
            case .section:
                for y in [7, 12, 17] as [CGFloat] {
                    // dot
                    p.move(to: CGPoint(x: 4, y: y)); p.addLine(to: CGPoint(x: 4.01, y: y))
                    // line
                    p.move(to: CGPoint(x: 8, y: y)); p.addLine(to: CGPoint(x: 21, y: y))
                }
            }
            p.stroke()
        }
        return img.withRenderingMode(.alwaysTemplate)
    }
}

final class DockBtn: UIControl {
    private let icon = UIImageView()
    private let lab = UILabel()
    init(title: String, kind: DockIcon.Kind) {
        super.init(frame: .zero)
        icon.image = DockIcon.image(kind)
        icon.tintColor = Theme.acc
        icon.contentMode = .center
        lab.text = title
        lab.font = Theme.title(10, "SemiBold")
        lab.textColor = Theme.acc
        lab.textAlignment = .center
        lab.adjustsFontSizeToFitWidth = true
        lab.minimumScaleFactor = 0.7
        let st = UIStackView(arrangedSubviews: [icon, lab])
        st.axis = .vertical
        st.spacing = 2
        st.alignment = .fill
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        addSubview(st)
        NSLayoutConstraint.activate([
            st.centerYAnchor.constraint(equalTo: centerYAnchor),
            st.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            st.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2)
        ])
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.5 : 1 } }
}
