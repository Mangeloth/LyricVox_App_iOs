import UIKit

/// Pantalla «Biblioteca»: carpetas y setlists, búsqueda en toda la biblioteca y aviso de respaldo.
final class LibraryVC: UITableViewController, UISearchResultsUpdating {
    private let search = UISearchController(searchResultsController: nil)
    private let seg = UISegmentedControl(items: ["CARPETAS", "SETLISTS"])
    private var results: [Song] = []

    private var searching: Bool { return search.isActive && !((search.searchBar.text ?? "").isEmpty) }
    private var sets: Bool { return seg.selectedSegmentIndex == 1 }

    init() { super.init(style: .plain) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        seg.selectedSegmentIndex = 0
        seg.tintColor = Theme.acc
        seg.frame = CGRect(x: 0, y: 0, width: 230, height: 30)
        seg.addTarget(self, action: #selector(segChanged), for: .valueChanged)
        navigationItem.titleView = seg
        Theme.styleTable(tableView)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.placeholder = "Buscar en títulos y artistas"
        search.searchBar.autocapitalizationType = .none
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        navigationItem.rightBarButtonItems = [UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(plus(_:))), UIBarButtonItem(title: "Más", style: .plain, target: self, action: #selector(more(_:)))]
        if Prefs.lastExport == 0 { Prefs.lastExport = Date().timeIntervalSince1970 }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .storeChanged, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    @objc private func segChanged() { refresh() }

    @objc private func refresh() {
        guard isViewLoaded else { return }
        updateBanner()
        tableView.reloadData()
    }

    func updateSearchResults(for searchController: UISearchController) {
        let q = (searchController.searchBar.text ?? "").folded
        results = q.isEmpty ? [] : Store.shared.lib.songs.filter { ($0.t + " " + $0.a).folded.contains(q) }
            .sorted { $0.t.folded < $1.t.folded }
        tableView.reloadData()
    }

    // MARK: aviso de respaldo (7 días)

    private func updateBanner() {
        let now = Date().timeIntervalSince1970
        let days = Int((now - Prefs.lastExport) / 86400)
        guard days >= 7, now > Prefs.snooze, !Store.shared.lib.songs.isEmpty else { tableView.tableHeaderView = nil; return }
        let w = tableView.bounds.width
        let v = UIView(frame: CGRect(x: 0, y: 0, width: w, height: 92))
        v.backgroundColor = UIColor(red: 40.0 / 255, green: 22.0 / 255, blue: 10.0 / 255, alpha: 1)
        let l = UILabel(frame: CGRect(x: 16, y: 8, width: w - 32, height: 40))
        l.numberOfLines = 2
        l.font = Theme.body(14)
        l.textColor = Theme.text
        l.text = "Hace " + String(days) + " días que no exportas tu biblioteca. Guarda una copia en Archivos por si algo falla."
        l.autoresizingMask = [.flexibleWidth]
        v.addSubview(l)
        let b1 = UIButton(type: .system)
        b1.setTitle("Exportar ahora", for: .normal)
        b1.titleLabel?.font = Theme.title(16, "Bold")
        b1.setTitleColor(UIColor.black, for: .normal)
        b1.backgroundColor = Theme.acc
        b1.layer.cornerRadius = 8
        b1.frame = CGRect(x: 16, y: 52, width: 150, height: 32)
        b1.addTarget(self, action: #selector(bannerExport), for: .touchUpInside)
        let b2 = UIButton(type: .system)
        b2.setTitle("Recordarme en 3 días", for: .normal)
        b2.titleLabel?.font = Theme.body(14)
        b2.setTitleColor(Theme.dim, for: .normal)
        b2.frame = CGRect(x: 176, y: 52, width: 170, height: 32)
        b2.addTarget(self, action: #selector(bannerSnooze), for: .touchUpInside)
        v.addSubview(b1)
        v.addSubview(b2)
        tableView.tableHeaderView = v
    }

    @objc private func bannerExport() { exportToFiles(full: true) }

    @objc private func bannerSnooze() {
        Prefs.snooze = Date().timeIntervalSince1970 + 3 * 86400
        updateBanner()
    }

    // MARK: menú ＋

    /// ＋ crea lo que toca según la pestaña: carpeta (Canciones) o setlist (Setlists). Las canciones se crean dentro de cada carpeta.
    @objc private func plus(_ b: UIBarButtonItem) {
        if seg.selectedSegmentIndex == 1 {
            askText("Nuevo setlist", "Nombre del setlist") { n in
                let s = Store.shared.addSet(n)
                self.refresh()
                self.navigationController?.pushViewController(SetDetailVC(setId: s.id), animated: true)
            }
        } else {
            askText("Nueva carpeta", "Nombre de la carpeta") { Store.shared.addFolder($0) }
        }
    }

    @objc private func more(_ b: UIBarButtonItem) {
        let a = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Importar archivo…", style: .default, handler: { _ in self.importFromFiles() }))
        a.addAction(UIAlertAction(title: "Cargar canción de ejemplo", style: .default, handler: { _ in Store.shared.addDemo() }))
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.barButtonItem = b
        present(a, animated: true, completion: nil)
    }

    // MARK: tabla

    override func numberOfSections(in tableView: UITableView) -> Int { return 1 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if searching { return results.count }
        if sets { return Store.shared.lib.sets.count }
        return 1 + Store.shared.lib.fol.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.accessoryType = .disclosureIndicator
        if searching {
            let s = results[indexPath.row]
            c.textLabel?.text = s.t
            c.detailTextLabel?.text = s.a + (s.a.isEmpty ? "" : " · ") + "📁 " + s.f + " · " + String(s.bpm) + " BPM · " + s.keyName
            return c
        }
        let L = Store.shared.lib
        if sets {
            let st = L.sets[indexPath.row]
            let n = Store.shared.songs(of: st).count
            c.textLabel?.text = (L.act == st.id ? "▶  " : "🎵  ") + st.n + (st.lk == 1 ? "  🔒" : "")
            let bits = [st.vn, st.dt].filter { !$0.isEmpty }
            c.detailTextLabel?.text = String(n) + (n == 1 ? " canción" : " canciones") + (bits.isEmpty ? "" : " · " + bits.joined(separator: " · ")) + (L.act == st.id ? " · en el escenario" : "")
            return c
        }
        if indexPath.row == 0 {
            c.textLabel?.text = "🎤  TODAS LAS CANCIONES"
            c.detailTextLabel?.text = String(L.songs.count) + (L.songs.count == 1 ? " letra" : " letras")
        } else {
            let f = L.fol[indexPath.row - 1]
            let n = Store.shared.count(in: f)
            c.textLabel?.text = "📁  " + f
            c.detailTextLabel?.text = String(n) + (n == 1 ? " letra" : " letras")
        }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if searching {
            navigationController?.pushViewController(SongEditorVC(id: results[indexPath.row].id), animated: true)
            return
        }
        if sets {
            navigationController?.pushViewController(SetDetailVC(setId: Store.shared.lib.sets[indexPath.row].id), animated: true)
            return
        }
        let folder: String? = indexPath.row == 0 ? nil : Store.shared.lib.fol[indexPath.row - 1]
        navigationController?.pushViewController(SongListVC(folder: folder), animated: true)
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        if searching { return nil }
        if sets {
            let st = Store.shared.lib.sets[indexPath.row]
            let del = UIContextualAction(style: .destructive, title: "Borrar") { _, _, done in
                if st.lk == 1 { self.toast("El setlist tiene candado"); done(false); return }
                self.ask("¿Borrar el setlist «" + st.n + "»?", "Las canciones no se borran, solo el setlist.", ok: "Borrar", destructive: true) { Store.shared.deleteSet(st.id) }
                done(true)
            }
            let cp = UIContextualAction(style: .normal, title: "Copiar") { _, _, done in Store.shared.copySet(st.id); done(true) }
            cp.backgroundColor = UIColor(red: 0.16, green: 0.43, blue: 0.86, alpha: 1)
            let go = UIContextualAction(style: .normal, title: "Escenario") { _, _, done in Store.shared.activate(st.id); self.tabBarController?.selectedIndex = 0; done(true) }
            go.backgroundColor = Theme.acc
            return UISwipeActionsConfiguration(actions: [del, cp, go])
        }
        if indexPath.row == 0 { return nil }
        let f = Store.shared.lib.fol[indexPath.row - 1]
        let ren = UIContextualAction(style: .normal, title: "Renombrar") { _, _, done in
            self.askText("Renombrar carpeta", "Nuevo nombre", initial: f) { Store.shared.renameFolder(f, to: $0) }
            done(true)
        }
        ren.backgroundColor = UIColor(red: 0.16, green: 0.43, blue: 0.86, alpha: 1)
        let del = UIContextualAction(style: .destructive, title: "Borrar") { _, _, done in
            let n = Store.shared.count(in: f)
            self.ask("¿Borrar la carpeta «" + f + "»?", n > 0 ? "Sus " + String(n) + " canciones pasan a GENERAL." : nil, ok: "Borrar", destructive: true) {
                Store.shared.deleteFolder(f)
            }
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [del, ren])
    }
}

/// Pantalla para pegar una letra (con [SECCIÓN] o con tiempos [mm:ss.xx]) y crear la canción.
final class PasteVC: UIViewController {
    private let tv = UITextView()
    private let go: (String) -> Void

    init(_ go: @escaping (String) -> Void) {
        self.go = go
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Pegar letra"
        view.backgroundColor = Theme.bg
        tv.frame = view.bounds
        tv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tv.backgroundColor = Theme.bg
        tv.textColor = Theme.text
        tv.font = UIFont(name: "Menlo", size: 15) ?? UIFont.systemFont(ofSize: 15)
        tv.keyboardAppearance = .dark
        tv.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        view.addSubview(tv)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Crear", style: .done, target: self, action: #selector(create))
        tv.becomeFirstResponder()
    }

    @objc private func create() {
        let t = tv.text ?? ""
        if t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { toast("Pega primero la letra"); return }
        navigationController?.popViewController(animated: false)
        go(t)
    }
}

extension UIViewController {
    /// Crea una canción desde texto pegado (acepta [SECCIÓN] y formato LRC con tiempos), dentro de la carpeta dada.
    func startPaste(folder: String?) {
        let vc = PasteVC { text in
            let p = parseLyrics(text)
            let s = Store.shared.newSong(folder: folder, title: p.title.map { $0.uppercased() } ?? "NUEVA CANCIÓN")
            var c = s
            c.secs = p.secs
            c.a = p.artist ?? ""
            Store.shared.update(c)
            self.navigationController?.pushViewController(SongEditorVC(id: c.id), animated: true)
        }
        navigationController?.pushViewController(vc, animated: true)
    }

    /// Menú ＋ dentro de una carpeta: canción nueva o pegar letra.
    func presentNewSongMenu(folder: String?, from b: UIBarButtonItem) {
        let a = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Nueva canción", style: .default, handler: { _ in
            let s = Store.shared.newSong(folder: folder)
            self.navigationController?.pushViewController(SongEditorVC(id: s.id), animated: true)
        }))
        a.addAction(UIAlertAction(title: "Pegar letra…", style: .default, handler: { _ in self.startPaste(folder: folder) }))
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.barButtonItem = b
        present(a, animated: true, completion: nil)
    }
}
