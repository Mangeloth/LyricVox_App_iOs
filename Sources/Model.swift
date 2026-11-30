import Foundation

// Formato compatible con las apps LyricVox actuales (mismos nombres de campo en el JSON de intercambio).

struct Line: Codable {
    var x: String
    var ts: Double?
}

struct Section: Codable {
    var n: String
    var l: [Line]
}

struct Chord: Codable {
    var t: Double
    var c: String
}

private extension KeyedDecodingContainer {
    func num(_ k: Key) -> Double? { return try? decodeIfPresent(Double.self, forKey: k) }
    func str(_ k: Key) -> String? { return try? decodeIfPresent(String.self, forKey: k) }
}

struct Song: Codable {
    var id: Int
    var t: String       // título
    var a: String       // artista
    var f: String       // carpeta
    var bpm: Int
    var k: String       // tono (C, C#, D…)
    var mn: Int         // 1 = menor
    var off: Double     // desfase en segundos
    var dur: Int        // duración en segundos
    var nt: String      // notas
    var secs: [Section]
    var ch: [Chord]

    init(id: Int, t: String, a: String = "", f: String = "GENERAL") {
        self.id = id; self.t = t; self.a = a; self.f = f
        bpm = 100; k = "C"; mn = 0; off = 0; dur = 0; nt = ""; secs = []; ch = []
    }

    enum CodingKeys: String, CodingKey { case id, t, a, f, bpm, k, mn, off, dur, nt, secs, ch }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = Int(c.num(.id) ?? 0)
        t = c.str(.t) ?? "SIN TÍTULO"
        a = c.str(.a) ?? ""
        f = c.str(.f) ?? "GENERAL"
        bpm = Int(c.num(.bpm) ?? 100)
        k = c.str(.k) ?? "C"
        mn = Int(c.num(.mn) ?? 0)
        off = c.num(.off) ?? 0
        dur = Int(c.num(.dur) ?? 0)
        nt = c.str(.nt) ?? ""
        secs = ((try? c.decodeIfPresent([Section].self, forKey: .secs)) ?? nil) ?? []
        ch = ((try? c.decodeIfPresent([Chord].self, forKey: .ch)) ?? nil) ?? []
    }

    var keyName: String { return k + (mn == 1 ? "m" : "") }
    var lineCount: Int { return secs.reduce(0) { $0 + $1.l.count } }
}

struct SetList: Codable {
    var id: Int
    var n: String
    var s: [Int]
    var a: String
    var vn: String
    var ci: String
    var dt: String
    var lk: Int

    init(id: Int, n: String) {
        self.id = id; self.n = n; s = []; a = ""; vn = ""; ci = ""; dt = ""; lk = 0
    }

    enum CodingKeys: String, CodingKey { case id, n, s, a, vn, ci, dt, lk }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = Int(c.num(.id) ?? 0)
        n = c.str(.n) ?? "SETLIST"
        s = (((try? c.decodeIfPresent([Double].self, forKey: .s)) ?? nil) ?? []).map { Int($0) }
        a = c.str(.a) ?? ""
        vn = c.str(.vn) ?? ""
        ci = c.str(.ci) ?? ""
        dt = c.str(.dt) ?? ""
        lk = Int(c.num(.lk) ?? 0)
    }
}

struct Library: Codable {
    var fol: [String]
    var sets: [SetList]
    var songs: [Song]
    var act: Int
    var cur: Int

    init() {
        fol = ["GENERAL"]; sets = []; songs = []; act = 0; cur = 0
    }

    enum CodingKeys: String, CodingKey { case fol, sets, songs, act, cur }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        fol = ((try? c.decodeIfPresent([String].self, forKey: .fol)) ?? nil) ?? []
        sets = ((try? c.decodeIfPresent([SetList].self, forKey: .sets)) ?? nil) ?? []
        songs = ((try? c.decodeIfPresent([Song].self, forKey: .songs)) ?? nil) ?? []
        act = Int(c.num(.act) ?? 0)
        cur = Int(c.num(.cur) ?? 0)
    }
}

/// Archivo de intercambio (lo que exportan LyricVox App y la Deck): carpetas, setlists y canciones al mismo nivel.
struct ExportFile: Codable {
    var app: String
    var v: Int
    var fol: [String]
    var sets: [SetList]
    var act: Int
    var set: [Int]
    var songs: [Song]
}

/// Texto editable de una letra: [SECCIÓN] y una línea por renglón (con [mm:ss.xx] si tiene tiempo).
func lyricsText(_ s: Song) -> String {
    func stamp(_ t: Double) -> String {
        let m = Int(t) / 60
        let x = t - Double(m * 60)
        return String(format: "[%02d:%05.2f] ", m, x)
    }
    return s.secs.map { sec -> String in
        let body = sec.l.map { (($0.ts != nil) ? stamp($0.ts!) : "") + $0.x }.joined(separator: "\n")
        return "[" + sec.n + "]\n" + body
    }.joined(separator: "\n\n")
}
