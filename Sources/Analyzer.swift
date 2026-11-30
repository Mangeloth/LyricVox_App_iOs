import Foundation
import AVFoundation

struct AnaResult {
    var dur: Double
    var tuneCents: Int
    var k: String
    var mn: Int
    var conf: Double
    var bpm: Double
    var bpmConf: Double
    var chords: [Chord]
}

/// Análisis de audio en el teléfono: tono, BPM y acordes (misma idea que el analizador de LyricVox App).
/// Es una estimación: conviene revisarla a oído.
enum Analyzer {
    private static let MAJ: [Float] = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    private static let MIN: [Float] = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

    final class FFT {
        let n: Int
        private var cosT: [Float], sinT: [Float], rev: [Int]
        init(_ n: Int) {
            self.n = n
            cosT = [Float](repeating: 0, count: n / 2)
            sinT = [Float](repeating: 0, count: n / 2)
            rev = [Int](repeating: 0, count: n)
            let bits = Int((log(Double(n)) / log(2.0)).rounded())
            for i in 0..<(n / 2) {
                cosT[i] = Float(cos(2 * Double.pi * Double(i) / Double(n)))
                sinT[i] = Float(-sin(2 * Double.pi * Double(i) / Double(n)))
            }
            for i in 0..<n {
                var r = 0
                for j in 0..<bits where i & (1 << j) != 0 { r |= 1 << (bits - 1 - j) }
                rev[i] = r
            }
        }
        func run(_ re: inout [Float], _ im: inout [Float]) {
            for i in 0..<n {
                let j = rev[i]
                if j > i { re.swapAt(i, j); im.swapAt(i, j) }
            }
            var size = 2
            while size <= n {
                let half = size >> 1
                let step = n / size
                var i = 0
                while i < n {
                    var k = 0
                    for j in i..<(i + half) {
                        let a = j + half
                        let tr = re[a] * cosT[k] - im[a] * sinT[k]
                        let ti = re[a] * sinT[k] + im[a] * cosT[k]
                        re[a] = re[j] - tr; im[a] = im[j] - ti
                        re[j] += tr; im[j] += ti
                        k += step
                    }
                    i += size
                }
                size <<= 1
            }
        }
    }

    private static func hann(_ n: Int) -> [Float] {
        return (0..<n).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(n - 1))) }
    }

    private static func corr(_ a: [Float], _ b: [Float]) -> Float {
        let n = a.count
        var ma: Float = 0, mb: Float = 0
        for i in 0..<n { ma += a[i]; mb += b[i] }
        ma /= Float(n); mb /= Float(n)
        var sa: Float = 0, sb: Float = 0, sab: Float = 0
        for i in 0..<n {
            sa += (a[i] - ma) * (a[i] - ma)
            sb += (b[i] - mb) * (b[i] - mb)
            sab += (a[i] - ma) * (b[i] - mb)
        }
        return sab / (sa * sb + 1e-12).squareRoot()
    }

    private static func rot(_ p: [Float], _ k: Int) -> [Float] {
        return (0..<12).map { p[(($0 - k) % 12 + 12) % 12] }
    }

    // MARK: lectura del archivo

    /// Lee el audio a mono y lo reduce a ~11 kHz. Devuelve (muestras, frecuencia, duración).
    private static func load(_ url: URL, progress: (Double) -> Void) -> (y: [Float], fs: Double, dur: Double)? {
        guard let f = try? AVAudioFile(forReading: url) else { return nil }
        let sr = f.processingFormat.sampleRate
        let total = f.length
        let dur = Double(total) / sr
        if dur > 1200 { return ([], sr, dur) }
        let d = max(1, Int((sr / 11025).rounded()))
        let ch = Int(f.processingFormat.channelCount)
        guard let buf = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: 65536) else { return nil }
        var y = [Float]()
        y.reserveCapacity(Int(total) / d + 1)
        var acc: Float = 0
        var cnt = 0
        var done: AVAudioFramePosition = 0
        while done < total {
            do { try f.read(into: buf, frameCount: 65536) } catch { break }
            let n = Int(buf.frameLength)
            if n == 0 { break }
            guard let data = buf.floatChannelData else { break }
            for i in 0..<n {
                var s: Float = 0
                for c in 0..<ch { s += data[c][i] }
                acc += s / Float(ch)
                cnt += 1
                if cnt == d { y.append(acc / Float(d)); acc = 0; cnt = 0 }
            }
            done += AVAudioFramePosition(n)
            progress(Double(done) / Double(total))
        }
        return (y, sr / Double(d), dur)
    }

    // MARK: análisis

    static func analyze(url: URL, progress: @escaping (Double, String) -> Void, done: @escaping (AnaResult?, String?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let p: (Double, String) -> Void = { v, w in DispatchQueue.main.async { progress(v, w) } }
            let fin: (AnaResult?, String?) -> Void = { r, e in DispatchQueue.main.async { done(r, e) } }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let L = load(url, progress: { p($0 * 0.1, "leyendo") }) else { fin(nil, "No se pudo abrir ese audio. Prueba con mp3, m4a o wav."); return }
            if L.dur > 1200 { fin(nil, "El audio dura más de 20 minutos; usa solo la canción."); return }
            let y = L.y, fs = L.fs
            let N = 4096, H = 2048
            let nf = max(0, (y.count - N) / H + 1)
            if nf < 4 { fin(nil, "Audio demasiado corto"); return }
            let fft = FFT(N), w = hann(N)
            var re = [Float](repeating: 0, count: N), im = [Float](repeating: 0, count: N)
            var mag = [Float](repeating: 0, count: N / 2)
            let fHz = fs / Double(N)
            let loB = Int((60 / fHz).rounded(.up)), hiB = Int((2200 / fHz).rounded(.down))
            var tuneH = [Float](repeating: 0, count: 20)

            func frame(_ f0: Int, _ useTune: Bool, _ tune: Double, _ ch: inout [Float]) -> Float {
                let pos = f0 * H
                for i in 0..<N { re[i] = y[pos + i] * w[i]; im[i] = 0 }
                fft.run(&re, &im)
                for b in 1..<(N / 2) { mag[b] = (re[b] * re[b] + im[b] * im[b]).squareRoot().squareRoot() }
                var e: Float = 0
                for b in loB...hiB {
                    let m = mag[b]
                    if m < mag[b - 1] || m < mag[b + 1] || m <= 0 { continue }
                    let fr = Double(b) * fHz
                    let mid = 69 + 12 * log(fr / 440) / log(2.0)
                    e += m * m
                    if !useTune {
                        let d = mid - mid.rounded()
                        let q = max(0, min(19, Int(floor((d + 0.5) * 20))))
                        tuneH[q] += m
                    } else {
                        let mm = mid - tune
                        let pc = ((Int(mm.rounded()) % 12) + 12) % 12
                        let wt: Float = fr < 100 ? 0.6 : (fr > 1500 ? 0.5 : 1)
                        ch[pc] += m * wt
                    }
                }
                return e
            }

            // 0: afinación
            var dummy = [Float](repeating: 0, count: 12)
            var f = 0
            while f < nf { _ = frame(f, false, 0, &dummy); f += 3; if f % 60 == 0 { p(0.1 + 0.05 * Double(f) / Double(nf), "afinación") } }
            var bi = 0
            var bs: Float = -1
            for i in 0..<20 {
                let s = tuneH[i] + 0.5 * (tuneH[(i + 19) % 20] + tuneH[(i + 1) % 20])
                if s > bs { bs = s; bi = i }
            }
            var tune = (Double(bi) + 0.5) / 20 - 0.5
            if abs(tune) < 0.04 { tune = 0 }

            // 1: cromagrama
            var chroma = [[Float]](), energy = [Float]()
            chroma.reserveCapacity(nf); energy.reserveCapacity(nf)
            for i in 0..<nf {
                var ch = [Float](repeating: 0, count: 12)
                let e = frame(i, true, tune, &ch)
                chroma.append(ch); energy.append(e)
                if i % 60 == 0 { p(0.15 + 0.45 * Double(i) / Double(nf), "espectro") }
            }
            p(0.62, "acordes")

            // 2: tono y acordes
            var g = [Float](repeating: 0, count: 12)
            let maxE = energy.max() ?? 0
            var norm = [[Float]](), valid = [Bool]()
            for i in 0..<nf {
                var s: Float = 0
                for k in 0..<12 { s += chroma[i][k] * chroma[i][k] }
                s = s.squareRoot() + 1e-9
                valid.append(energy[i] > maxE * 0.004)
                let n = chroma[i].map { $0 / s }
                norm.append(n)
                if valid[i] { for k in 0..<12 { g[k] += n[k] } }
            }
            var keys = [(k: Int, mn: Int, s: Float)]()
            for k in 0..<12 {
                keys.append((k, 0, corr(g, rot(MAJ, k))))
                keys.append((k, 1, corr(g, rot(MIN, k))))
            }
            keys.sort { $0.s > $1.s }
            let K0 = keys[0]

            var T = [[Float]](), names = [String]()
            for k in 0..<12 {
                var t = [Float](repeating: 0, count: 12)
                t[k] = 1; t[(k + 4) % 12] = 0.9; t[(k + 7) % 12] = 0.95
                T.append(t); names.append(KEYS[k])
            }
            for k in 0..<12 {
                var t = [Float](repeating: 0, count: 12)
                t[k] = 1; t[(k + 3) % 12] = 0.9; t[(k + 7) % 12] = 0.95
                T.append(t); names.append(KEYS[k] + "m")
            }
            for j in 0..<24 {
                var q: Float = 0
                for k in 0..<12 { q += T[j][k] * T[j][k] }
                q = q.squareRoot()
                for k in 0..<12 { T[j][k] /= q }
            }
            var B = Set<Int>()
            do {
                let sc = K0.mn == 1 ? [0, 2, 3, 5, 7, 8, 10] : [0, 2, 4, 5, 7, 9, 11]
                let qual = K0.mn == 1 ? [1, 0, 0, 1, 1, 0, 0] : [0, 1, 1, 0, 0, 1, 0]
                for d in 0..<7 { B.insert((K0.k + sc[d]) % 12 + (qual[d] == 1 ? 12 : 0)) }
            }
            let LL = 24
            var prev = [Float](repeating: 0, count: LL), cur = [Float](repeating: 0, count: LL), em = [Float](repeating: 0, count: LL)
            let stay = Float(log(0.92)), chg = Float(log(0.08 / 23))
            var bp = [[UInt8]]()
            bp.reserveCapacity(nf)
            for i in 0..<nf {
                var bpi = [UInt8](repeating: 0, count: LL)
                var best: Float = -1e9
                var bi2 = 0
                for a in 0..<LL where prev[a] > best { best = prev[a]; bi2 = a }
                for a in 0..<LL {
                    if valid[i] {
                        var sc: Float = 0
                        for k in 0..<12 { sc += norm[i][k] * T[a][k] }
                        sc *= B.contains(a) ? 1.07 : 1
                        em[a] = 14 * sc
                    } else { em[a] = 0 }
                    let s1 = prev[a] + stay, s2 = best + chg
                    if s1 >= s2 { cur[a] = s1 + em[a]; bpi[a] = UInt8(a) } else { cur[a] = s2 + em[a]; bpi[a] = UInt8(bi2) }
                }
                bp.append(bpi)
                prev = cur
            }
            var bj = 0
            var v: Float = -1e18
            for a in 0..<LL where prev[a] > v { v = prev[a]; bj = a }
            var path = [Int](repeating: 0, count: nf)
            var i3 = nf - 1
            while i3 >= 0 { path[i3] = bj; bj = Int(bp[i3][bj]); i3 -= 1 }

            var segs = [Chord]()
            var last = ""
            var dTime = [String: Double]()
            for i in 0..<nf {
                let cn = valid[i] ? names[path[i]] : "N"
                let tt = max(0, (Double(i * H) + Double(N) / 2) / fs - (i == 0 ? Double(N) / 2 / fs : 0))
                if cn != last { segs.append(Chord(t: (tt * 100).rounded() / 100, c: cn)); last = cn }
                if cn != "N" { dTime[cn, default: 0] += Double(H) / fs }
            }
            var K = K0
            let rel = K0.mn == 1 ? (k: (K0.k + 3) % 12, mn: 0) : (k: (K0.k + 9) % 12, mn: 1)
            func tn(_ k: Int, _ mn: Int) -> Double { return dTime[KEYS[k] + (mn == 1 ? "m" : "")] ?? 0 }
            let second = keys.dropFirst().first { $0.k == rel.k && $0.mn == rel.mn }
            if let sec = second, K0.s - sec.s < 0.08, tn(rel.k, rel.mn) > tn(K0.k, K0.mn) * 1.25 { K = (rel.k, rel.mn, sec.s) }
            let other = (keys[1].k == K.k && keys[1].mn == K.mn) ? keys[2].s : keys[1].s
            let conf = max(0, min(1, Double((K.s - other) * 6 + 0.3)))
            p(0.8, "tempo")
            let bpm = estimateBPM(y, fs)
            let res = AnaResult(dur: L.dur, tuneCents: Int((tune * 100).rounded()), k: KEYS[K.k], mn: K.mn, conf: (conf * 100).rounded() / 100,
                                bpm: bpm.bpm, bpmConf: bpm.conf, chords: segs)
            fin(res, nil)
        }
    }

    private static func estimateBPM(_ y: [Float], _ fs: Double) -> (bpm: Double, conf: Double) {
        let N = 1024, H = 256
        let fft = FFT(N), w = hann(N)
        var re = [Float](repeating: 0, count: N), im = [Float](repeating: 0, count: N)
        let nf = (y.count - N) / H + 1
        let fr = fs / Double(H)
        if nf < 200 { return (0, 0) }
        var prev = [Float](repeating: 0, count: N / 2)
        var onset = [Float](repeating: 0, count: nf)
        for i in 0..<nf {
            for b in 0..<N { re[b] = y[i * H + b] * w[b]; im[b] = 0 }
            fft.run(&re, &im)
            var s: Float = 0
            for b in 2..<200 {
                let m = log(1 + 40 * (re[b] * re[b] + im[b] * im[b]).squareRoot())
                let d = m - prev[b]
                prev[b] = m
                if d > 0 { s += d }
            }
            onset[i] = s
        }
        var mean: Float = 0
        for i in 0..<nf { mean += onset[i] }
        mean /= Float(nf)
        for i in 0..<nf { onset[i] = max(0, onset[i] - mean) }
        let lo = Int(floor(fr * 60 / 200)), hi = Int(ceil(fr * 60 / 60))
        var best: Double = 0, bl = 0, sum: Double = 0, cnt = 0
        func ac(_ lag: Int) -> Double {
            var a: Float = 0
            for i in lag..<nf { a += onset[i] * onset[i - lag] }
            return Double(a) / Double(nf - lag)
        }
        for lag in lo...hi {
            var a = ac(lag)
            let b = 60 * fr / Double(lag)
            let pr = exp(-pow(log(b / 110) / log(2.0), 2) / (2 * 0.75 * 0.75))
            a *= pr
            sum += a; cnt += 1
            if a > best { best = a; bl = lag }
        }
        if bl == 0 { return (0, 0) }
        var l0 = Double(bl)
        if bl > lo && bl < hi {
            let a0 = ac(bl - 1), a1 = ac(bl), a2 = ac(bl + 1)
            let dd = a0 + a2 - 2 * a1
            if dd != 0 { l0 = Double(bl) + (a0 - a2) / (2 * dd) }
        }
        return ((60 * fr / l0 * 10).rounded() / 10, (min(1, best / (sum / Double(cnt)) / 4) * 100).rounded() / 100)
    }
}
