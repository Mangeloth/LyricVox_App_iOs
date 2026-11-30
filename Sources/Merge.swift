import Foundation

/// Mezcla de 3 vías entre esta biblioteca (L), la de la Deck (R) y la «base» (huellas de lo último sincronizado).
/// Lo nuevo de cualquier lado se suma; si solo cambió un lado gana ese; si cambiaron los dos se pregunta.
struct SnapSet: Codable { var h: String; var n: String; var s: [Int] }

struct BaseSnap: Codable {
    var songs: [String: String]
    var sets: [String: SnapSet]
    var act: Int
    var cur: Int
    var fol: [String]
}

struct ReviewItem {
    var key: String
    var title: String
    var detail: String
    var options: [(value: String, label: String)]
    var def: String
}

struct MergeResult {
    var lib: Library
    var review: [ReviewItem]
    var toDeck: Int
    var toLocal: Int
    var needs: Bool { return !review.isEmpty }
}

enum Merge {
    private static func h(_ s: String) -> String {
        var x: UInt32 = 5381
        for u in s.unicodeScalars { x = (x &<< 5) &+ x &+ u.value }
        return String(x, radix: 36) + "." + String(s.unicodeScalars.count)
    }

    static func sh(_ s: Song) -> String {
        let ch = s.ch.map { String($0.t) + $0.c }.joined(separator: ",")
        let secs = s.secs.map { c in c.n + "\u{2}" + c.l.map { $0.x + "\u{3}" + ($0.ts == nil ? "-" : String($0.ts!)) }.joined(separator: "\u{4}") }.joined(separator: "\u{5}")
        return h([s.t, s.a, s.f, String(s.bpm), s.k, String(s.mn == 1 ? 1 : 0), ch, String(s.off), String(s.dur), s.nt, secs].joined(separator: "\u{1}"))
    }

    static func ph(_ p: SetList) -> String {
        return h([p.n, p.s.map { String($0) }.joined(separator: ","), p.a, p.vn, p.ci, p.dt, String(p.lk == 1 ? 1 : 0)].joined(separator: "\u{1}"))
    }

    private static func key(_ s: Song) -> String {
        return (s.t + "|" + s.a).lowercased().components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func uniq<T: Hashable>(_ a: [T]) -> [T] {
        var seen = Set<T>()
        return a.filter { seen.insert($0).inserted }
    }

    static func snapshot(_ lib: Library) -> BaseSnap {
        var b = BaseSnap(songs: [:], sets: [:], act: lib.act, cur: lib.cur, fol: lib.fol)
        for s in lib.songs { b.songs[String(s.id)] = sh(s) }
        for p in lib.sets { b.sets[String(p.id)] = SnapSet(h: ph(p), n: p.n, s: p.s) }
        return b
    }

    static func merge(_ L: Library, _ R: Library, _ B: BaseSnap?, delSongs: [Int], delSets: [Int], choices ch: [String: String]) -> MergeResult {
        let bs = B?.songs ?? [:]
        let bp = B?.sets ?? [:]
        var review = [ReviewItem]()
        var Ls = [Int: Song](), Rs = [Int: Song](), Lp = [Int: SetList](), Rp = [Int: SetList]()
        for s in L.songs { Ls[s.id] = s }
        for s in R.songs { Rs[s.id] = s }
        for p in L.sets { Lp[p.id] = p }
        for p in R.sets { Rp[p.id] = p }
        let dS = Set(delSongs), dP = Set(delSets)

        var songs = [Song]()
        var order = [Int]()
        var seen = Set<Int>()
        for s in R.songs + L.songs where seen.insert(s.id).inserted { order.append(s.id) }
        var lonly = [Song](), ronly = [Song]()
        var remap = [Int: Int](), dropped = Set<Int>()

        for id in order {
            let l = Ls[id], r = Rs[id], b = bs[String(id)]
            if let l = l, let r = r {
                let hl = sh(l), hr = sh(r)
                if hl == hr { songs.append(r); continue }
                let cl = b == nil || hl != b!, cr = b == nil || hr != b!
                if cl && !cr { songs.append(l) } else if !cl && cr { songs.append(r) } else {
                    let k = "c:s:" + String(id)
                    var c = ch[k]
                    if c == nil {
                        review.append(ReviewItem(key: k, title: l.t, detail: "Cambió aquí y en la Deck",
                                                 options: [("l", "Conservar la de este teléfono"), ("r", "Conservar la de la Deck")], def: "l"))
                        c = "l"
                    }
                    songs.append(c == "r" ? r : l)
                }
            } else if let l = l {
                lonly.append(l)
            } else if let r = r {
                if dS.contains(id) {
                    let changed = !(b != nil && sh(r) == b!)
                    let k = "d:s:" + String(id)
                    var c = ch[k]
                    if c == nil {
                        review.append(ReviewItem(key: k, title: r.t, detail: changed ? "La borraste aquí, pero en la Deck cambió después" : "La borraste aquí",
                                                 options: [("del", "Borrarla también en la Deck"), ("keep", "Conservarla")], def: changed ? "keep" : "del"))
                        c = changed ? "keep" : "del"
                    }
                    if c != "del" { songs.append(r) }
                } else { ronly.append(r) }
            }
        }
        var rk = [String: [Song]]()
        for r in ronly { rk[key(r), default: []].append(r) }
        var used = Set<Int>()
        for l in lonly {
            guard let m = (rk[key(l)] ?? []).first(where: { !used.contains($0.id) }) else { songs.append(l); continue }
            used.insert(m.id)
            if sh(l) == sh(m) { remap[l.id] = m.id; continue }
            let k = "u:" + String(l.id) + ":" + String(m.id)
            var c = ch[k]
            if c == nil {
                review.append(ReviewItem(key: k, title: l.t, detail: "Existe aquí y en la Deck con distinto contenido",
                                         options: [("both", "Conservar las dos"), ("l", "Solo la de este teléfono"), ("r", "Solo la de la Deck")], def: "both"))
                c = "both"
            }
            if c == "both" { songs.append(l) }
            else if c == "l" { remap[m.id] = l.id; dropped.insert(m.id); songs.append(l) }
            else { remap[l.id] = m.id }
        }
        for r in ronly where !dropped.contains(r.id) { songs.append(r) }
        var sid = Set<Int>()
        for s in songs { sid.insert(s.id) }

        func rm(_ p: SetList) -> SetList {
            var o = p
            o.s = uniq(p.s.map { remap[$0] ?? $0 })
            return o
        }
        var sets = [SetList]()
        var sorder = [Int]()
        var sseen = Set<Int>()
        for p in R.sets + L.sets where sseen.insert(p.id).inserted { sorder.append(p.id) }
        for id in sorder {
            let l = Lp[id], r = Rp[id], b = bp[String(id)]
            if let l = l, let r = r {
                if ph(rm(l)) == ph(rm(r)) { sets.append(rm(r)); continue }
                let cl = b == nil || ph(l) != b!.h, cr = b == nil || ph(r) != b!.h
                if cl && !cr { sets.append(rm(l)) } else if !cl && cr { sets.append(rm(r)) } else if let b = b {
                    let lm = rm(l), rr = rm(r)
                    let remL = b.s.filter { !l.s.contains($0) }, remR = b.s.filter { !r.s.contains($0) }
                    var out = lm.s.filter { !remR.contains($0) }
                    for i in rr.s where !out.contains(i) && !remL.contains(i) { out.append(i) }
                    var o = (l.lk == 1 || r.lk == 0) ? l : r
                    o.id = id
                    o.n = l.n != b.n ? l.n : r.n
                    o.s = out
                    sets.append(o)
                } else {
                    let k = "c:p:" + String(id)
                    var c = ch[k]
                    if c == nil {
                        review.append(ReviewItem(key: k, title: l.n, detail: "El setlist cambió aquí y en la Deck",
                                                 options: [("l", "Conservar el de este teléfono"), ("r", "Conservar el de la Deck")], def: "l"))
                        c = "l"
                    }
                    sets.append(rm(c == "r" ? r : l))
                }
            } else if let l = l {
                sets.append(rm(l))
            } else if let r = r {
                if dP.contains(id) {
                    let changed = !(b != nil && ph(r) == b!.h)
                    let k = "d:p:" + String(id)
                    var c = ch[k]
                    if c == nil {
                        review.append(ReviewItem(key: k, title: r.n, detail: changed ? "Lo borraste aquí, pero en la Deck cambió después" : "Lo borraste aquí",
                                                 options: [("del", "Borrarlo también en la Deck"), ("keep", "Conservarlo")], def: changed ? "keep" : "del"))
                        c = changed ? "keep" : "del"
                    }
                    if c != "del" { sets.append(rm(r)) }
                } else { sets.append(rm(r)) }
            }
        }
        for i in sets.indices { sets[i].s = sets[i].s.filter { sid.contains($0) } }
        if sets.isEmpty { sets.append(SetList(id: 1, n: "SETLIST 1")) }
        var act = (B != nil && L.act != B!.act) ? L.act : R.act
        act = remap[act] ?? act
        if !sets.contains(where: { $0.id == act }) { act = sets[0].id }
        var cur = (B != nil && L.cur != B!.cur) ? L.cur : R.cur
        cur = remap[cur] ?? cur
        if !sid.contains(cur) { cur = songs.first?.id ?? 0 }

        var usedF = Set<String>()
        for s in songs { usedF.insert(s.f) }
        let bf = B?.fol
        let lf = L.fol, rf = R.fol
        var fol = uniq((rf + lf).filter { x in
            if x.isEmpty { return false }
            if usedF.contains(x) { return true }
            let inL = lf.contains(x), inR = rf.contains(x), inB = bf?.contains(x) ?? false
            return (inL && inR) || (!inB && (inL || inR))
        } + songs.map { $0.f }.filter { !$0.isEmpty })
        fol = uniq(fol)

        var toDeck = 0, toLocal = 0
        for s in songs {
            if Rs[s.id] == nil || sh(Rs[s.id]!) != sh(s) { toDeck += 1 }
            if Ls[s.id] == nil || sh(Ls[s.id]!) != sh(s) { toLocal += 1 }
        }
        var out = Library()
        out.fol = fol; out.sets = sets; out.songs = songs; out.act = act; out.cur = cur
        return MergeResult(lib: out, review: review, toDeck: toDeck, toLocal: toLocal)
    }
}
