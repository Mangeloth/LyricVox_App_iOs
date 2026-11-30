import Foundation

extension Notification.Name {
    static let deckStatus = Notification.Name("lyricvox.deckStatus")
}

struct DeckState: Codable {
    var base: BaseSnap?
    var delSongs: [Int]
    var delSets: [Int]
    var rev: String
}

enum SyncOutcome {
    case ok(String)
    case review(MergeResult)
    case pin
    case offline(String)
}

/// Sincronización con la Deck (GET/PUT /api/lib con PIN y revisión). Funciona sin Deck: todo queda en el teléfono.
final class DeckSync {
    static let shared = DeckSync()

    private(set) var status = "Sin Deck configurada"
    private var state = DeckState(base: nil, delSongs: [], delSets: [], rev: "")
    private var applying = false
    private var syncing = false
    private var timer: Timer?
    var pending: MergeResult?

    private var stateURL: URL {
        let sup = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return sup.appendingPathComponent("deck-state.json")
    }

    private init() {
        if let d = try? Data(contentsOf: stateURL), let s = try? JSONDecoder().decode(DeckState.self, from: d) { state = s }
        Store.shared.deletedSongs = state.delSongs
        Store.shared.deletedSets = state.delSets
        NotificationCenter.default.addObserver(self, selector: #selector(changed), name: .storeChanged, object: nil)
        if configured { status = "Deck: " + Prefs.deckHost }
    }

    var configured: Bool { return !Prefs.deckHost.trimmingCharacters(in: .whitespaces).isEmpty }

    private func saveState() {
        state.delSongs = Store.shared.deletedSongs
        state.delSets = Store.shared.deletedSets
        if let d = try? JSONEncoder().encode(state) { try? d.write(to: stateURL, options: .atomic) }
    }

    @objc private func changed() {
        if applying { return }
        saveState()
        guard configured else { return }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { _ in
            self.run(nil) { out in
                switch out {
                case .ok(let m): self.setStatus(m)
                case .review(let r): self.pending = r; self.setStatus("Hay cambios por revisar con la Deck")
                case .pin: self.setStatus("La Deck pide el PIN")
                case .offline(let m): self.setStatus("Sin Deck · cambios guardados aquí (" + m + ")")
                }
            }
        }
    }

    func setStatus(_ s: String) {
        status = s
        NotificationCenter.default.post(name: .deckStatus, object: nil)
    }

    private func base() -> String {
        var h = Prefs.deckHost.trimmingCharacters(in: .whitespaces)
        if !h.lowercased().hasPrefix("http") { h = "http://" + h }
        while h.hasSuffix("/") { h.removeLast() }
        return h
    }

    private func request(_ method: String, _ path: String, rev: String? = nil, body: Data? = nil, done: @escaping ([String: Any]?, Int, String?) -> Void) {
        guard let u = URL(string: base() + path) else { done(nil, 0, "dirección inválida"); return }
        var r = URLRequest(url: u)
        r.httpMethod = method
        r.timeoutInterval = 12
        r.setValue(Prefs.deckPin, forHTTPHeaderField: "x-pin")
        r.setValue(Prefs.gsb, forHTTPHeaderField: "x-gsb")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let v = rev { r.setValue(v, forHTTPHeaderField: "x-rev") }
        r.httpBody = body
        URLSession.shared.dataTask(with: r) { data, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = data.flatMap { try? JSONSerialization.jsonObject(with: $0, options: []) } as? [String: Any]
            DispatchQueue.main.async { done(obj, code, err == nil ? nil : "sin conexión") }
        }.resume()
    }

    private func library(from obj: [String: Any]) -> Library? {
        var o = obj
        o.removeValue(forKey: "rev")
        guard let d = try? JSONSerialization.data(withJSONObject: o, options: []) else { return nil }
        return try? JSONDecoder().decode(Library.self, from: d)
    }

    private func payload(_ L: Library) -> Data? {
        guard let d = try? JSONEncoder().encode(L), var o = (try? JSONSerialization.jsonObject(with: d, options: [])) as? [String: Any] else { return nil }
        o["v"] = 1
        o["set"] = (L.sets.first { $0.id == L.act } ?? L.sets.first)?.s ?? []
        return try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])
    }

    private func apply(_ L: Library, rev: String) {
        applying = true
        Store.shared.lib = L
        Store.shared.deletedSongs = []
        Store.shared.deletedSets = []
        state.base = Merge.snapshot(L)
        state.rev = rev
        Store.shared.commit()
        applying = false
        saveState()
    }

    /// Sincroniza. `choices` = decisiones del repaso (nil la primera vez).
    func run(_ choices: [String: String]?, tries: Int = 0, done: @escaping (SyncOutcome) -> Void) {
        guard configured else { done(.offline("sin dirección de la Deck")); return }
        if syncing && tries == 0 { return }
        syncing = true
        let finish: (SyncOutcome) -> Void = { o in self.syncing = false; done(o) }
        request("GET", "/api/lib") { obj, code, err in
            if code == 401 { finish(.pin); return }
            guard err == nil, let obj = obj, code == 200, let R = self.library(from: obj) else { finish(.offline(err ?? "respuesta inesperada")); return }
            let rev = String(describing: obj["rev"] ?? "")
            let store = Store.shared
            if self.state.base == nil && store.lib.songs.isEmpty {
                self.apply(R, rev: rev)
                finish(.ok("Conectado · " + String(R.songs.count) + " letras"))
                return
            }
            let res = Merge.merge(store.lib, R, self.state.base, delSongs: store.deletedSongs, delSets: store.deletedSets, choices: choices ?? [:])
            if res.needs && choices == nil { finish(.review(res)); return }
            let outData = self.payload(res.lib)
            let curData = self.payload(R)
            if outData == curData {
                self.apply(res.lib, rev: rev)
                finish(.ok("Sincronizado con la Deck · " + String(res.lib.songs.count) + " letras"))
                return
            }
            self.request("PUT", "/api/lib", rev: rev, body: outData) { o2, c2, e2 in
                if c2 == 409 && tries < 3 { self.run(choices, tries: tries + 1, done: done); return }
                if c2 == 401 { finish(.pin); return }
                if e2 != nil || c2 >= 400 || (o2?["error"] != nil) { finish(.offline(e2 ?? ((o2?["error"] as? String) ?? "error " + String(c2)))); return }
                self.request("GET", "/api/lib") { o3, _, _ in
                    if let o3 = o3, let N = self.library(from: o3) {
                        self.apply(N, rev: String(describing: o3["rev"] ?? rev))
                        finish(.ok("Sincronizado con la Deck · " + (res.toDeck > 0 ? String(res.toDeck) + " enviada(s) · " : "") + (res.toLocal > 0 ? String(res.toLocal) + " recibida(s) · " : "") + String(N.songs.count) + " letras"))
                    } else {
                        self.apply(res.lib, rev: rev)
                        finish(.ok("Sincronizado con la Deck"))
                    }
                }
            }
        }
    }
}
