import Foundation

let KEYS = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

private var rxCache = [String: NSRegularExpression]()

/// Primer resultado de una expresión regular: [texto completo, grupo 1, grupo 2…] o nil.
func rxMatch(_ pattern: String, _ s: String, ci: Bool = false) -> [String]? {
    let key = (ci ? "i:" : "s:") + pattern
    var re = rxCache[key]
    if re == nil {
        re = try? NSRegularExpression(pattern: pattern, options: ci ? [.caseInsensitive] : [])
        if let r = re { rxCache[key] = r }
    }
    guard let rx = re else { return nil }
    let ns = s as NSString
    guard let m = rx.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
    var out = [String]()
    for i in 0..<m.numberOfRanges {
        let r = m.range(at: i)
        out.append(r.location == NSNotFound ? "" : ns.substring(with: r))
    }
    return out
}

struct ParsedLyrics {
    var secs: [Section]
    var title: String?
    var artist: String?
}

/// Texto → secciones. Entiende [SECCIÓN], líneas con tiempo [mm:ss.xx] (LRC) y etiquetas [ti:] [ar:].
func parseLyrics(_ text: String) -> ParsedLyrics {
    let lines = text.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
    let metaPrefix = "^\\s*\\[(ti|ar|al|by|offset|length|re|ve|au):"
    var hasHdr = false
    for l in lines {
        if rxMatch("^\\s*\\[[^\\]\\d][^\\]]*\\]\\s*$", l) != nil && rxMatch(metaPrefix, l, ci: true) == nil { hasHdr = true; break }
    }
    var secs = [Section]()
    var cur = -1
    var block = 0
    var title: String? = nil
    var artist: String? = nil
    func openSec(_ n: String) { secs.append(Section(n: n, l: [])); cur = secs.count - 1 }
    for raw in lines {
        var ln = raw
        while let last = ln.last, last == " " || last == "\t" { ln.removeLast() }
        if ln.trimmingCharacters(in: .whitespaces).isEmpty { if !hasHdr { cur = -1 }; continue }
        if let m = rxMatch("^\\s*\\[(ti|ar|al|by|offset|length|re|ve|au):(.*)\\]\\s*$", ln, ci: true) {
            let k = m[1].lowercased()
            if k == "ti" { title = m[2].trimmingCharacters(in: .whitespaces) }
            if k == "ar" { artist = m[2].trimmingCharacters(in: .whitespaces) }
            continue
        }
        if let m = rxMatch("^\\s*\\[([^\\]\\d][^\\]]*)\\]\\s*$", ln) {
            openSec(String(m[1].trimmingCharacters(in: .whitespaces).uppercased().prefix(14)))
            continue
        }
        if cur < 0 {
            if hasHdr { openSec("LETRA") } else { block += 1; openSec("PARTE " + String(block)) }
        }
        var ts: Double? = nil
        if let tm = rxMatch("^\\s*\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]\\s*", ln) {
            ts = (Double(tm[1]) ?? 0) * 60 + (Double(tm[2]) ?? 0)
            ln = String(ln.dropFirst(tm[0].count))
        }
        let x = ln.trimmingCharacters(in: .whitespaces)
        if !x.isEmpty || ts != nil {
            secs[cur].l.append(Line(x: x, ts: ts == nil ? nil : (ts! * 100).rounded() / 100))
        }
    }
    // Una sección repetida se escribe solo como [CORO]: copia el texto de la primera con ese nombre.
    var seen = [String: [Line]]()
    for i in secs.indices {
        if !secs[i].l.isEmpty {
            if seen[secs[i].n] == nil { seen[secs[i].n] = secs[i].l }
        } else if let s = seen[secs[i].n] {
            secs[i].l = s.map { Line(x: $0.x, ts: nil) }
        }
    }
    return ParsedLyrics(secs: secs.filter { !$0.l.isEmpty }, title: title, artist: artist)
}

func tsFmt(_ s: Double) -> String {
    let m = Int(s / 60)
    let x = s - Double(m * 60)
    return String(format: "[%02d:%05.2f]", m, x)
}

/// Secciones → texto editable (una sección repetida sin tiempos se escribe solo con su nombre).
func lyricsToText(_ s: Song) -> String {
    var seen = [String: String]()
    return s.secs.map { c -> String in
        let key = c.l.map { $0.x }.joined(separator: "\n")
        let hasTs = c.l.contains { $0.ts != nil }
        if !hasTs && !key.isEmpty && seen[c.n] == key { return "[" + c.n + "]" }
        if !hasTs && seen[c.n] == nil { seen[c.n] = key }
        let body = c.l.map { ($0.ts != nil ? tsFmt($0.ts!) + " " : "") + $0.x }.joined(separator: "\n")
        return "[" + c.n + "]\n" + body
    }.joined(separator: "\n\n")
}

// MARK: tiempos y acordes

func mmss(_ s: Int) -> String { return s > 0 ? String(s / 60) + ":" + String(format: "%02d", s % 60) : "" }

func pmmss(_ t: String) -> Int {
    let s = t.trimmingCharacters(in: .whitespaces)
    if s.isEmpty { return 0 }
    if let m = rxMatch("^(\\d+):(\\d{1,2})$", s) { return min(7200, (Int(m[1]) ?? 0) * 60 + min(59, Int(m[2]) ?? 0)) }
    return min(7200, max(0, Int((Double(s) ?? 0).rounded())))
}

func tFmt(_ t: Double) -> String {
    let v = max(0, t)
    let m = Int(v / 60)
    let s = v - Double(m * 60)
    var x = String(format: "%.1f", s)
    if x.hasSuffix(".0") { x = String(x.dropLast(2)) }
    return String(m) + ":" + (s < 10 ? "0" : "") + x
}

func tParse(_ v: String) -> Double? {
    if let m = rxMatch("^\\s*(\\d+):(\\d{1,2}(?:\\.\\d+)?)\\s*$", v) { return (Double(m[1]) ?? 0) * 60 + (Double(m[2]) ?? 0) }
    return Double(v.trimmingCharacters(in: .whitespaces))
}

func chordsToText(_ s: Song) -> String { return s.ch.map { tFmt($0.t) + " " + $0.c }.joined(separator: "\n") }

func chordsFromText(_ tx: String) -> [Chord] {
    var o = [Chord]()
    for l in tx.components(separatedBy: "\n") {
        guard let m = rxMatch("^\\s*([\\d:.]+)\\s+(\\S+)\\s*$", l), let t = tParse(m[1]) else { continue }
        if rxMatch("^[A-G][#b]?[A-Za-z0-9#b+\\-\\/]{0,8}$", m[2]) == nil { continue }
        o.append(Chord(t: (t * 100).rounded() / 100, c: m[2]))
    }
    return o.sorted { $0.t < $1.t }
}

private func chAt(_ s: Song, _ a: Double, _ b: Double) -> [String] {
    var o = [String]()
    var last: String? = nil
    for q in s.ch {
        if q.t <= a + 0.05 { last = q.c } else if q.t < b { o.append(q.c) }
    }
    if let l = last { o.insert(l, at: 0) }
    var out = [String]()
    for (i, c) in o.enumerated() where c != "N" && (i == 0 || c != o[i - 1]) { out.append(c) }
    return out
}

/// Letra con los acordes sobre cada línea (solo si la letra tiene tiempos).
func lyricsWithChords(_ s: Song) -> String {
    var o = [String]()
    for c in s.secs {
        o.append("[" + c.n + "]")
        for (i, l) in c.l.enumerated() {
            var nx: Double? = nil
            var j = i + 1
            while j < c.l.count { if let t = c.l[j].ts { nx = t; break }; j += 1 }
            var ch = [String]()
            if let t = l.ts { ch = chAt(s, t, nx ?? t + 4) }
            o.append((ch.isEmpty ? "" : ch.joined(separator: "  ") + "\n") + l.x)
        }
        o.append("")
    }
    return o.joined(separator: "\n")
}

/// Nota y modo a partir de un texto («D», «F#m», «Bb»…).
func parseKey(_ t: String) -> (k: String, mn: Int)? {
    guard let m = rxMatch("^\\s*([A-Ga-g])\\s*([#♯b♭]?)\\s*(.*)$", t) else { return nil }
    let N: [String: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
    var n = N[m[1].uppercased()] ?? 0
    if m[2] == "#" || m[2] == "♯" { n += 1 } else if m[2] == "b" || m[2] == "♭" { n -= 1 }
    n = ((n % 12) + 12) % 12
    let rest = m[3].lowercased()
    let minor = rxMatch("^(m|min|minor)(?!aj)", rest) != nil
    return (KEYS[n], minor ? 1 : 0)
}

/// Transpone un acorde (C, Am7, F/A…) d semitonos.
func transposeChord(_ c: String, _ d: Int) -> String {
    guard let m = rxMatch("^([A-G])([#b]?)([^/]*)(?:/([A-G])([#b]?))?$", c) else { return c }
    func g(_ x: String, _ y: String) -> String {
        let N: [String: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        let v = ((N[x] ?? 0) + (y == "#" ? 1 : (y == "b" ? -1 : 0)) + d + 120) % 12
        return KEYS[v]
    }
    return g(m[1], m[2]) + m[3] + (m[4].isEmpty ? "" : "/" + g(m[4], m[5]))
}
