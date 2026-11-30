import Foundation

struct LrcResult {
    var t: String
    var a: String
    var al: String
    var dur: Double
    var plain: String
    var sync: String
}

struct MetaResult {
    var source: String
    var title: String
    var artist: String
    var bpm: Int
    var k: String?
    var mn: Int
    var extra: String
}

/// Consultas en línea: LRCLIB (letras), Deezer y GetSongBPM (BPM y tono).
enum Online {
    private static func enc(_ s: String) -> String {
        var ok = CharacterSet.alphanumerics
        ok.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: ok) ?? s
    }

    static func get(_ url: String, headers: [String: String] = [:], done: @escaping (Any?, Int, String?) -> Void) {
        guard let u = URL(string: url) else { done(nil, 0, "dirección inválida"); return }
        var r = URLRequest(url: u)
        r.timeoutInterval = 15
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        URLSession.shared.dataTask(with: r) { data, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            var obj: Any? = nil
            if let d = data { obj = try? JSONSerialization.jsonObject(with: d, options: []) }
            DispatchQueue.main.async { done(obj, code, err == nil ? (code >= 400 ? "error " + String(code) : nil) : "sin conexión") }
        }.resume()
    }

    // MARK: LRCLIB

    static func lrclib(title: String, artist: String, done: @escaping ([LrcResult], String?) -> Void) {
        let u = "https://lrclib.net/api/search?track_name=" + enc(title) + "&artist_name=" + enc(artist)
        get(u) { obj, _, err in
            if let e = err { done([], e); return }
            let arr = (obj as? [[String: Any]]) ?? []
            done(arr.prefix(12).map {
                LrcResult(t: ($0["trackName"] as? String) ?? "", a: ($0["artistName"] as? String) ?? "", al: ($0["albumName"] as? String) ?? "",
                          dur: ($0["duration"] as? Double) ?? 0, plain: ($0["plainLyrics"] as? String) ?? "", sync: ($0["syncedLyrics"] as? String) ?? "")
            }, nil)
        }
    }

    // MARK: BPM y tono

    static func meta(title: String, artist: String, done: @escaping ([MetaResult], [String]) -> Void) {
        var out = [MetaResult]()
        var notes = [String]()
        let group = DispatchGroup()

        group.enter()
        let q1 = "https://api.deezer.com/search?limit=5&q=" + enc("artist:\"" + artist + "\" track:\"" + title + "\"")
        get(q1) { obj, _, err in
            func finish(_ d: [String: Any]?) {
                guard let d = d, let id = d["id"] else { group.leave(); return }
                get("https://api.deezer.com/track/" + String(describing: id)) { o2, _, e2 in
                    if let tr = o2 as? [String: Any], e2 == nil {
                        let bpm = Int(((tr["bpm"] as? Double) ?? 0).rounded())
                        out.append(MetaResult(source: "Deezer", title: (tr["title"] as? String) ?? (d["title"] as? String) ?? "",
                                              artist: ((tr["artist"] as? [String: Any])?["name"] as? String) ?? "", bpm: bpm, k: nil, mn: 0, extra: ""))
                    } else if let e = e2 { notes.append("Deezer: " + e) }
                    group.leave()
                }
            }
            if let e = err { notes.append("Deezer: " + e); group.leave(); return }
            let first = ((obj as? [String: Any])?["data"] as? [[String: Any]])?.first
            if first != nil { finish(first); return }
            get("https://api.deezer.com/search?limit=5&q=" + enc(artist + " " + title)) { o3, _, _ in
                finish(((o3 as? [String: Any])?["data"] as? [[String: Any]])?.first)
            }
        }

        let key = Prefs.gsb
        if !key.isEmpty {
            group.enter()
            let H = ["X-API-KEY": key]
            let B = "https://api.getsongbpm.com"
            get(B + "/search/?type=both&limit=5&lookup=" + enc("song:" + title + " artist:" + artist), headers: H) { obj, code, err in
                if code == 401 || code == 403 { notes.append("GetSongBPM: clave inválida o sin permiso"); group.leave(); return }
                if let e = err { notes.append("GetSongBPM: " + e); group.leave(); return }
                let l = ((obj as? [String: Any])?["search"] as? [[String: Any]]) ?? []
                guard !l.isEmpty else { group.leave(); return }
                let a = artist.lowercased()
                let pk = l.first { x in
                    let n = (((x["artist"] as? [String: Any])?["name"] as? String) ?? "").lowercased()
                    return !a.isEmpty && (n.contains(a) || a.contains(n))
                } ?? l[0]
                let id = String(describing: pk["id"] ?? pk["song_id"] ?? "")
                get(B + "/song/?id=" + enc(id), headers: H) { o2, _, e2 in
                    if let e = e2 { notes.append("GetSongBPM: " + e); group.leave(); return }
                    let so = ((o2 as? [String: Any])?["song"] as? [String: Any]) ?? pk
                    let tempo = Double(String(describing: so["tempo"] ?? "0")) ?? 0
                    let keyOf = (so["key_of"] as? String) ?? ""
                    let pk2 = parseKey(keyOf)
                    var extra = [String]()
                    if !keyOf.isEmpty { extra.append("tono " + keyOf) }
                    if let c = so["camelot"] as? String, !c.isEmpty { extra.append("camelot " + c) }
                    if let ts = so["time_sig"] as? String, !ts.isEmpty { extra.append(ts) }
                    out.append(MetaResult(source: "GetSongBPM", title: (so["title"] as? String) ?? (so["song_title"] as? String) ?? "",
                                          artist: ((so["artist"] as? [String: Any])?["name"] as? String) ?? "",
                                          bpm: Int(tempo.rounded()), k: pk2?.k, mn: pk2?.mn ?? 0, extra: extra.joined(separator: " · ")))
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) { done(out, notes) }
    }
}
