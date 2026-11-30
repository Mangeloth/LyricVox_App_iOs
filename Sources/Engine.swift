import Foundation
import QuartzCore
import AVFoundation
import AudioToolbox

/// Lógica del escenario (misma que el firmware 1.12 de LyricVox): línea actual, reproducción, avance por tiempos,
/// cuenta regresiva, seguimiento de frase y compases del metrónomo.
final class StageEngine {
    struct Ref { var sec: Int; var idx: Int }

    private(set) var song: Song?
    private(set) var flat: [Ref] = []
    private(set) var ts: [Double?] = []
    private(set) var line = 0
    private(set) var playing = false
    private var t0 = 0.0
    private(set) var lastBeat = -1

    var bpm: Double { return Double(max(40, min(240, song?.bpm ?? 100))) }
    var beat: Double { return 60.0 / bpm }
    var hasTs: Bool { return ts.contains { $0 != nil } }

    func load(_ s: Song?) {
        song = s
        flat = []; ts = []
        line = 0; playing = false; lastBeat = -1
        guard let s = s else { return }
        for (si, sec) in s.secs.enumerated() {
            for (li, l) in sec.l.enumerated() {
                flat.append(Ref(sec: si, idx: li))
                ts.append(l.ts == nil ? nil : l.ts! - s.off)
            }
        }
    }

    func text(_ i: Int) -> String {
        guard let s = song, i >= 0, i < flat.count else { return "" }
        return s.secs[flat[i].sec].l[flat[i].idx].x
    }

    func secName(_ i: Int) -> String {
        guard let s = song, i >= 0, i < flat.count else { return "" }
        return s.secs[flat[i].sec].n
    }

    var sec: Int { return line < flat.count ? flat[line].sec : 0 }
    var secCount: Int { return song?.secs.count ?? 0 }

    /// Índice de la primera línea de una sección.
    func firstLine(of sec: Int) -> Int { return flat.firstIndex { $0.sec == sec } ?? 0 }

    // MARK: tiempo

    func elapsed() -> Double { return CACurrentMediaTime() - t0 }

    /// Segundo en que debe estar la línea i (con tiempo propio, o contando 4 tiempos por línea).
    func timeOf(_ i: Int) -> Double {
        if let t = ts[i] { return t }
        if hasTs {
            var j = i - 1
            while j >= 0 { if let t = ts[j] { return t }; j -= 1 }
            return 0
        }
        return Double(i) * 4 * beat
    }

    func toggle() {
        if playing { playing = false; return }
        guard !flat.isEmpty else { return }
        playing = true
        t0 = CACurrentMediaTime() - (line == 0 ? 0 : timeOf(line))
        lastBeat = Int(floor(elapsed() / beat)) - 1
    }

    func pause() { playing = false }

    func go(_ i: Int) {
        guard !flat.isEmpty else { return }
        line = max(0, min(flat.count - 1, i))
        if playing {
            t0 = CACurrentMediaTime() - timeOf(line)
            lastBeat = Int(floor(elapsed() / beat)) - 1
        }
    }

    func step(_ d: Int) { go(line + d) }

    func goSec(_ d: Int) {
        let s = max(0, min(secCount - 1, sec + d))
        if d < 0 && line != firstLine(of: sec) { go(firstLine(of: sec)); return }
        go(firstLine(of: s))
    }

    /// Avanza la línea sola con el reloj. Devuelve true si cambió la línea.
    func tick() -> Bool {
        guard playing, !flat.isEmpty else { return false }
        let e = elapsed()
        var target = line
        if hasTs {
            var f = -1
            for i in 0..<ts.count { if let t = ts[i], t <= e { f = i } }
            if f >= 0 { target = f } else { target = 0 }
        } else {
            target = min(flat.count - 1, max(0, Int(e / (4 * beat))))
        }
        if target != line { line = target; return true }
        return false
    }

    /// Cuenta regresiva «ENTRA …» antes de una entrada lejana.
    func countdown() -> (n: Int, label: String)? {
        guard playing, hasTs else { return nil }
        let e = elapsed()
        var nxt = -1
        for i in 0..<ts.count { if let t = ts[i], t > e { nxt = i; break } }
        guard nxt >= 0, let tn = ts[nxt] else { return nil }
        var ct = 0.0
        var j = nxt - 1
        while j >= 0 { if let t = ts[j] { ct = t; break }; j -= 1 }
        let gap = tn - ct
        let rem = tn - e
        let step = Double(Prefs.cdStep)
        if gap >= max(5, 8 * beat) && rem <= 4 * beat * step {   // solo los últimos 4 números
            let n = Int(ceil(rem / (beat * step)))
            if n >= 1 { return (n, "ENTRA " + secName(nxt)) }
        }
        return nil
    }

    /// Cuántas palabras de la línea actual van «cantadas» (0…total).
    func painted(words: Int) -> Int {
        guard playing, words > 0, line < flat.count else { return 0 }
        let e = elapsed()
        let start = timeOf(line)
        var end = start + 4 * beat
        var j = line + 1
        while j < ts.count { if let t = ts[j] { end = t; break }; j += 1 }
        if end <= start { return 0 }
        let p = max(0, min(1, (e - start) / (end - start)))
        return Int(p * Double(words) + 0.5)
    }

    /// Devuelve el número de tiempo (0, 1, 2…) si empezó un tiempo nuevo desde la última vez.
    func newBeat() -> Int? {
        guard playing else { return nil }
        let b = Int(floor(elapsed() / beat))
        if b > lastBeat { lastBeat = b; return b }
        return nil
    }

    /// 0…1: avance dentro del tiempo actual (para el pulso del fondo).
    func beatPhase() -> Double {
        guard playing else { return 0 }
        let x = elapsed() / beat
        return x - floor(x)
    }
}

/// Sonido y vibración del metrónomo.
final class Metronome {
    static let shared = Metronome()
    private var hi: AVAudioPlayer?
    private var lo: AVAudioPlayer?

    private init() {
        hi = Metronome.make(1500)
        lo = Metronome.make(1000)
    }

    private static func make(_ freq: Double) -> AVAudioPlayer? {
        let sr = 44100.0
        let n = Int(sr * 0.045)
        var pcm = [Int16](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / sr
            pcm[i] = Int16(sin(2 * Double.pi * freq * t) * exp(-t * 90) * 26000)
        }
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        d.append("RIFF".data(using: .ascii)!); u32(UInt32(36 + n * 2)); d.append("WAVE".data(using: .ascii)!)
        d.append("fmt ".data(using: .ascii)!); u32(16); u16(1); u16(1); u32(44100); u32(44100 * 2); u16(2); u16(16)
        d.append("data".data(using: .ascii)!); u32(UInt32(n * 2))
        for s in pcm { u16(UInt16(bitPattern: s)) }
        let p = try? AVAudioPlayer(data: d)
        p?.prepareToPlay()
        return p
    }

    func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true, options: [])
    }

    func click(accent: Bool) {
        let p = accent ? hi : lo
        p?.currentTime = 0
        p?.play()
    }

    func vibrate() { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
}
