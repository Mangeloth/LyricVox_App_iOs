import UIKit

/// Canciones de una carpeta (o de toda la biblioteca): scroll nativo, índice A–Z, búsqueda, orden,
/// deslizar para mover o borrar, y modo «Seleccionar» para mover o borrar varias a la vez.
final class SongListVC: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating {
    private let folder: String?
    private let table = UITableView(frame: .zero, style: .plain)
    private let search = UISearchController(searchResultsController: nil)
    private var sections: [(title: String, songs: [Song])] = []
    private var sortKey: String = UserDefaults.standard.string(forKey: "lv.sort") ?? "t"
    private var query = ""
    private var reordering = false

    private let sorts: [(key: String, name: String)] = [("t", "Título"), ("a", "Artista"), ("k", "Tono"), ("b", "BPM"), ("n", "Como se añadió"), ("m", "Manual")]

    init(folder: String?) {
        self.folder = folder
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = folder ?? "TODAS"
        view.backgroundColor = Theme.bg
        table.translatesAutoresizingMaskIntoConstraints = false
        table.dataSource = self
        table.delegate = self
        table.allowsMultipleSelectionDuringEditing = true
        table.rowHeight = 56
        Theme.styleTable(table)
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.placeholder = "Buscar"
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        setNavButtons(editing: false)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .storeChanged, object: nil)
        rebuild()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        rebuild()
    }

    @objc private func refresh() { if isViewLoaded { rebuild() } }

    func updateSearchResults(for searchController: UISearchController) {
        query = (searchController.searchBar.text ?? "").folded
        rebuild()
    }

    // MARK: datos

    private func letter(_ s: String) -> String {
        guard let c = s.folded.uppercased().first else { return "#" }
        return ("A"..."Z").contains(String(c)) ? String(c) : "#"
    }

    private func rebuild() {
        var list = Store.shared.lib.songs.filter { folder == nil || $0.f == folder! }
        if !query.isEmpty { list = list.filter { ($0.t + " " + $0.a).folded.contains(query) } }
        let cmp: (String, String) -> Bool = { $0.folded < $1.folded }
        switch sortKey {
        case "a": list.sort { $0.a.folded == $1.a.folded ? cmp($0.t, $1.t) : cmp($0.a, $1.a) }
        case "k": list.sort { ($0.k, $0.mn, $0.t.folded) < ($1.k, $1.mn, $1.t.folded) }
        case "b": list.sort { $0.bpm == $1.bpm ? cmp($0.t, $1.t) : $0.bpm < $1.bpm }
        case "n": break
        case "m": list = query.isEmpty ? Store.shared.ordered(list, folder: folder) : list
        default: list.sort { cmp($0.t, $1.t) }
        }
        if sortKey == "t" || sortKey == "a" {
            var groups: [String: [Song]] = [:]
            var order: [String] = []
            for s in list {
                let l = letter(sortKey == "a" ? (s.a.isEmpty ? "#" : s.a) : s.t)
                if groups[l] == nil { groups[l] = []; order.append(l) }
                groups[l]!.append(s)
            }
            order.sort { a, b in a == "#" ? false : (b == "#" ? true : a < b) }
            sections = order.map { (title: $0, songs: groups[$0]!) }
        } else {
            sections = list.isEmpty ? [] : [(title: "", songs: list)]
        }
        table.reloadData()
        let n = list.count
        navigationItem.prompt = nil
        if n == 0 && query.isEmpty {
            let l = UILabel()
            l.text = "Carpeta vacía.\nUsa ＋ en Biblioteca para importar letras."
            l.numberOfLines = 0
            l.textAlignment = .center
            l.textColor = Theme.dim
            l.font = Theme.body(15)
            table.backgroundView = l
        } else {
            table.backgroundView = nil
        }
    }

    private func song(at ip: IndexPath) -> Song { return sections[ip.section].songs[ip.row] }

    // MARK: botones

    private func setNavButtons(editing: Bool) {
        if editing {
            navigationItem.rightBarButtonItems = [UIBarButtonItem(title: "Cancelar", style: .done, target: self, action: #selector(endSelect))]
            let mv = UIBarButtonItem(title: "Mover a…", style: .plain, target: self, action: #selector(moveSelected))
            let sp = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
            let dl = UIBarButtonItem(title: "Borrar", style: .plain, target: self, action: #selector(deleteSelected))
            dl.tintColor = Theme.danger
            toolbarItems = [mv, sp, dl]
            navigationController?.setToolbarHidden(false, animated: true)
        } else {
            let add = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addSong(_:)))
            let sel = UIBarButtonItem(title: "Seleccionar", style: .plain, target: self, action: #selector(startSelect))
            let ord = UIBarButtonItem(title: "Orden", style: .plain, target: self, action: #selector(pickSort(_:)))
            if sortKey == "m" {
                let ro = UIBarButtonItem(title: reordering ? "Listo" : "Mover", style: .plain, target: self, action: #selector(toggleReorder))
                navigationItem.rightBarButtonItems = [add, ro, ord]
            } else {
                navigationItem.rightBarButtonItems = [add, sel, ord]
            }
            navigationController?.setToolbarHidden(true, animated: true)
        }
    }

    @objc private func addSong(_ b: UIBarButtonItem) { presentNewSongMenu(folder: folder, from: b) }

    @objc private func toggleReorder() {
        if !query.isEmpty { toast("Quita la búsqueda para reordenar"); return }
        reordering = !reordering
        table.setEditing(reordering, animated: true)
        setNavButtons(editing: false)
    }

    @objc private func startSelect() {
        table.setEditing(true, animated: true)
        setNavButtons(editing: true)
        updateSelTitle()
    }

    @objc private func endSelect() {
        table.setEditing(false, animated: true)
        setNavButtons(editing: false)
        title = folder ?? "TODAS"
    }

    private func updateSelTitle() {
        let n = table.indexPathsForSelectedRows?.count ?? 0
        title = n == 0 ? "Elige canciones" : String(n) + (n == 1 ? " seleccionada" : " seleccionadas")
    }

    private func selectedIds() -> [Int] {
        return (table.indexPathsForSelectedRows ?? []).map { song(at: $0).id }
    }

    @objc private func pickSort(_ b: UIBarButtonItem) {
        let a = UIAlertController(title: "Ordenar por", message: nil, preferredStyle: .actionSheet)
        for s in sorts {
            a.addAction(UIAlertAction(title: (s.key == sortKey ? "✓ " : "") + s.name, style: .default, handler: { _ in
                self.sortKey = s.key
                self.reordering = false
                self.table.setEditing(false, animated: false)
                UserDefaults.standard.set(s.key, forKey: "lv.sort")
                self.setNavButtons(editing: false)
                self.rebuild()
            }))
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.barButtonItem = b
        present(a, animated: true, completion: nil)
    }

    @objc private func moveSelected() {
        let ids = selectedIds()
        if ids.isEmpty { toast("Elige al menos una canción"); return }
        chooseFolder(for: ids)
    }

    @objc private func deleteSelected() {
        let ids = selectedIds()
        if ids.isEmpty { toast("Elige al menos una canción"); return }
        ask("¿Borrar " + String(ids.count) + " canción(es)?", "Se quitan de la biblioteca y de los setlists. Antes se guarda una copia que puedes restaurar en Ajustes.", ok: "Borrar", destructive: true) {
            Store.shared.delete(ids)
            self.endSelect()
        }
    }

    private func chooseFolder(for ids: [Int]) {
        let a = UIAlertController(title: "Mover a…", message: nil, preferredStyle: .actionSheet)
        for f in Store.shared.lib.fol {
            a.addAction(UIAlertAction(title: "📁 " + f, style: .default, handler: { _ in
                Store.shared.move(ids, to: f)
                if self.table.isEditing { self.endSelect() }
            }))
        }
        a.addAction(UIAlertAction(title: "＋ Nueva carpeta…", style: .default, handler: { _ in
            self.askText("Nueva carpeta", "Nombre de la carpeta") { n in
                Store.shared.move(ids, to: n.uppercased())
                if self.table.isEditing { self.endSelect() }
            }
        }))
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        if let p = a.popoverPresentationController {
            p.sourceView = view
            p.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 60, width: 1, height: 1)
        }
        present(a, animated: true, completion: nil)
    }

    // MARK: UITableView

    func numberOfSections(in tableView: UITableView) -> Int { return sections.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return sections[section].songs.count }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let t = sections[section].title
        return t.isEmpty ? nil : t
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let h = view as? UITableViewHeaderFooterView {
            h.textLabel?.textColor = Theme.acc
            h.textLabel?.font = Theme.title(14, "Bold")
            h.contentView.backgroundColor = Theme.bg2
        }
    }

    func sectionIndexTitles(for tableView: UITableView) -> [String]? {
        if sortKey == "t" || sortKey == "a" { return sections.map { $0.title } }
        return nil
    }

    func tableView(_ tableView: UITableView, sectionForSectionIndexTitle title: String, at index: Int) -> Int { return index }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = tableView.dequeueReusableCell(withIdentifier: "s") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "s")
        Theme.styleCell(c)
        let s = song(at: indexPath)
        c.textLabel?.text = s.t
        var d = s.a.isEmpty ? "" : s.a + " · "
        if folder == nil { d += "📁 " + s.f + " · " }
        d += String(s.bpm) + " BPM · " + s.keyName
        c.detailTextLabel?.text = d
        if s.dur > 0 {
            let l = UILabel()
            l.text = String(s.dur / 60) + ":" + String(format: "%02d", s.dur % 60)
            l.font = Theme.body(13)
            l.textColor = Theme.dim
            l.sizeToFit()
            c.accessoryView = l
        } else {
            c.accessoryView = nil
        }
        return c
    }

    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool { return reordering }

    func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        return reordering ? .none : (UITableViewCell.EditingStyle(rawValue: 3) ?? .delete)
    }

    func tableView(_ tableView: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool { return !reordering }

    func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard reordering, var ids = sections.first?.songs.map({ $0.id }) else { return }
        let m = ids.remove(at: sourceIndexPath.row)
        ids.insert(m, at: destinationIndexPath.row)
        Store.shared.saveOrder(ids, folder: folder)
        sections = [(title: "", songs: ids.compactMap { Store.shared.song($0) })]
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if reordering { return }
        if tableView.isEditing { updateSelTitle(); return }
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(SongEditorVC(id: song(at: indexPath).id), animated: true)
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        if tableView.isEditing { updateSelTitle() }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let id = song(at: indexPath).id
        let mv = UIContextualAction(style: .normal, title: "Mover") { _, _, done in
            self.chooseFolder(for: [id])
            done(true)
        }
        mv.backgroundColor = UIColor(red: 0.16, green: 0.43, blue: 0.86, alpha: 1)
        let dl = UIContextualAction(style: .destructive, title: "Borrar") { _, _, done in
            Store.shared.delete([id])
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [dl, mv])
    }
}
