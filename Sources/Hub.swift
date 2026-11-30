import Foundation
import Network

extension Notification.Name {
    static let hubStatus = Notification.Name("lyricvox.hubStatus")
    static let hubLinked = Notification.Name("lyricvox.hubLinked")
}

/// Lo que el escenario ofrece al enlace Wi-Fi (se registra mientras está abierto).
protocol HubTarget: AnyObject {
    /// Orden de WearVox: next, prev, play, sec(i), sn, sp.
    func hubCommand(_ k: String, _ i: Int)
    /// Latido: play, line (dentro de la sección), secs (etiquetas), song, lines.
    func hubBeat() -> [String: Any]
}

/// Enlace Wi-Fi con la central (WearVox Hardware o Deck) por STG-NET: WebSocket ws://host/ws?role=lv,
/// sobres {k:'m',f,m}, ping/pong, reconexión sola. Todo corre en el hilo principal (la red es asíncrona).
/// Usa NWConnection (iOS 12) y arma a mano el protocolo WebSocket.
final class Hub {
    static let shared = Hub()
    weak var target: HubTarget?
    private(set) var status = "Enlace apagado"
    private(set) var peers: [String] = []

    private var conn: NWConnection?
    private var gen = 0
    private var up = false
    private var shook = false
    private var buf = [UInt8]()
    private var msg = [UInt8]()
    private var tries = 0
    private var lastHb = 0.0
    private var lastSig = ""
    private var justLinked = false
    private var timer: Timer?

    var enabled: Bool { return Prefs.hubOn }
    var linked: Bool { return Prefs.hubOn && (!Prefs.hubTok.isEmpty || !Prefs.hubQt.isEmpty) }

    private func setStatus(_ s: String) {
        status = s
        NotificationCenter.default.post(name: .hubStatus, object: nil)
    }

    // MARK: arranque y enlace

    func start() {
        stop(report: false)
        guard Prefs.hubOn else { return }
        let hp = hostPort()
        if hp.0.isEmpty { setStatus("Sin enlace · escanea el QR de WearVox"); return }
        gen += 1
        let g = gen
        setStatus("Conectando…")
        guard let port = NWEndpoint.Port(rawValue: UInt16(clamping: hp.1)) else { return }
        let c = NWConnection(host: NWEndpoint.Host(hp.0), port: port, using: .tcp)
        conn = c
        c.stateUpdateHandler = { [weak self] st in
            guard let self = self, g == self.gen else { return }
            switch st {
            case .ready:
                self.sendHandshake(c)
                self.receive(c, g)
            case .failed(let e):
                self.lost(g, e.localizedDescription)
            case .waiting:
                self.setStatus("Sin conexión · reintentando")
            default: break
            }
        }
        c.start(queue: .main)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self, self.up else { return }
            self.beat(force: false)
            self.sendJSON(["k": "ping", "t": Int(Date().timeIntervalSince1970 * 1000)])
        }
    }

    func stop(report: Bool = true) {
        gen += 1
        timer?.invalidate(); timer = nil
        conn?.cancel(); conn = nil
        up = false; shook = false; buf = []; msg = []; peers = []
        if report { setStatus("Enlace apagado") }
    }

    func reconnect() { if Prefs.hubOn { start() } }

    /// Lee el texto del QR de WearVox (STG1;H:host;T:token;S:red;P:clave;). Devuelve (red, clave) o nil si no es de WearVox.
    func link(_ text: String) -> (String, String)? {
        guard let re = try? NSRegularExpression(pattern: "^\\s*STG1;H:([^;]+);T:([0-9a-f]{8,64});", options: []) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        Prefs.hubHost = ns.substring(with: m.range(at: 1))
        Prefs.hubQt = ns.substring(with: m.range(at: 2))
        Prefs.hubTok = ""
        Prefs.hubOn = true
        justLinked = true
        var ssid = "", pass = ""
        if let re2 = try? NSRegularExpression(pattern: ";S:([^;]*);P:([^;]*);", options: []),
           let m2 = re2.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) {
            ssid = ns.substring(with: m2.range(at: 1)); pass = ns.substring(with: m2.range(at: 2))
        }
        start()
        return (ssid, pass)
    }

    func unlink() {
        Prefs.hubHost = ""; Prefs.hubTok = ""; Prefs.hubQt = ""; Prefs.hubOn = false
        stop()
    }

    private func hostPort() -> (String, Int) {
        var h = (Prefs.hubHost.isEmpty ? Prefs.deckHost : Prefs.hubHost).trimmingCharacters(in: .whitespaces)
        if let r = h.range(of: "://") { h = String(h[r.upperBound...]) }
        if let s = h.firstIndex(of: "/") { h = String(h[..<s]) }
        let parts = h.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let host = parts.first.map(String.init) ?? ""
        let port = parts.count > 1 ? (Int(parts[1]) ?? 80) : 80
        return (host, port)
    }

    private func enc(_ s: String) -> String { return s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s }

    private func lost(_ g: Int, _ why: String) {
        guard g == gen else { return }
        conn?.cancel(); conn = nil
        up = false; shook = false; buf = []; msg = []; peers = []
        if !status.hasPrefix("La central") && !status.hasPrefix("Otro") { setStatus("Sin conexión · reintentando (" + why + ")") }
        guard Prefs.hubOn else { return }
        tries += 1
        let wait = min(5.0, 0.4 * Double(tries))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
            guard let self = self, g == self.gen, Prefs.hubOn else { return }
            self.start()
        }
    }

    // MARK: protocolo

    private func sendHandshake(_ c: NWConnection) {
        var key = [UInt8](repeating: 0, count: 16)
        for i in 0..<16 { key[i] = UInt8.random(in: 0...255) }
        let k64 = Data(key).base64EncodedString()
        let hp = hostPort()
        var path = "/ws?role=lv"
        if !Prefs.hubTok.isEmpty { path += "&tok=" + enc(Prefs.hubTok) }
        else if !Prefs.hubQt.isEmpty { path += "&qt=" + enc(Prefs.hubQt) + "&name=" + enc("LyricVox App") }
        else { path += "&pin=" + enc(Prefs.deckPin) }
        let req = "GET \(path) HTTP/1.1\r\nHost: \(hp.0):\(hp.1)\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: \(k64)\r\nSec-WebSocket-Version: 13\r\n\r\n"
        c.send(content: req.data(using: .utf8), completion: .contentProcessed({ _ in }))
    }

    private func receive(_ c: NWConnection, _ g: Int) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, err in
            guard let self = self, g == self.gen else { return }
            if let d = data, !d.isEmpty {
                self.buf.append(contentsOf: [UInt8](d))
                self.parse(c, g)
            }
            if g != self.gen { return }
            if err != nil || done { self.lost(g, err?.localizedDescription ?? "cerrada"); return }
            self.receive(c, g)
        }
    }

    private func parse(_ c: NWConnection, _ g: Int) {
        if !shook {
            let sep: [UInt8] = [13, 10, 13, 10]
            var at = -1
            if buf.count >= 4 { for i in 0...(buf.count - 4) where Array(buf[i..<(i + 4)]) == sep { at = i; break } }
            if at < 0 { if buf.count > 8192 { lost(g, "respuesta rara") }; return }
            let head = String(decoding: buf[0..<at], as: UTF8.self)
            buf.removeFirst(at + 4)
            if !head.hasPrefix("HTTP/1.1 101") { lost(g, "la central no aceptó el enlace"); return }
            shook = true; up = true; tries = 0; lastSig = ""
            setStatus("Conectado a la central")
            sendJSON(["k": "hello", "role": "lv"])
            beat(force: true)
            if justLinked { justLinked = false; NotificationCenter.default.post(name: .hubLinked, object: nil) }
        }
        while shook {
            if buf.count < 2 { return }
            let fin = (buf[0] & 0x80) != 0
            let op = Int(buf[0] & 0x0F)
            let masked = (buf[1] & 0x80) != 0
            var len = Int(buf[1] & 0x7F)
            var idx = 2
            if len == 126 {
                if buf.count < 4 { return }
                len = (Int(buf[2]) << 8) | Int(buf[3]); idx = 4
            } else if len == 127 {
                if buf.count < 10 { return }
                len = 0
                for i in 2..<10 { len = (len << 8) | Int(buf[i]) }
                idx = 10
            }
            if len > 8_000_000 { lost(g, "mensaje enorme"); return }
            var mask = [UInt8]()
            if masked { if buf.count < idx + 4 { return }; mask = Array(buf[idx..<(idx + 4)]); idx += 4 }
            if buf.count < idx + len { return }
            var payload = Array(buf[idx..<(idx + len)])
            buf.removeFirst(idx + len)
            if masked { for i in 0..<payload.count { payload[i] ^= mask[i % 4] } }
            switch op {
            case 0x8:
                let code = payload.count >= 2 ? (Int(payload[0]) << 8) | Int(payload[1]) : 0
                if code == 4001 { Prefs.hubTok = ""; setStatus("La central no reconoce este enlace · escanea el QR otra vez") }
                else if code == 4000 { setStatus("Otro LyricVox ya está conectado a la central") }
                lost(g, code == 4001 ? "enlace no reconocido" : "cerrada")
                return
            case 0x9: sendFrame(0xA, payload)
            case 0x1, 0x0:
                msg.append(contentsOf: payload)
                if fin {
                    let t = String(decoding: msg, as: UTF8.self)
                    msg = []
                    handleText(t)
                }
            default: break
            }
        }
    }

    // MARK: envío

    private func sendFrame(_ op: UInt8, _ data: [UInt8]) {
        guard let c = conn else { return }
        var f = [UInt8]()
        f.append(0x80 | op)
        let n = data.count
        if n < 126 { f.append(0x80 | UInt8(n)) }
        else if n < 65536 { f.append(0x80 | 126); f.append(UInt8(n >> 8)); f.append(UInt8(n & 255)) }
        else { f.append(0x80 | 127); for i in (0..<8).reversed() { f.append(UInt8((n >> (8 * i)) & 255)) } }
        var mk = [UInt8](repeating: 0, count: 4)
        for i in 0..<4 { mk[i] = UInt8.random(in: 0...255) }
        f.append(contentsOf: mk)
        for i in 0..<n { f.append(data[i] ^ mk[i % 4]) }
        c.send(content: Data(f), completion: .contentProcessed({ _ in }))
    }

    private func sendJSON(_ o: [String: Any]) {
        guard up, let d = try? JSONSerialization.data(withJSONObject: o, options: []) else { return }
        sendFrame(0x1, [UInt8](d))
    }

    private func sendMsg(_ m: [String: Any]) { sendJSON(["k": "m", "f": "lv", "m": m]) }

    // MARK: recepción

    private func handleText(_ t: String) {
        guard let d = t.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: d, options: [])) as? [String: Any] else { return }
        switch o["k"] as? String ?? "" {
        case "pair":
            if (o["st"] as? String) == "ok", let tok = o["token"] as? String, !tok.isEmpty { Prefs.hubTok = tok; Prefs.hubQt = "" }
        case "peers":
            let a = o["list"] as? [[String: Any]] ?? []
            peers = a.compactMap { $0["role"] as? String }
            NotificationCenter.default.post(name: .hubStatus, object: nil)
        case "m":
            if let m = o["m"] as? [String: Any] { dispatch(m) }
        default: break
        }
    }

    private func dispatch(_ m: [String: Any]) {
        switch m["t"] as? String ?? "" {
        case "cmd":
            if let k = m["lv"] as? String { command(k, (m["i"] as? Int) ?? -1) }
        case "gq": answerGq(m)
        case "lib":
            if DeckSync.shared.configured { DeckSync.shared.run(nil) { _ in } }
        default: break
        }
    }

    private func command(_ k: String, _ i: Int) {
        if let t = target { t.hubCommand(k, i); return }
        let st = Store.shared
        let list = st.stageSongs
        guard let idx = list.firstIndex(where: { $0.id == st.lib.cur }) else { return }
        var step = 0
        if k == "sn" || (k == "sec" && i == 3) { step = 1 } else if k == "sp" || (k == "sec" && i == 0) { step = -1 }
        if step != 0 && idx + step >= 0 && idx + step < list.count { st.setCurrent(list[idx + step].id) }
    }

    private func ver() -> Int {
        let st = Store.shared
        return (st.lib.songs.count * 31 + (st.activeSet?.s.count ?? 0)) & 0xFFFF
    }

    /// Preguntas del gestor: índice, páginas de canciones, agregar/quitar del setlist y canción actual.
    private func answerGq(_ m: [String: Any]) {
        let st = Store.shared
        let L = st.lib
        let act = st.activeSet
        var r: [String: Any] = ["t": "gr"]
        if let q = m["q"] { r["q"] = q }
        let op = m["op"] as? String ?? ""
        r["op"] = op
        switch op {
        case "ix":
            r["v"] = ver(); r["n"] = L.songs.count; r["cur"] = L.cur; r["ns"] = act?.s.count ?? 0
        case "pg":
            let o = max(0, (m["o"] as? Int) ?? 0)
            let n = min(12, max(1, (m["n"] as? Int) ?? 6))
            r["o"] = o; r["v"] = ver(); r["n"] = L.songs.count; r["ns"] = act?.s.count ?? 0
            var rows = [[Any]]()
            for x in L.songs.dropFirst(o).prefix(n) {
                rows.append([x.id, String(x.t.prefix(28)), String(x.a.prefix(18)), x.bpm, String(x.k.prefix(4)), (act?.s.contains(x.id) ?? false) ? 1 : 0, x.id == L.cur ? 1 : 0])
            }
            r["rows"] = rows
        case "st":
            let id = (m["id"] as? Int) ?? 0
            let onV = m["on"]
            let on = (onV as? Bool) ?? (((onV as? Int) ?? 0) != 0)
            if let a = act, L.songs.contains(where: { $0.id == id }) {
                st.mutateSet(a.id) { s in
                    if on && !s.s.contains(id) { s.s.append(id) } else if !on { s.s.removeAll { $0 == id } }
                }
                r["ok"] = 1
            }
            r["v"] = ver(); r["ns"] = st.activeSet?.s.count ?? 0
        case "cur":
            let id = (m["id"] as? Int) ?? 0
            if L.songs.contains(where: { $0.id == id }) { st.setCurrent(id); r["ok"] = 1 }
        default: break
        }
        sendMsg(r)
    }

    // MARK: latido

    /// Cada segundo o cuando cambia algo.
    func beat(force: Bool) {
        guard up else { return }
        var b: [String: Any]
        if let t = target { b = t.hubBeat() }
        else { b = ["play": false, "line": 0, "secs": [String](), "song": Store.shared.song(Store.shared.lib.cur)?.t ?? "", "lines": [[String: Any]]()] }
        b["t"] = "hb"; b["id"] = "lv"; b["follow"] = false; b["sec"] = -1
        guard let d = try? JSONSerialization.data(withJSONObject: b, options: [.sortedKeys]) else { return }
        let sig = String(decoding: d, as: UTF8.self)
        let n = Date().timeIntervalSince1970 * 1000
        if !force && sig == lastSig && n - lastHb < 1000 { return }
        lastSig = sig; lastHb = n
        sendMsg(b)
    }
}
