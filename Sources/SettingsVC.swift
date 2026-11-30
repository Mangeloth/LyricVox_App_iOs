import UIKit

/// Ajustes: pasar canciones y respaldo, letra y apariencia, BPM/tono, Deck, copias automáticas.
final class SettingsVC: UITableViewController {
    // La sección Deck solo aparece si se activa «Funciones experimentales» (uso personal).
    private var ids: [String] { return ["link", "envio", "letra", "bpm", "copias"] + (Prefs.showExp ? ["deck"] : []) + ["acerca", "exp"] }
    private var sectionTitles: [String] {
        let t = ["ENLACE CON WEARVOX", "PASAR CANCIONES Y RESPALDO", "LETRA Y APARIENCIA", "BPM Y TONALIDAD", "COPIAS AUTOMÁTICAS"]
        return t + (Prefs.showExp ? ["EXPERIMENTAL · DECK (SOLO USO PERSONAL)"] : []) + ["ACERCA DE", "AVANZADO"]
    }
    private var helpKeys: [String?] {
        return [nil, "envio", "guia", "bpm", nil] + (Prefs.showExp ? ["deck"] : []) + [nil, nil]
    }

    init() { super.init(style: .grouped) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "AJUSTES"
        Theme.styleTable(tableView)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .storeChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .deckStatus, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .hubStatus, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    @objc private func refresh() { if isViewLoaded { tableView.reloadData() } }

    private func ago(_ t: Double) -> String {
        let m = Int((Date().timeIntervalSince1970 - t) / 60)
        if m < 2 { return "hace un momento" }
        if m < 90 { return "hace " + String(m) + " min" }
        let h = m / 60
        if h < 36 { return "hace " + String(h) + " h" }
        return "hace " + String(h / 24) + " días"
    }

    // MARK: tabla

    override func numberOfSections(in tableView: UITableView) -> Int { return sectionTitles.count }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let v = UIView()
        let l = UILabel()
        l.text = sectionTitles[section]
        l.font = Theme.title(13, "SemiBold")
        l.textColor = Theme.dim
        l.frame = CGRect(x: 16, y: 14, width: 280, height: 20)
        v.addSubview(l)
        if helpKeys[section] != nil {
            let b = UIButton(type: .system)
            b.setTitle("?", for: .normal)
            b.titleLabel?.font = Theme.title(15, "Bold")
            b.tintColor = Theme.acc
            b.tag = section
            b.frame = CGRect(x: 290, y: 8, width: 32, height: 28)
            b.addTarget(self, action: #selector(helpTap(_:)), for: .touchUpInside)
            v.addSubview(b)
        }
        return v
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat { return 40 }

    @objc private func helpTap(_ b: UIButton) { if let k = helpKeys[b.tag] { showHelp(k) } }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch ids[section] {
        case "link": return "En WearVox (Hardware o App): Configuración → Red → «Mostrar QR». Al leerlo, LyricVox se enlaza solo y vuelve al escenario. " + Hub.shared.status
        case "envio": return "Exportar te deja elegir carpeta y nombre en Archivos. «Respaldo completo» guarda además tus ajustes. También se guarda una copia diaria en Archivos > En mi iPhone > LyricVox > Respaldos."
        case "bpm": return "La clave gratuita de GetSongBPM solo hace falta para el tono; el BPM se busca sin clave."
        case "deck": return DeckSync.shared.status
        case "copias": return "Se guardan solas una vez al día y antes de importar, mover o borrar."
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, willDisplayFooterView view: UIView, forSection section: Int) {
        if let h = view as? UITableViewHeaderFooterView { h.textLabel?.textColor = Theme.dim; h.textLabel?.font = Theme.body(12) }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch ids[section] {
        case "link": return Hub.shared.linked ? 3 : 2
        case "envio": return 3
        case "letra": return 2
        case "bpm": return 1
        case "deck": return 4
        case "copias": return max(1, Store.shared.snapshots.count)
        case "exp": return 1
        default: return 2
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        let r = indexPath.row
        switch ids[indexPath.section] {
        case "exp":
            c.textLabel?.text = "Funciones experimentales"
            c.detailTextLabel?.text = "Muestra la sincronización con Deck (uso personal)"
            let sw = UISwitch(); sw.isOn = Prefs.showExp; sw.onTintColor = Theme.acc
            sw.addAction(.valueChanged) { Prefs.showExp = sw.isOn; self.tableView.reloadData() }
            c.accessoryView = sw
            c.selectionStyle = .none
        case "link":
            if r == 0 { c.textLabel?.text = "Escanear QR de WearVox…"; c.textLabel?.textColor = Theme.acc; c.detailTextLabel?.text = "Con la cámara" }
            else if r == 1 { c.textLabel?.text = "Estado"; c.detailTextLabel?.text = Hub.shared.status + (Hub.shared.peers.isEmpty ? "" : " · " + Hub.shared.peers.joined(separator: ", ")); c.selectionStyle = .none }
            else { c.textLabel?.text = "Quitar enlace"; c.textLabel?.textColor = Theme.danger; c.detailTextLabel?.text = "WearVox ya no podrá controlar esta app" }
        case "envio":
            c.textLabel?.textColor = Theme.acc
            if r == 0 { c.textLabel?.text = "Exportar biblioteca…"; c.detailTextLabel?.text = String(Store.shared.lib.songs.count) + " canciones · eliges dónde guardar" }
            else if r == 1 { c.textLabel?.text = "Respaldo completo…"; c.detailTextLabel?.text = "Canciones, setlists y todos tus ajustes" }
            else { c.textLabel?.text = "Importar archivo…"; c.detailTextLabel?.text = "Desde el teléfono, iCloud o la Deck" }
        case "letra":
            c.accessoryType = .disclosureIndicator
            if r == 0 { c.textLabel?.text = "Letra, apariencia y rendimiento"; c.detailTextLabel?.text = "Tamaño, estilo, colores, fondo animado, modo ligero" }
            else { c.textLabel?.text = "Guía rápida"; c.detailTextLabel?.text = "Cómo usar LyricVox" }
        case "bpm":
            c.textLabel?.text = "Clave de GetSongBPM"
            c.detailTextLabel?.text = Prefs.gsb.isEmpty ? "Sin clave (solo BPM)" : "Guardada · " + String(repeating: "•", count: min(12, Prefs.gsb.count))
            c.accessoryType = .disclosureIndicator
        case "deck":
            c.accessoryType = .none
            switch r {
            case 0: c.textLabel?.text = "Dirección de la Deck"; c.detailTextLabel?.text = Prefs.deckHost.isEmpty ? "Sin Deck" : Prefs.deckHost; c.accessoryType = .disclosureIndicator
            case 1: c.textLabel?.text = "PIN de la Deck"; c.detailTextLabel?.text = Prefs.deckPin.isEmpty ? "Sin PIN" : "••••••"; c.accessoryType = .disclosureIndicator
            case 2: c.textLabel?.text = "Sincronizar ahora"; c.textLabel?.textColor = Theme.acc; c.detailTextLabel?.text = "Mezcla esta biblioteca con la de la Deck"
            default:
                c.textLabel?.text = "Revisar cambios pendientes"
                c.textLabel?.textColor = DeckSync.shared.pending == nil ? Theme.dim : Theme.acc
                c.detailTextLabel?.text = DeckSync.shared.pending == nil ? "Nada por revisar" : "Hay diferencias que decidir"
            }
        case "copias":
            let S = Store.shared.snapshots
            if S.isEmpty {
                c.textLabel?.text = "Todavía no hay copias"
                c.textLabel?.textColor = Theme.dim
            } else {
                let s = S[r]
                c.textLabel?.text = ago(s.t) + " · " + String(s.n) + " canciones"
                c.detailTextLabel?.text = s.why + " — toca para restaurar"
            }
        default:
            c.textLabel?.text = r == 0 ? "LyricVox nativo (iOS)" : "Versión"
            c.detailTextLabel?.text = r == 0 ? "Mike's Customs Veracruz" : (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
            c.selectionStyle = .none
        }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let r = indexPath.row
        switch ids[indexPath.section] {
        case "link":
            if r == 0 { scanQR() }
            else if r == 2 { ask("¿Quitar el enlace?", "WearVox ya no podrá controlar esta app hasta escanear el QR otra vez.", ok: "Quitar", destructive: true) { Hub.shared.unlink(); self.tableView.reloadData() } }
        case "envio":
            if r == 0 { exportToFiles() } else if r == 1 { exportToFiles(full: true) } else { importFromFiles() }
        case "letra":
            if r == 0 { navigationController?.pushViewController(AppearanceVC(), animated: true) } else { showHelp("guia") }
        case "bpm":
            askRaw("Clave de GetSongBPM", "Es gratuita en getsongbpm.com/api. Déjala vacía para quitarla.", placeholder: "clave", initial: Prefs.gsb) { v in
                Prefs.gsb = v
                self.tableView.reloadData()
            }
        case "deck":
            switch r {
            case 0:
                askRaw("Dirección de la Deck", "Ej. 192.168.1.50 o stagevox.local", placeholder: "dirección", initial: Prefs.deckHost) { v in
                    Prefs.deckHost = v
                    Hub.shared.reconnect()
                    DeckSync.shared.setStatus(v.isEmpty ? "Sin Deck configurada" : "Deck: " + v)
                }
            case 1:
                askRaw("PIN de la Deck", "6 números", placeholder: "000000", initial: Prefs.deckPin, keyboard: .numberPad) { v in
                    Prefs.deckPin = String(v.filter { $0.isNumber }.prefix(6))
                    Hub.shared.reconnect()
                    self.tableView.reloadData()
                }
            case 2: syncNow()
            default: if let p = DeckSync.shared.pending { openReview(p) }
            }
        case "copias":
            let S = Store.shared.snapshots
            guard r < S.count else { return }
            let s = S[r]
            ask("¿Restaurar la copia de " + ago(s.t) + "?", "Vuelves a ese momento (" + String(s.n) + " canciones). Antes se guarda una copia del estado actual.", ok: "Restaurar", destructive: true) {
                if !Store.shared.restore(s) { self.toast("No se pudo restaurar esa copia") }
            }
        default: break
        }
    }

    // MARK: enlace con WearVox

    private func scanQR() {
        let vc = QRScanVC()
        vc.onCode = { [weak self] txt in
            guard let self = self else { return }
            if let w = Hub.shared.link(txt) {
                self.toast("QR leído", w.0.isEmpty ? "Conectando con WearVox…" : "Si no conecta, une el teléfono a la red «" + w.0 + "» (clave «" + w.1 + "»).")
            } else { self.toast("Ese QR no es de WearVox") }
            self.tableView.reloadData()
        }
        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true, completion: nil)
    }

    // MARK: Deck

    private func syncNow() {
        guard DeckSync.shared.configured else { toast("Falta la dirección de la Deck"); return }
        DeckSync.shared.setStatus("Sincronizando…")
        DeckSync.shared.run(nil) { out in self.handle(out) }
    }

    private func handle(_ out: SyncOutcome) {
        switch out {
        case .ok(let m): DeckSync.shared.pending = nil; DeckSync.shared.setStatus(m)
        case .review(let r): DeckSync.shared.pending = r; DeckSync.shared.setStatus("Hay cambios por revisar"); openReview(r)
        case .pin: DeckSync.shared.setStatus("La Deck pide el PIN o es incorrecto"); toast("PIN de la Deck", "Escríbelo en «PIN de la Deck».")
        case .offline(let m): DeckSync.shared.setStatus("Sin Deck · cambios guardados aquí"); toast("No se pudo conectar", m)
        }
        tableView.reloadData()
    }

    private func openReview(_ r: MergeResult) {
        let vc = ReviewVC(result: r) { choices in
            DeckSync.shared.run(choices) { out in self.handle(out) }
        }
        navigationController?.pushViewController(vc, animated: true)
    }
}

/// Revisar antes de sincronizar: elegir qué conservar cuando una canción cambió en los dos lados.
final class ReviewVC: UITableViewController {
    private let result: MergeResult
    private var choices: [String: String] = [:]
    private let go: ([String: String]) -> Void

    init(result: MergeResult, go: @escaping ([String: String]) -> Void) {
        self.result = result
        self.go = go
        super.init(style: .grouped)
        for it in result.review { choices[it.key] = it.def }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Revisar antes de sincronizar"
        Theme.styleTable(tableView)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Sincronizar", style: .done, target: self, action: #selector(sync))
    }

    @objc private func sync() {
        navigationController?.popViewController(animated: true)
        go(choices)
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return "Elige qué conservar. Nada se pierde hasta que pulses «Sincronizar»."
    }

    override func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let h = view as? UITableViewHeaderFooterView { h.textLabel?.textColor = Theme.dim; h.textLabel?.font = Theme.body(13) }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { return 1 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return result.review.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let it = result.review[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.textLabel?.text = it.title
        let cur = it.options.first { $0.value == choices[it.key] }?.label ?? ""
        c.detailTextLabel?.text = it.detail + " → " + cur
        c.detailTextLabel?.numberOfLines = 0
        c.accessoryType = .disclosureIndicator
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let it = result.review[indexPath.row]
        let a = UIAlertController(title: it.title, message: it.detail, preferredStyle: .actionSheet)
        for o in it.options {
            a.addAction(UIAlertAction(title: (choices[it.key] == o.value ? "✓ " : "") + o.label, style: .default, handler: { _ in
                self.choices[it.key] = o.value
                self.tableView.reloadRows(at: [indexPath], with: .none)
            }))
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        if let p = a.popoverPresentationController, let cell = tableView.cellForRow(at: indexPath) { p.sourceView = cell; p.sourceRect = cell.bounds }
        present(a, animated: true, completion: nil)
    }
}
