import UIKit

/// Modal de setlist para el Escenario (iOS).
/// Aparece como un bottom-sheet nativo sobre la vista del escenario.
/// - Toca una canción → la activa y cierra el modal.
/// - Modo edición: eliminar canciones del setlist activo.
/// - Panel agregar: título, artista, BPM y tonalidad (manual).
final class SetlistSheet {
    private let currentSongId: Int
    private let onJump: (Int) -> Void

    private var overlay: UIView?
    private var sheet: UIView?
    private var songBox: UIStackView?
    private var addPanel: UIView?
    private var fieldTitle: UITextField?
    private var fieldArtist: UITextField?
    private var fieldBpm: UITextField?
    private var fieldKey: UITextField?
    private var editMode = false
    private var addVisible = false
    private weak var parentView: UIView?

    // Colores
    private let BG = UIColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1)
    private let BG2 = UIColor(red: 0.14, green: 0.14, blue: 0.14, alpha: 1)
    private let LIME = UIColor(red: 0.78, green: 0.95, blue: 0.21, alpha: 1)
    private let DIM = UIColor(white: 1, alpha: 0.55)
    private let PILL_BG = UIColor(white: 1, alpha: 0.15)

    init(currentSongId: Int, onJump: @escaping (Int) -> Void) {
        self.currentSongId = currentSongId
        self.onJump = onJump
    }

    func show(in view: UIView) {
        parentView = view
        buildSheet(in: view)
        animateIn()
    }

    func dismiss() {
        animateOut { [weak self] in
            self?.overlay?.removeFromSuperview()
            self?.sheet?.removeFromSuperview()
            self?.overlay = nil
            self?.sheet = nil
        }
    }

    // MARK: construcción

    private func buildSheet(in root: UIView) {
        // Fondo semitransparente — cierra al tocar fuera
        let ov = UIView(frame: root.bounds)
        ov.backgroundColor = UIColor(white: 0, alpha: 0.7)
        ov.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let tapDismiss = UITapGestureRecognizer(target: self, action: #selector(handleOverlayTap(_:)))
        ov.addGestureRecognizer(tapDismiss)
        root.addSubview(ov)
        overlay = ov

        // Sheet container
        let sl = UIView()
        sl.backgroundColor = BG
        sl.layer.cornerRadius = 20
        sl.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sl.layer.shadowColor = UIColor.black.cgColor
        sl.layer.shadowOpacity = 0.4
        sl.layer.shadowOffset = CGSize(width: 0, height: -4)
        sl.layer.shadowRadius = 12
        root.addSubview(sl)
        sheet = sl

        // Contenido interno
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        sl.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: sl.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: sl.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: sl.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: sl.bottomAnchor)
        ])

        // Drag handle
        let handle = UIView()
        handle.backgroundColor = UIColor(white: 1, alpha: 0.3)
        handle.layer.cornerRadius = 2
        let handleRow = UIView(); handleRow.heightAnchor.constraint(equalToConstant: 20).isActive = true
        handleRow.addSubview(handle)
        handle.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            handle.centerXAnchor.constraint(equalTo: handleRow.centerXAnchor),
            handle.centerYAnchor.constraint(equalTo: handleRow.centerYAnchor),
            handle.widthAnchor.constraint(equalToConstant: 40),
            handle.heightAnchor.constraint(equalToConstant: 4)
        ])
        stack.addArrangedSubview(handleRow)

        // Header
        let header = buildHeader()
        stack.addArrangedSubview(header)

        // Scroll con lista
        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        let songStack = UIStackView()
        songStack.axis = .vertical
        songStack.spacing = 4
        songStack.layoutMargins = UIEdgeInsets(top: 0, left: 12, bottom: 8, right: 12)
        songStack.isLayoutMarginsRelativeArrangement = true
        scroll.addSubview(songStack)
        songStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            songStack.topAnchor.constraint(equalTo: scroll.topAnchor),
            songStack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            songStack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            songStack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            songStack.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])
        self.songBox = songStack
        stack.addArrangedSubview(scroll)
        scroll.heightAnchor.constraint(lessThanOrEqualToConstant: 400).isActive = true
        buildSongList()

        // Panel agregar (oculto inicialmente)
        let ap = buildAddPanel()
        addPanel = ap
        stack.addArrangedSubview(ap)
        ap.isHidden = true

        // Dimensiones: máximo 70 % de la pantalla, fijado al fondo
        let maxH = root.bounds.height * 0.72
        sl.frame = CGRect(x: 0, y: root.bounds.height, width: root.bounds.width, height: maxH)
        sl.autoresizingMask = [.flexibleWidth, .flexibleTopMargin]
    }

    private func buildHeader() -> UIView {
        let header = UIView()
        header.heightAnchor.constraint(greaterThanOrEqualToConstant: 54).isActive = true

        // Nombre del setlist
        let nameL = label(activeSetName(), size: 15, bold: true, color: .white)
        nameL.numberOfLines = 1
        let countL = label(songCountText(), size: 12, bold: false, color: DIM)

        let titleCol = UIStackView(arrangedSubviews: [nameL, countL])
        titleCol.axis = .vertical; titleCol.spacing = 2

        // Botones
        let btnAdd = pillButton("+ Agregar")
        btnAdd.addTarget(self, action: #selector(toggleAddPanel), for: .touchUpInside)

        let btnEdit = pillButton("Editar")
        btnEdit.tag = 99
        btnEdit.addTarget(self, action: #selector(toggleEditMode(_:)), for: .touchUpInside)

        let btnX = UIButton(type: .custom)
        btnX.setTitle("✕", for: .normal)
        btnX.titleLabel?.font = Theme.title(16, "Bold")
        btnX.setTitleColor(.white, for: .normal)
        btnX.backgroundColor = PILL_BG
        btnX.layer.cornerRadius = 10
        btnX.addTarget(self, action: #selector(handleDismiss), for: .touchUpInside)
        btnX.translatesAutoresizingMaskIntoConstraints = false
        btnX.widthAnchor.constraint(equalToConstant: 36).isActive = true
        btnX.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let row = UIStackView(arrangedSubviews: [titleCol, btnAdd, btnEdit, btnX])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        row.layoutMargins = UIEdgeInsets(top: 4, left: 16, bottom: 10, right: 12)
        row.isLayoutMarginsRelativeArrangement = true
        header.addSubview(row)
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: header.topAnchor),
            row.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: header.bottomAnchor)
        ])
        titleCol.setContentHuggingPriority(.defaultLow, for: .horizontal)

        return header
    }

    private func buildSongList() {
        guard let box = songBox else { return }
        box.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let songs = Store.shared.stageSongs
        for (idx, song) in songs.enumerated() {
            let row = buildSongRow(song, num: idx + 1)
            box.addArrangedSubview(row)
        }
        if songs.isEmpty {
            let empty = label("No hay canciones en el setlist.", size: 14, bold: false, color: DIM)
            empty.textAlignment = .center
            empty.numberOfLines = 0
            let wrapper = UIView(); wrapper.heightAnchor.constraint(equalToConstant: 60).isActive = true
            wrapper.addSubview(empty)
            empty.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                empty.centerXAnchor.constraint(equalTo: wrapper.centerXAnchor),
                empty.centerYAnchor.constraint(equalTo: wrapper.centerYAnchor),
                empty.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 16),
                empty.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -16)
            ])
            box.addArrangedSubview(wrapper)
        }
    }

    private func buildSongRow(_ song: Song, num: Int) -> UIView {
        let active = song.id == currentSongId
        let row = UIView()
        row.backgroundColor = active ? UIColor(red: 0.78, green: 0.95, blue: 0.21, alpha: 0.12)
                                     : UIColor(white: 1, alpha: 0.07)
        row.layer.cornerRadius = 10
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true

        // Número / play
        let numL = label(active ? "▶" : "\(num)", size: 13, bold: true, color: active ? LIME : DIM)
        numL.textAlignment = .center
        numL.widthAnchor.constraint(equalToConstant: 28).isActive = true

        // Título + artista
        let titleL = label(song.t, size: 15, bold: true, color: active ? LIME : .white)
        titleL.numberOfLines = 1
        var infoViews: [UIView] = [titleL]
        if !song.a.isEmpty {
            let artistL = label(song.a, size: 12, bold: false, color: DIM)
            artistL.numberOfLines = 1
            infoViews.append(artistL)
        }
        let infoStack = UIStackView(arrangedSubviews: infoViews)
        infoStack.axis = .vertical; infoStack.spacing = 2

        // Badges
        var badgeViews: [UIView] = []
        if song.bpm > 0 { badgeViews.append(badgeView("♩\(song.bpm)")) }
        if !song.k.isEmpty { badgeViews.append(badgeView(song.keyName)) }
        let badgeStack = UIStackView(arrangedSubviews: badgeViews)
        badgeStack.axis = .horizontal; badgeStack.spacing = 4
        badgeStack.setContentHuggingPriority(.required, for: .horizontal)
        badgeStack.setContentCompressionResistancePriority(.required, for: .horizontal)

        // Botón eliminar (modo edición)
        let delBtn = UIButton(type: .custom)
        delBtn.setTitle("✕", for: .normal)
        delBtn.titleLabel?.font = Theme.title(13, "Bold")
        delBtn.setTitleColor(UIColor(red: 1, green: 0.33, blue: 0.33, alpha: 1), for: .normal)
        delBtn.backgroundColor = UIColor(red: 1, green: 0.23, blue: 0.23, alpha: 0.2)
        delBtn.layer.cornerRadius = 8
        delBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        delBtn.isHidden = !editMode
        delBtn.tag = song.id
        delBtn.addTarget(self, action: #selector(deleteSong(_:)), for: .touchUpInside)
        delBtn.setContentHuggingPriority(.required, for: .horizontal)

        let hStack = UIStackView(arrangedSubviews: [numL, infoStack, badgeStack, delBtn])
        hStack.axis = .horizontal; hStack.alignment = .center; hStack.spacing = 10
        hStack.layoutMargins = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        hStack.isLayoutMarginsRelativeArrangement = true
        row.addSubview(hStack)
        hStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: row.topAnchor),
            hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor)
        ])

        if !editMode {
            let tap = UITapGestureRecognizer(target: self, action: #selector(songRowTapped(_:)))
            row.addGestureRecognizer(tap)
            row.tag = song.id
            row.isUserInteractionEnabled = true
        }

        return row
    }

    private func buildAddPanel() -> UIView {
        let container = UIView()
        container.backgroundColor = BG2

        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 10
        stack.layoutMargins = UIEdgeInsets(top: 12, left: 16, bottom: 16, right: 16)
        stack.isLayoutMarginsRelativeArrangement = true
        container.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let fTitle = makeField(placeholder: "Título *", tag: 1, keyboard: .default)
        let fArtist = makeField(placeholder: "Artista", tag: 2, keyboard: .default)
        let fBpm = makeField(placeholder: "BPM", tag: 3, keyboard: .numberPad)
        let fKey = makeField(placeholder: "Tonalidad (ej: Am, C)", tag: 4, keyboard: .default)
        fieldTitle = fTitle; fieldArtist = fArtist; fieldBpm = fBpm; fieldKey = fKey

        let row = UIStackView(arrangedSubviews: [fBpm, fKey])
        row.axis = .horizontal; row.spacing = 8; row.distribution = .fillEqually

        stack.addArrangedSubview(fTitle)
        stack.addArrangedSubview(fArtist)
        stack.addArrangedSubview(row)

        let btnConfirm = UIButton(type: .custom)
        btnConfirm.setTitle("Agregar canción", for: .normal)
        btnConfirm.titleLabel?.font = Theme.title(15, "Bold")
        btnConfirm.setTitleColor(.black, for: .normal)
        btnConfirm.backgroundColor = LIME
        btnConfirm.layer.cornerRadius = 10
        btnConfirm.heightAnchor.constraint(equalToConstant: 48).isActive = true
        btnConfirm.addTarget(self, action: #selector(confirmAdd), for: .touchUpInside)
        stack.addArrangedSubview(btnConfirm)

        return container
    }

    private func makeField(placeholder: String, tag: Int, keyboard: UIKeyboardType) -> UITextField {
        let tf = UITextField()
        tf.placeholder = placeholder
        tf.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: DIM])
        tf.textColor = .white
        tf.font = Theme.body(15)
        tf.keyboardType = keyboard
        tf.keyboardAppearance = .dark
        tf.backgroundColor = UIColor(white: 1, alpha: 0.1)
        tf.layer.cornerRadius = 8
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        tf.leftViewMode = .always
        tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        tf.rightViewMode = .always
        tf.heightAnchor.constraint(equalToConstant: 44).isActive = true
        tf.tag = tag
        return tf
    }

    // MARK: actions

    @objc private func handleOverlayTap(_ gr: UITapGestureRecognizer) { dismiss() }
    @objc private func handleDismiss() { dismiss() }

    @objc private func songRowTapped(_ gr: UITapGestureRecognizer) {
        guard let view = gr.view else { return }
        onJump(view.tag)
        dismiss()
    }

    @objc private func toggleEditMode(_ btn: UIButton) {
        editMode = !editMode
        btn.setTitle(editMode ? "Listo" : "Editar", for: .normal)
        buildSongList()
    }

    @objc private func deleteSong(_ btn: UIButton) {
        let songId = btn.tag
        // activeSet retorna una copia (struct), así que editamos lib.sets directamente
        if let setIdx = Store.shared.lib.sets.firstIndex(where: { $0.id == Store.shared.lib.act }) {
            Store.shared.lib.sets[setIdx].s.removeAll { $0 == songId }
        }
        Store.shared.commit()
        buildSongList()
    }

    @objc private func toggleAddPanel() {
        addVisible = !addVisible
        UIView.animate(withDuration: 0.25) {
            self.addPanel?.isHidden = !self.addVisible
        }
        if addVisible { fieldTitle?.becomeFirstResponder() }
    }

    @objc private func confirmAdd() {
        let title = fieldTitle?.text?.trimmingCharacters(in: .whitespaces) ?? ""
        guard !title.isEmpty else {
            fieldTitle?.layer.borderColor = UIColor.red.cgColor
            fieldTitle?.layer.borderWidth = 1
            return
        }
        let artist = fieldArtist?.text?.trimmingCharacters(in: .whitespaces) ?? ""
        let bpm = Int(fieldBpm?.text?.trimmingCharacters(in: .whitespaces) ?? "") ?? 100
        let rawKey = fieldKey?.text?.trimmingCharacters(in: .whitespaces) ?? ""
        let key = rawKey.isEmpty ? "C" : rawKey

        addNewSong(title: title, artist: artist, bpm: bpm, key: key)

        // Limpiar campos
        fieldTitle?.text = ""; fieldArtist?.text = ""; fieldBpm?.text = ""; fieldKey?.text = ""
        addVisible = false; addPanel?.isHidden = true
        addPanel?.endEditing(true)
    }

    private func addNewSong(title: String, artist: String, bpm: Int, key: String) {
        let store = Store.shared
        let newId = store.newId(store.lib.songs.map { $0.id })
        var song = Song(id: newId, t: title, a: artist)
        song.bpm = bpm; song.k = key
        store.lib.songs.append(song)
        if let setIdx = store.lib.sets.firstIndex(where: { $0.id == store.lib.act }) {
            store.lib.sets[setIdx].s.append(newId)
        } else {
            var newSet = SetList(id: store.newId(store.lib.sets.map { $0.id }), n: "SETLIST EN VIVO")
            newSet.s = [newId]
            store.lib.sets.append(newSet)
            store.lib.act = newSet.id
        }
        store.commit()
        buildSongList()
    }

    // MARK: helpers UI

    private func label(_ text: String, size: CGFloat, bold: Bool, color: UIColor) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = bold ? Theme.title(size, "Bold") : Theme.body(size)
        l.textColor = color
        return l
    }

    private func pillButton(_ text: String) -> UIButton {
        let b = UIButton(type: .custom)
        b.setTitle(text, for: .normal)
        b.titleLabel?.font = Theme.title(13, "Bold")
        b.setTitleColor(.white, for: .normal)
        b.backgroundColor = PILL_BG
        b.layer.cornerRadius = 10
        b.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        b.heightAnchor.constraint(equalToConstant: 32).isActive = true
        return b
    }

    private func badgeView(_ text: String) -> UIView {
        let l = UILabel()
        l.text = text
        l.font = Theme.body(11)
        l.textColor = DIM
        l.textAlignment = .center
        let v = UIView()
        v.backgroundColor = PILL_BG
        v.layer.cornerRadius = 6
        v.addSubview(l)
        l.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: v.topAnchor, constant: 2),
            l.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -2),
            l.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 6),
            l.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -6)
        ])
        return v
    }

    private func activeSetName() -> String { return Store.shared.activeSet?.n ?? "SETLIST" }
    private func songCountText() -> String {
        let n = Store.shared.stageSongs.count
        return "\(n) canción\(n != 1 ? "es" : "")"
    }

    // MARK: animaciones

    private func animateIn() {
        guard let sl = sheet, let root = parentView else { return }
        sl.alpha = 0
        overlay?.alpha = 0
        let targetY = root.bounds.height - sl.bounds.height
        UIView.animate(withDuration: 0.32, delay: 0, options: .curveEaseOut) {
            sl.frame = CGRect(x: 0, y: targetY, width: root.bounds.width, height: sl.bounds.height)
            sl.alpha = 1
            self.overlay?.alpha = 1
        }
    }

    private func animateOut(_ completion: @escaping () -> Void) {
        guard let sl = sheet, let root = parentView else { completion(); return }
        UIView.animate(withDuration: 0.26, delay: 0, options: .curveEaseIn, animations: {
            sl.frame = CGRect(x: 0, y: root.bounds.height, width: root.bounds.width, height: sl.bounds.height)
            sl.alpha = 0
            self.overlay?.alpha = 0
        }, completion: { _ in completion() })
    }
}
