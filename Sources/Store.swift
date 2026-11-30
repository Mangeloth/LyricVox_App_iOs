import Foundation

extension Notification.Name {
    static let storeChanged = Notification.Name("lyricvox.storeChanged")
}

struct Snap: Codable {
    var t: Double
    var why: String
    var n: Int
    var file: String
}

enum ImportError: Error { case notLibrary }

/// Biblioteca guardada en el dispositivo (Documentos/library.json, visible en la app Archivos),
/// con copias automáticas diarias y antes de cada cambio grande.
final class Store {
    static let shared = Store()

    var lib = Library()
    /// Borrados hechos aquí que la Deck aún no sabe (para sincronizar).
    var deletedSongs: [Int] = []
    var deletedSets: [Int] = []
    private let fm = FileManager.default
    private let docs: URL
    private let snapDir: URL
    private let autoDir: URL
    private var snaps: [Snap] = []

    private init() {
        docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let sup = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        snapDir = sup.appendingPathComponent("Copias", isDirectory: true)
        autoDir = docs.appendingPathComponent("Respaldos", isDirectory: true)
        try? fm.createDirectory(at: snapDir, withIntermediateDirectories: true, attributes: nil)
        load()
    }

    private var libURL: URL { return docs.appendingPathComponent("library.json") }
    private var idxURL: URL { return snapDir.appendingPathComponent("index.json") }

    // MARK: carga y guardado

    func load() {
        if let d = try? Data(contentsOf: libURL), let L = try? JSONDecoder().decode(Library.self, from: d) {
            lib = L
        } else {
            lib = Library()
            lib.sets = [SetList(id: newId(lib.sets.map { $0.id }), n: "SETLIST 1")]
            lib.act = lib.sets[0].id
        }
        if let d = try? Data(contentsOf: idxURL), let S = try? JSONDecoder().decode([Snap].self, from: d) { snaps = S }
        if !lib.songs.isEmpty && (snaps.first == nil || Date().timeIntervalSince1970 - snaps[0].t > 86400) { snapshot("copia diaria") }
        writeAuto()
    }

    /// Guarda y avisa a las pantallas. Llamar después de cada cambio.
    func commit() {
        if let d = try? JSONEncoder().encode(lib) { try? d.write(to: libURL, options: .atomic) }
        NotificationCenter.default.post(name: .storeChanged, object: nil)
    }

    /// Copia diaria en Documentos/Respaldos (se ve en Archivos > En mi iPhone > LyricVox).
    private func writeAuto() {
        guard !lib.songs.isEmpty else { return }
        let u = autoDir.appendingPathComponent("lyricvox-auto.json")
        let stamp = (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if let s = stamp, Date().timeIntervalSince(s) < 86400 { return }
        try? fm.createDirectory(at: autoDir, withIntermediateDirectories: true, attributes: nil)
        try? exportData().write(to: u, options: .atomic)
    }

    // MARK: identificadores

    func newId(_ used: [Int]) -> Int {
        var i = 0
        repeat { i = 1_000_000 + Int(arc4random_uniform(900_000_000)) * 1000 + Int(arc4random_uniform(1000)) } while used.contains(i)
        return i
    }

    func song(_ id: Int) -> Song? { return lib.songs.first { $0.id == id } }

    func ensureFolder(_ f: String) {
        if !f.isEmpty && !lib.fol.contains(f) { lib.fol.append(f) }
    }

    func count(in folder: String) -> Int { return lib.songs.filter { $0.f == folder }.count }

    // MARK: cambios

    func addFolder(_ name: String) {
        ensureFolder(name.uppercased())
        commit()
    }

    func renameFolder(_ old: String, to new: String) {
        let n = new.uppercased()
        guard !n.isEmpty, n != old else { return }
        for i in lib.songs.indices where lib.songs[i].f == old { lib.songs[i].f = n }
        if let i = lib.fol.firstIndex(of: old) {
            if lib.fol.contains(n) { lib.fol.remove(at: i) } else { lib.fol[i] = n }
        }
        commit()
    }

    func deleteFolder(_ f: String) {
        snapshot("antes de borrar la carpeta " + f)
        if count(in: f) > 0 {
            ensureFolder("GENERAL")
            for i in lib.songs.indices where lib.songs[i].f == f { lib.songs[i].f = "GENERAL" }
        }
        lib.fol.removeAll { $0 == f }
        commit()
    }

    func move(_ ids: [Int], to folder: String) {
        snapshot("antes de mover " + String(ids.count) + " canción(es)")
        ensureFolder(folder)
        for i in lib.songs.indices where ids.contains(lib.songs[i].id) { lib.songs[i].f = folder }
        commit()
    }

    func delete(_ ids: [Int]) {
        snapshot("antes de borrar " + String(ids.count) + " canción(es)")
        lib.songs.removeAll { ids.contains($0.id) }
        deletedSongs.append(contentsOf: ids)
        for i in lib.sets.indices { lib.sets[i].s.removeAll { ids.contains($0) } }
        commit()
    }

    @discardableResult
    func addDemo() -> Song {
        ensureFolder("EJEMPLO")
        var s = Song(id: newId(lib.songs.map { $0.id }), t: "CANCIÓN DE EJEMPLO", a: "LyricVox", f: "EJEMPLO")
        s.bpm = 96; s.k = "G"
        s.secs = [
            Section(n: "INTRO", l: [Line(x: "Aquí empieza la canción", ts: nil)]),
            Section(n: "VERSO", l: [Line(x: "Esta es una letra de ejemplo", ts: nil), Line(x: "Cada línea se ilumina al cantar", ts: nil)]),
            Section(n: "CORO", l: [Line(x: "Canta, canta con LyricVox", ts: nil), Line(x: "Tu letra siempre a tiempo", ts: nil)])
        ]
        lib.songs.append(s)
        commit()
        return s
    }

    // MARK: copias automáticas

    var snapshots: [Snap] { return snaps }

    func snapshot(_ why: String) {
        guard !lib.songs.isEmpty, let d = try? JSONEncoder().encode(lib) else { return }
        let name = "s" + String(Int(Date().timeIntervalSince1970 * 1000)) + ".json"
        try? d.write(to: snapDir.appendingPathComponent(name), options: .atomic)
        snaps.insert(Snap(t: Date().timeIntervalSince1970, why: why, n: lib.songs.count, file: name), at: 0)
        while snaps.count > 6 {
            let o = snaps.removeLast()
            try? fm.removeItem(at: snapDir.appendingPathComponent(o.file))
        }
        if let i = try? JSONEncoder().encode(snaps) { try? i.write(to: idxURL, options: .atomic) }
    }

    func restore(_ s: Snap) -> Bool {
        guard let d = try? Data(contentsOf: snapDir.appendingPathComponent(s.file)),
              let L = try? JSONDecoder().decode(Library.self, from: d) else { return false }
        snapshot("antes de restaurar")
        lib = L
        commit()
        return true
    }

    // MARK: intercambio

    func exportData() -> Data {
        let e = ExportFile(app: "lyricvox", v: 2, fol: lib.fol, sets: lib.sets, act: lib.act, set: [], songs: lib.songs)
        let enc = JSONEncoder()
        if #available(iOS 11.0, *) { enc.outputFormatting = [.sortedKeys] }
        return (try? enc.encode(e)) ?? Data()
    }

    /// Mezcla un archivo de LyricVox (formato nuevo o el anterior con «lib») sin duplicar canciones.
    func importData(_ data: Data) throws -> (nuevas: Int, completadas: Int, setlists: Int) {
        guard let obj = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else { throw ImportError.notLibrary }
        let src = (obj["lib"] as? [String: Any]) ?? obj
        guard src["songs"] != nil else { throw ImportError.notLibrary }
        let inc = try JSONDecoder().decode(Library.self, from: try JSONSerialization.data(withJSONObject: src, options: []))
        snapshot("antes de importar")
        var map = [Int: Int]()
        var nuevas = 0, comp = 0, sets = 0
        func key(_ s: Song) -> String { return s.t.folded + "|" + s.a.folded }
        for s in inc.songs {
            if let i = lib.songs.firstIndex(where: { key($0) == key(s) }) {
                map[s.id] = lib.songs[i].id
                var ch = false
                if lib.songs[i].bpm == 0 && s.bpm != 0 { lib.songs[i].bpm = s.bpm; ch = true }
                if lib.songs[i].secs.isEmpty && !s.secs.isEmpty { lib.songs[i].secs = s.secs; ch = true }
                if lib.songs[i].ch.isEmpty && !s.ch.isEmpty { lib.songs[i].ch = s.ch; ch = true }
                if lib.songs[i].dur == 0 && s.dur != 0 { lib.songs[i].dur = s.dur; ch = true }
                if lib.songs[i].nt.isEmpty && !s.nt.isEmpty { lib.songs[i].nt = s.nt; ch = true }
                if ch { comp += 1 }
            } else {
                var c = s
                let old = s.id
                c.id = newId(lib.songs.map { $0.id })
                if c.f.isEmpty { c.f = "GENERAL" }
                map[old] = c.id
                ensureFolder(c.f)
                lib.songs.append(c)
                nuevas += 1
            }
        }
        for f in inc.fol { ensureFolder(f) }
        for st in inc.sets where !lib.sets.contains(where: { $0.n == st.n }) {
            var n = st
            n.id = newId(lib.sets.map { $0.id })
            n.s = st.s.compactMap { map[$0] }
            lib.sets.append(n)
            sets += 1
        }
        commit()
        return (nuevas, comp, sets)
    }
}
