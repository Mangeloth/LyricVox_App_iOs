import UIKit

extension Notification.Name {
    static let prefsChanged = Notification.Name("lyricvox.prefsChanged")
}

/// Ajustes de la letra en el escenario (mismos valores que LyricVox App y el fw de la Deck).
struct ViewSettings: Codable {
    var sz = 4      // tamaño 1…6
    var hdr = 1     // encabezado
    var ftr = 1     // pie
    var dim = 1     // atenuar líneas que no son la actual
    var pv = 1      // líneas de contexto antes de la actual (0…3)
    var fit = 1     // auto-ajuste
    var ph = 1      // seguir la frase
    var un = 0      // 1 = CONTINUO (toda la letra con scroll), 0 = POR LÍNEA
    var br = 0      // brillo: 0 = máximo … 3 = mínimo
    var al = 1      // alineación 0 izq, 1 centro, 2 der
    var mt = 0      // metrónomo: 0 no, 1 visual, 2 sonido, 3 ambos, 4 vibrar
}

/// Apariencia (misma que ui.js de LyricVox App).
struct Look: Codable {
    var th = "a"            // a = Escenario, b = Panel, c = Minimal
    var ani = 8             // animación del fondo (8 = clásica)
    var pal = 0             // paleta
    var acc = "#ff6400"     // color de acento
    var inten = 55          // intensidad del fondo 0…100
    var fx = 1              // fondo animado
    var cyc = 0             // el acento cambia solo
    var bpm = 0             // pulso al ritmo
}

enum Prefs {
    private static let d = UserDefaults.standard

    private static func load<T: Decodable>(_ key: String, _ def: T) -> T {
        if let data = d.data(forKey: key), let v = try? JSONDecoder().decode(T.self, from: data) { return v }
        return def
    }

    private static func save<T: Encodable>(_ key: String, _ v: T) {
        if let data = try? JSONEncoder().encode(v) { d.set(data, forKey: key) }
        NotificationCenter.default.post(name: .prefsChanged, object: nil)
    }

    static var vw: ViewSettings = load("lv.vw", ViewSettings()) {
        didSet { save("lv.vw", vw) }
    }

    static var look: Look = load("lv.look", Look()) {
        didSet { save("lv.look", look) }
    }

    /// Alto contraste: fondo negro y letra blanca. Guarda la apariencia anterior para volver.
    static var highContrast: Bool {
        get { return d.bool(forKey: "lv.hc") }
        set {
            if newValue {
                if !d.bool(forKey: "lv.hc"), let data = try? JSONEncoder().encode(look) { d.set(data, forKey: "lv.hcprev") }
                d.set(true, forKey: "lv.hc")
                var l = look
                l.fx = 0; l.inten = 0; l.acc = "#ffffff"; l.cyc = 0; l.bpm = 0
                look = l
            } else {
                d.set(false, forKey: "lv.hc")
                var l = look
                if let data = d.data(forKey: "lv.hcprev"), let p = try? JSONDecoder().decode(Look.self, from: data) {
                    l.fx = p.fx; l.inten = p.inten; l.acc = p.acc; l.cyc = p.cyc; l.bpm = p.bpm
                } else {
                    l.fx = 1; l.inten = 55; l.acc = "#ff6400"
                }
                look = l
            }
        }
    }

    /// Rendimiento: "auto", "on" (ligero) u "off".
    static var perf: String {
        get { return d.string(forKey: "lv.perf") ?? "auto" }
        set { d.set(newValue, forKey: "lv.perf"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    /// Introducción: "auto", "full", "short" o "none".
    static var intro: String {
        get { return d.string(forKey: "lv.intro") ?? "auto" }
        set { d.set(newValue, forKey: "lv.intro") }
    }
    static var showFPS: Bool {
        get { return d.bool(forKey: "lv.fps") }
        set { d.set(newValue, forKey: "lv.fps"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var slow: Bool {
        get { return d.bool(forKey: "lv.slow") }
        set { d.set(newValue, forKey: "lv.slow"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }

    /// Motivo por el que el modo ligero estaría activo en automático ("" = ninguno).
    static var whyLite: String {
        if perf == "on" { return "lo activaste tú" }
        if perf == "off" { return "" }
        let gb = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        if gb <= 2.0 { return "memoria baja: " + String(format: "%.1f", gb) + " GB" }
        let c = ProcessInfo.processInfo.activeProcessorCount
        if c <= 2 { return "procesador de " + String(c) + " núcleos" }
        if slow { return "se midió poca fluidez" }
        return ""
    }
    static var lite: Bool { return perf == "on" || (perf == "auto" && !whyLite.isEmpty) }

    // Enlace con WearVox y recorte de pantalla
    static var hubOn: Bool {
        get { return d.bool(forKey: "lv.hubOn") }
        set { d.set(newValue, forKey: "lv.hubOn") }
    }
    static var hubHost: String {
        get { return d.string(forKey: "lv.hubHost") ?? "" }
        set { d.set(newValue, forKey: "lv.hubHost") }
    }
    static var hubTok: String {
        get { return d.string(forKey: "lv.hubTok") ?? "" }
        set { d.set(newValue, forKey: "lv.hubTok") }
    }
    static var hubQt: String {
        get { return d.string(forKey: "lv.hubQt") ?? "" }
        set { d.set(newValue, forKey: "lv.hubQt") }
    }
    static var cutFit: Bool {
        get { return d.object(forKey: "lv.cfit") == nil ? true : d.bool(forKey: "lv.cfit") }
        set { d.set(newValue, forKey: "lv.cfit"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var cutBg: Bool {
        get { return d.object(forKey: "lv.cbg") == nil ? false : d.bool(forKey: "lv.cbg") }
        set { d.set(newValue, forKey: "lv.cbg"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var cutLight: Bool {
        get { return d.object(forKey: "lv.clight") == nil ? true : d.bool(forKey: "lv.clight") }
        set { d.set(newValue, forKey: "lv.clight"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var cutBeat: Bool {
        get { return d.object(forKey: "lv.cbeat") == nil ? true : d.bool(forKey: "lv.cbeat") }
        set { d.set(newValue, forKey: "lv.cbeat"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var cutSec: Bool {
        get { return d.object(forKey: "lv.csec") == nil ? true : d.bool(forKey: "lv.csec") }
        set { d.set(newValue, forKey: "lv.csec"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    /// Conteo ENTRA: 1 = un número por tiempo; 2 = uno cada dos tiempos (más lento).
    static var cdStep: Int {
        get { return d.object(forKey: "lv.cdstep") == nil ? 2 : d.integer(forKey: "lv.cdstep") }
        set { d.set(newValue, forKey: "lv.cdstep"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    /// Funciones experimentales (Deck) visibles en Ajustes.
    static var showExp: Bool {
        get { return d.bool(forKey: "lv.showexp") }
        set { d.set(newValue, forKey: "lv.showexp"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    /// Tamaño del halo en cámaras pequeñas (%), y ajuste manual de posición (pt).
    static var haloSz: Int {
        get { return d.object(forKey: "lv.halosz") == nil ? 55 : d.integer(forKey: "lv.halosz") }
        set { d.set(newValue, forKey: "lv.halosz"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var haloDx: Int {
        get { return d.integer(forKey: "lv.halodx") }
        set { d.set(newValue, forKey: "lv.halodx"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    static var haloDy: Int {
        get { return d.integer(forKey: "lv.halody") }
        set { d.set(newValue, forKey: "lv.halody"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }
    private static var ccCache: CutCfg?
    /// Forma, posición y aro del recorte (Ajustes › Recorte › Editar). Lo ya guardado como «pulso» sigue igual.
    static var cutCfg: CutCfg {
        get {
            if let c = ccCache { return c }
            var c = CutCfg()
            if let s = d.data(forKey: "lv.cutcfg"), let v = try? JSONDecoder().decode(CutCfg.self, from: s) { c = v } else { c.cmode = cutBeat ? 1 : 0 }
            ccCache = c
            return c
        }
        set {
            ccCache = newValue
            if let s = try? JSONEncoder().encode(newValue) { d.set(s, forKey: "lv.cutcfg") }
            NotificationCenter.default.post(name: .prefsChanged, object: nil)
        }
    }
    static var cutEntra: Bool {
        get { return d.object(forKey: "lv.centra") == nil ? true : d.bool(forKey: "lv.centra") }
        set { d.set(newValue, forKey: "lv.centra"); NotificationCenter.default.post(name: .prefsChanged, object: nil) }
    }

    // Clave de GetSongBPM y Deck
    static var gsb: String {
        get { return d.string(forKey: "lv.gsb") ?? "" }
        set { d.set(newValue.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }, forKey: "lv.gsb") }
    }
    static var deckHost: String {
        get { return d.string(forKey: "lv.deck") ?? "" }
        set { d.set(newValue, forKey: "lv.deck") }
    }
    static var deckPin: String {
        get { return d.string(forKey: "lv.pin") ?? "" }
        set { d.set(newValue, forKey: "lv.pin") }
    }

    // Respaldo
    static var lastExport: Double {
        get { return d.double(forKey: "lv.lastexp") }
        set { d.set(newValue, forKey: "lv.lastexp") }
    }
    static var snooze: Double {
        get { return d.double(forKey: "lv.snooze") }
        set { d.set(newValue, forKey: "lv.snooze") }
    }

    // Orden manual de canciones por carpeta
    static var manualOrder: [String: [Int]] {
        get { return (d.dictionary(forKey: "lv.ord") as? [String: [Int]]) ?? [:] }
        set { d.set(newValue, forKey: "lv.ord") }
    }
}

enum Color {
    static func hex(_ s: String) -> UIColor {
        var h = s.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        if h.count == 3 { h = h.map { String([$0, $0]) }.joined() }
        var n: UInt64 = 0
        Scanner(string: h).scanHexInt64(&n)
        if h.count != 6 { return Theme.acc }
        return UIColor(red: CGFloat((n >> 16) & 255) / 255, green: CGFloat((n >> 8) & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: 1)
    }
    static func toHex(_ c: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02x%02x%02x", Int(round(r * 255)), Int(round(g * 255)), Int(round(b * 255)))
    }
}
