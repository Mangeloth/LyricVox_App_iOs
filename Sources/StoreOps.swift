import Foundation

extension Store {
    func index(of id: Int) -> Int? { return lib.songs.firstIndex { $0.id == id } }

    @discardableResult
    func newSong(folder: String?, title: String = "NUEVA CANCIÓN") -> Song {
        let f = (folder == nil || folder!.isEmpty) ? "GENERAL" : folder!
        ensureFolder(f)
        let s = Song(id: newId(lib.songs.map { $0.id }), t: title, a: "", f: f)
        lib.songs.append(s)
        lib.cur = s.id
        commit()
        return s
    }

    func update(_ s: Song) {
        guard let i = index(of: s.id) else { return }
        ensureFolder(s.f)
        lib.songs[i] = s
        commit()
    }

    /// Copia la canción en otro tono, transponiendo sus acordes.
    @discardableResult
    func duplicate(_ id: Int, key: String, minor: Int) -> Song? {
        guard let o = song(id) else { return nil }
        func n(_ k: String) -> Int { return KEYS.firstIndex(of: k) ?? 0 }
        let d = ((n(key) - n(o.k)) % 12 + 12) % 12
        var c = o
        c.id = newId(lib.songs.map { $0.id })
        c.k = key
        c.mn = minor
        c.t = o.t + " (" + key + (minor == 1 ? "m" : "") + ")"
        c.ch = o.ch.map { Chord(t: $0.t, c: transposeChord($0.c, d)) }
        lib.songs.append(c)
        commit()
        return c
    }

    func setCurrent(_ id: Int) {
        lib.cur = id
        commit()
    }

    // MARK: setlists

    func setlist(_ id: Int) -> SetList? { return lib.sets.first { $0.id == id } }
    var activeSet: SetList? { return setlist(lib.act) ?? lib.sets.first }

    @discardableResult
    func addSet(_ name: String) -> SetList {
        let s = SetList(id: newId(lib.sets.map { $0.id }), n: name.uppercased())
        lib.sets.append(s)
        if lib.sets.count == 1 { lib.act = s.id }
        commit()
        return s
    }

    func mutateSet(_ id: Int, _ f: (inout SetList) -> Void) {
        guard let i = lib.sets.firstIndex(where: { $0.id == id }) else { return }
        f(&lib.sets[i])
        commit()
    }

    func deleteSet(_ id: Int) {
        snapshot("antes de borrar un setlist")
        lib.sets.removeAll { $0.id == id }
        deletedSets.append(id)
        if lib.sets.isEmpty { _ = addSet("SETLIST 1") }
        if lib.act == id { lib.act = lib.sets[0].id }
        commit()
    }

    func copySet(_ id: Int) {
        guard var s = setlist(id) else { return }
        s.id = newId(lib.sets.map { $0.id })
        s.n += " (COPIA)"
        s.lk = 0
        lib.sets.append(s)
        commit()
    }

    func activate(_ id: Int) {
        lib.act = id
        commit()
    }

    /// Canciones de un setlist en su orden (omite las que ya no existen).
    func songs(of set: SetList) -> [Song] { return set.s.compactMap { song($0) } }

    /// Canciones que usa el escenario: las del setlist activo; si está vacío, toda la biblioteca.
    var stageSongs: [Song] {
        if let s = activeSet, !s.s.isEmpty { return songs(of: s) }
        return lib.songs
    }

    // MARK: orden manual

    func orderKey(_ folder: String?) -> String { return folder ?? "*" }

    /// Aplica el orden manual guardado; las canciones sin lugar van al final.
    func ordered(_ list: [Song], folder: String?) -> [Song] {
        let ord = Prefs.manualOrder[orderKey(folder)] ?? []
        var pos = [Int: Int]()
        for (i, id) in ord.enumerated() { pos[id] = i }
        return list.enumerated().sorted { a, b in
            let pa = pos[a.element.id] ?? (1_000_000 + a.offset)
            let pb = pos[b.element.id] ?? (1_000_000 + b.offset)
            return pa < pb
        }.map { $0.element }
    }

    func saveOrder(_ ids: [Int], folder: String?) {
        var m = Prefs.manualOrder
        m[orderKey(folder)] = ids
        Prefs.manualOrder = m
    }
}

// MARK: respaldo completo

extension Store {
    /// Biblioteca + ajustes (letra, apariencia, rendimiento, orden manual).
    func exportFull() -> Data {
        guard var o = (try? JSONSerialization.jsonObject(with: exportData(), options: [])) as? [String: Any] else { return exportData() }
        var st = [String: Any]()
        let enc = JSONEncoder()
        if let d = try? enc.encode(Prefs.vw), let j = try? JSONSerialization.jsonObject(with: d, options: []) { st["vw"] = j }
        if let d = try? enc.encode(Prefs.look), let j = try? JSONSerialization.jsonObject(with: d, options: []) { st["look"] = j }
        st["perf"] = Prefs.perf
        st["intro"] = Prefs.intro
        st["fps"] = Prefs.showFPS
        st["hc"] = Prefs.highContrast
        var ord = [String: Any]()
        for (k, v) in Prefs.manualOrder { ord[k] = v }
        st["ord"] = ord
        o["settings"] = st
        o["full"] = true
        return (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])) ?? exportData()
    }

    /// Aplica los ajustes de un respaldo completo, si el archivo los trae.
    func applySettings(from data: Data) -> Bool {
        guard let o = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any],
              let st = o["settings"] as? [String: Any] else { return false }
        let dec = JSONDecoder()
        if let j = st["vw"], let d = try? JSONSerialization.data(withJSONObject: j, options: []), let v = try? dec.decode(ViewSettings.self, from: d) { Prefs.vw = v }
        if let j = st["look"], let d = try? JSONSerialization.data(withJSONObject: j, options: []), let v = try? dec.decode(Look.self, from: d) { Prefs.look = v }
        if let p = st["perf"] as? String { Prefs.perf = p }
        if let p = st["intro"] as? String { Prefs.intro = p }
        if let p = st["fps"] as? Bool { Prefs.showFPS = p }
        if let ord = st["ord"] as? [String: [Int]] {
            var m = Prefs.manualOrder
            for (k, v) in ord { m[k] = v }
            Prefs.manualOrder = m
        }
        return true
    }
}
