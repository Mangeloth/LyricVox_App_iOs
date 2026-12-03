import UIKit

/// Un setlist: sus canciones en orden (reordenar, quitar, agregar), datos del evento, candado y activación.
final class SetDetailVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let setId: Int
    private let table = UITableView(frame: .zero, style: .plain)

    init(setId: Int) {
        self.setId = setId
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    private var curSet: SetList? { return Store.shared.setlist(setId) }
    private var locked: Bool { return (curSet?.lk ?? 0) == 1 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        table.translatesAutoresizingMaskIntoConstraints = false
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 56
        Theme.styleTable(table)
        view.addSubview(table)
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.topAnchor), table.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor), table.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .storeChanged, object: nil)
        refresh()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func refresh() {
        guard isViewLoaded else { return }
        guard let s = curSet else { navigationController?.popViewController(animated: true); return }
        title = s.n
        let add = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addSongs))
        add.isEnabled = !locked
        let more = UIBarButtonItem(title: "Más", style: .plain, target: self, action: #selector(more(_:)))
        let edit = UIBarButtonItem(title: table.isEditing ? "Listo" : "Orden", style: .plain, target: self, action: #selector(toggleEdit))
        edit.isEnabled = !locked
        navigationItem.rightBarButtonItems = [more, add, edit]
        table.reloadData()
    }

    @objc private func toggleEdit() {
        table.setEditing(!table.isEditing, animated: true)
        refresh()
    }

    @objc private func addSongs() {
        guard let s = curSet else { return }
        let vc = SongPickerVC(exclude: s.s) { ids in
            Store.shared.mutateSet(self.setId) { $0.s.append(contentsOf: ids) }
        }
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func more(_ b: UIBarButtonItem) {
        guard let s = curSet else { return }
        let a = DAlert(title: s.n, message: nil, preferredStyle: .actionSheet)
        a.addAction(DAction(title: Store.shared.lib.act == s.id ? "● En escenario · ir al Escenario" : "▶ Al escenario", style: .default, handler: { _ in
            Store.shared.activate(s.id)
            if let first = Store.shared.songs(of: s).first { Store.shared.setCurrent(first.id) }
            self.tabBarController?.selectedIndex = 0
        }))
        a.addAction(DAction(title: "Datos del evento…", style: .default, handler: { _ in
            self.navigationController?.pushViewController(SetInfoVC(setId: s.id), animated: true)
        }))
        a.addAction(DAction(title: "Cambiar nombre…", style: .default, handler: { _ in
            if self.locked { self.toast("El setlist tiene candado"); return }
            self.askText("Nombre del setlist", "Nombre", initial: s.n) { n in Store.shared.mutateSet(s.id) { $0.n = n.uppercased() } }
        }))
        a.addAction(DAction(title: s.lk == 1 ? "Quitar candado" : "Poner candado", style: .default, handler: { _ in
            Store.shared.mutateSet(s.id) { $0.lk = $0.lk == 1 ? 0 : 1 }
            if self.table.isEditing { self.table.setEditing(false, animated: false) }
        }))
        a.addAction(DAction(title: "Copiar setlist", style: .default, handler: { _ in Store.shared.copySet(s.id); self.toast("Copia creada") }))
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        a.popoverPresentationController?.barButtonItem = b
        present(a, animated: true, completion: nil)
    }

    // MARK: tabla

    func numberOfSections(in tableView: UITableView) -> Int { return 1 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let n = Store.shared.songs(of: curSet ?? SetList(id: 0, n: "")).count
        if n == 0 { table.backgroundView = emptyLabel() } else { table.backgroundView = nil }
        return n
    }

    private func emptyLabel() -> UILabel {
        let l = UILabel()
        l.text = "Setlist vacío.\nToca ＋ para agregar canciones."
        l.numberOfLines = 0
        l.textAlignment = .center
        l.textColor = Theme.dim
        l.font = Theme.body(15)
        return l
    }

    private var items: [Song] { return Store.shared.songs(of: curSet ?? SetList(id: 0, n: "")) }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let s = curSet else { return nil }
        let bits = [s.a, s.vn, s.ci, s.dt].filter { !$0.isEmpty }
        return (s.lk == 1 ? "🔒 " : "") + bits.joined(separator: " · ")
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let h = view as? UITableViewHeaderFooterView { h.textLabel?.textColor = Theme.dim; h.textLabel?.font = Theme.body(12); h.contentView.backgroundColor = Theme.bg2 }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let s = items[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.textLabel?.text = String(indexPath.row + 1) + ".  " + s.t
        c.detailTextLabel?.text = (s.a.isEmpty ? "" : s.a + " · ") + String(s.bpm) + " BPM · " + s.keyName
        return c
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let s = items[indexPath.row]
        let a = DAlert(title: s.t, message: nil, preferredStyle: .actionSheet)
        a.addAction(DAction(title: "Cargar en el escenario", style: .default, handler: { _ in
            Store.shared.activate(self.setId)
            Store.shared.setCurrent(s.id)
            self.tabBarController?.selectedIndex = 0
        }))
        a.addAction(DAction(title: "Abrir para editar", style: .default, handler: { _ in
            self.navigationController?.pushViewController(SongEditorVC(id: s.id), animated: true)
        }))
        a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
        if let p = a.popoverPresentationController, let cell = tableView.cellForRow(at: indexPath) { p.sourceView = cell; p.sourceRect = cell.bounds }
        present(a, animated: true, completion: nil)
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool { return !locked }
    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool { return !locked }
    func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle { return .delete }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, let s = curSet else { return }
        let id = items[indexPath.row].id
        Store.shared.mutateSet(s.id) { st in if let i = st.s.firstIndex(of: id) { st.s.remove(at: i) } }
    }

    func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard let s = curSet else { return }
        var ids = items.map { $0.id }
        let m = ids.remove(at: sourceIndexPath.row)
        ids.insert(m, at: destinationIndexPath.row)
        Store.shared.mutateSet(s.id) { $0.s = ids }
    }
}

/// Elegir varias canciones de la biblioteca para agregarlas a un setlist.
final class SongPickerVC: UITableViewController, UISearchResultsUpdating {
    private let exclude: [Int]
    private let done: ([Int]) -> Void
    private var all: [Song] = []
    private var shown: [Song] = []
    private var picked: [Int] = []
    private let search = UISearchController(searchResultsController: nil)

    init(exclude: [Int], done: @escaping ([Int]) -> Void) {
        self.exclude = exclude
        self.done = done
        super.init(style: .plain)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Agregar canciones"
        Theme.styleTable(tableView)
        tableView.rowHeight = 56
        all = Store.shared.lib.songs.sorted { $0.t.folded < $1.t.folded }
        shown = all
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Agregar", style: .done, target: self, action: #selector(finish))
        updateTitle()
    }

    private func updateTitle() { navigationItem.rightBarButtonItem?.title = picked.isEmpty ? "Agregar" : "Agregar (" + String(picked.count) + ")" }

    func updateSearchResults(for searchController: UISearchController) {
        let q = (searchController.searchBar.text ?? "").folded
        shown = q.isEmpty ? all : all.filter { ($0.t + " " + $0.a).folded.contains(q) }
        tableView.reloadData()
    }

    @objc private func finish() {
        done(picked)
        navigationController?.popViewController(animated: true)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return shown.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let s = shown[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.textLabel?.text = s.t
        let already = exclude.contains(s.id)
        c.detailTextLabel?.text = (s.a.isEmpty ? "" : s.a + " · ") + s.f + (already ? " · ya está en el setlist" : "")
        if let i = picked.firstIndex(of: s.id) { c.accessoryType = .checkmark; c.textLabel?.text = String(i + 1) + ".  " + s.t } else { c.accessoryType = .none }
        c.textLabel?.textColor = already ? Theme.dim : Theme.text
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let id = shown[indexPath.row].id
        if let i = picked.firstIndex(of: id) { picked.remove(at: i) } else { picked.append(id) }
        updateTitle()
        tableView.reloadData()
    }
}

/// Datos del evento de un setlist: banda/evento, lugar, ciudad y fecha.
final class SetInfoVC: UIViewController, UITextFieldDelegate {
    private let setId: Int
    private var fields: [UITextField] = []

    init(setId: Int) {
        self.setId = setId
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Datos del evento"
        view.backgroundColor = Theme.bg
        let s = Store.shared.setlist(setId)
        let defs = [("EVENTO O BANDA", s?.a ?? "", "Ej. Boda de Ana y Luis"), ("LUGAR", s?.vn ?? "", "Ej. Salón Las Palmas"), ("CIUDAD", s?.ci ?? "", "Ej. Veracruz"), ("FECHA", s?.dt ?? "", "Ej. 15/11/2026")]
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 14
        st.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            st.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            st.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])
        for d in defs {
            let l = UILabel()
            l.text = d.0
            l.font = Theme.title(12, "SemiBold")
            l.textColor = Theme.dim
            let f = UITextField()
            f.text = d.1
            f.attributedPlaceholder = NSAttributedString(string: d.2, attributes: [.foregroundColor: Theme.dim])
            f.font = Theme.body(17)
            f.textColor = Theme.text
            f.backgroundColor = Theme.cell
            f.layer.cornerRadius = 8
            f.layer.borderWidth = 1
            f.layer.borderColor = Theme.line.cgColor
            f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
            f.leftViewMode = .always
            f.keyboardAppearance = .dark
            f.delegate = self
            f.heightAnchor.constraint(equalToConstant: 44).isActive = true
            let v = UIStackView(arrangedSubviews: [l, f])
            v.axis = .vertical
            v.spacing = 4
            st.addArrangedSubview(v)
            fields.append(f)
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard isMovingFromParent, fields.count == 4 else { return }
        let v = fields.map { ($0.text ?? "").trimmingCharacters(in: .whitespaces) }
        Store.shared.mutateSet(setId) { $0.a = v[0]; $0.vn = v[1]; $0.ci = v[2]; $0.dt = v[3] }
    }
}
