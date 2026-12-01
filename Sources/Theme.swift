import UIKit

/// Identidad visual de LyricVox (misma de la app actual): negro, naranja #FF6400, Barlow Semi Condensed y Atkinson Hyperlegible.
enum Theme {
    static var acc: UIColor { return Color.hex(Prefs.look.acc) }
    /// Estilo activo: a = Escenario, b = Panel, c = Minimal.
    static var th: String { return Prefs.look.th }
    static var bg: UIColor {
        switch th { case "c": return UIColor.black; case "b": return UIColor(red: 17 / 255, green: 19 / 255, blue: 23 / 255, alpha: 1); default: return UIColor(red: 10 / 255, green: 10 / 255, blue: 10 / 255, alpha: 1) }
    }
    static var bg2: UIColor {
        switch th { case "c": return UIColor(white: 0, alpha: 0.92); case "b": return UIColor(red: 20 / 255, green: 22 / 255, blue: 26 / 255, alpha: 0.88); default: return UIColor(red: 17 / 255, green: 17 / 255, blue: 17 / 255, alpha: 0.8) }
    }
    static var cell: UIColor {
        switch th { case "c": return UIColor.clear; case "b": return UIColor(red: 20 / 255, green: 22 / 255, blue: 26 / 255, alpha: 0.78); default: return UIColor(red: 24 / 255, green: 24 / 255, blue: 24 / 255, alpha: 0.67) }
    }
    static var line: UIColor {
        switch th { case "c": return UIColor(red: 30 / 255, green: 30 / 255, blue: 30 / 255, alpha: 1); case "b": return UIColor(red: 58 / 255, green: 62 / 255, blue: 70 / 255, alpha: 1); default: return UIColor(red: 42 / 255, green: 42 / 255, blue: 42 / 255, alpha: 1) }
    }
    static let text = UIColor(red: 221.0 / 255.0, green: 221.0 / 255.0, blue: 221.0 / 255.0, alpha: 1)
    static let dim = UIColor(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0, alpha: 1)
    static let ok = UIColor(red: 34.0 / 255.0, green: 221.0 / 255.0, blue: 102.0 / 255.0, alpha: 1)
    static let danger = UIColor(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1)

    /// Títulos y etiquetas (Barlow Semi Condensed). Si la fuente no carga, usa la del sistema.
    static func title(_ size: CGFloat, _ weight: String = "SemiBold") -> UIFont {
        return UIFont(name: "BarlowSemiCondensed-" + weight, size: size) ?? UIFont.systemFont(ofSize: size, weight: .semibold)
    }
    /// Texto corrido (Atkinson Hyperlegible).
    static func body(_ size: CGFloat, bold: Bool = false) -> UIFont {
        return UIFont(name: bold ? "AtkinsonHyperlegible-Bold" : "AtkinsonHyperlegible-Regular", size: size)
            ?? UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }

    /// Vuelve a pintar barras con el estilo actual (se llama al cambiar de estilo o de acento).
    static func apply() {
        // Barras translúcidas: el fondo animado pasa por detrás de la barra superior (notch / isla / gota) y de la barra inferior,
        // y llega a los bordes de la pantalla. Al desplazar, la barra se vuelve un cristal oscuro.
        let nav = UINavigationBar.appearance()
        nav.barStyle = .black
        nav.isTranslucent = true
        nav.barTintColor = nil
        nav.tintColor = acc
        nav.titleTextAttributes = [.foregroundColor: UIColor.white, .font: title(19, "Bold")]
        let tab = UITabBar.appearance()
        tab.barStyle = .black
        tab.isTranslucent = true
        tab.barTintColor = nil
        tab.tintColor = acc
        tab.unselectedItemTintColor = dim
        // En iOS 26 o superior se deja el cristal propio del sistema (barra inferior flotante).
        let modern = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26
        if #available(iOS 13.0, *), !modern {
            let glass = UIBlurEffect(style: .dark)
            let na = UINavigationBarAppearance()
            na.configureWithTransparentBackground()
            na.backgroundEffect = glass
            na.backgroundColor = bg.withAlphaComponent(0.30)
            na.shadowColor = UIColor.clear
            na.titleTextAttributes = [.foregroundColor: UIColor.white, .font: title(19, "Bold")]
            nav.standardAppearance = na
            nav.compactAppearance = na
            let ne = UINavigationBarAppearance()
            ne.configureWithTransparentBackground()
            ne.shadowColor = UIColor.clear
            ne.titleTextAttributes = [.foregroundColor: UIColor.white, .font: title(19, "Bold")]
            nav.scrollEdgeAppearance = ne
            let ta = UITabBarAppearance()
            ta.configureWithTransparentBackground()
            ta.backgroundEffect = glass
            ta.backgroundColor = bg.withAlphaComponent(0.30)
            ta.shadowColor = UIColor.clear
            let f = title(11, "SemiBold")
            for it in [ta.stackedLayoutAppearance, ta.inlineLayoutAppearance, ta.compactInlineLayoutAppearance] {
                it.normal.iconColor = dim; it.selected.iconColor = acc
                it.normal.titleTextAttributes = [.foregroundColor: dim, .font: f]
                it.selected.titleTextAttributes = [.foregroundColor: acc, .font: f]
            }
            tab.standardAppearance = ta
            if #available(iOS 15.0, *) { tab.scrollEdgeAppearance = ta }
        }
        UITabBarItem.appearance().setTitleTextAttributes([.font: title(11, "SemiBold")], for: .normal)
        UIToolbar.appearance().barStyle = .black
        UIToolbar.appearance().barTintColor = bg2
        UIToolbar.appearance().tintColor = acc
        UISearchBar.appearance().barStyle = .black
        UISearchBar.appearance().tintColor = acc
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: body(16)], for: .normal)
    }

    static func styleTable(_ t: UITableView) {
        t.backgroundColor = UIColor.clear
        if !(t.backgroundView is ThemedBG) { t.backgroundView = ThemedBG() }
        t.separatorColor = th == "a" ? UIColor.clear : line
        t.separatorStyle = th == "a" ? .none : .singleLine
        t.tableFooterView = UIView()
        t.sectionIndexColor = acc
        t.sectionIndexBackgroundColor = UIColor.clear
        t.sectionIndexTrackingBackgroundColor = bg2
        t.keyboardDismissMode = .onDrag
    }

    static func styleCell(_ c: UITableViewCell) {
        c.backgroundColor = UIColor.clear
        c.textLabel?.textColor = text
        c.textLabel?.font = title(th == "c" ? 19 : 18, "SemiBold")
        c.detailTextLabel?.textColor = dim
        c.detailTextLabel?.font = body(13)
        // Escenario: tarjeta suave · Panel: recuadro de chasis con borde · Minimal: sin fondo
        let card = UIView()
        card.backgroundColor = cell
        switch th {
        case "a": card.layer.cornerRadius = 12
        case "b": card.layer.cornerRadius = 2; card.layer.borderWidth = 1; card.layer.borderColor = line.cgColor
        default: break
        }
        c.backgroundView = card
        let v = UIView()
        v.backgroundColor = UIColor(red: 40.0 / 255.0, green: 22.0 / 255.0, blue: 10.0 / 255.0, alpha: 1)
        if th == "a" { v.layer.cornerRadius = 12 }
        c.selectedBackgroundView = v
        c.tintColor = acc
        if th == "a" { c.layoutMargins = UIEdgeInsets(top: 3, left: 10, bottom: 3, right: 10) }
    }
}

/// Fondo animado compartido por las pantallas de lista y de ajustes (tenue y detrás de todo).
final class ThemedBG: UIView {
    private let bg = BackgroundView()
    private var link: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        addSubview(bg)
        bg.frame = bounds; bg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        refresh()
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    func refresh() {
        backgroundColor = Theme.bg
        bg.look = Prefs.look; bg.lite = Prefs.lite
        bg.dim = Theme.th == "b" ? 0.35 : (Theme.th == "c" ? 0.15 : 0.45)
    }
    private var lastKey = ""
    private func key() -> String { return Theme.th + Prefs.look.acc }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            NotificationCenter.default.addObserver(self, selector: #selector(prefsChanged), name: .prefsChanged, object: nil)
            start()
        } else {
            NotificationCenter.default.removeObserver(self)
            stop()
        }
    }
    @objc private func prefsChanged() { restyle() }

    private func restyle() {
        refresh()
        if key() != lastKey {
            lastKey = key()
            Theme.apply()
            var v: UIView? = superview
            while let x = v { if let t = x as? UITableView { Theme.styleTable(t); t.reloadData(); break }; v = x.superview }
        }
    }
    func start() {
        lastKey = key()
        refresh()
        guard link == nil else { return }
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }
    func stop() { link?.invalidate(); link = nil }
    @objc private func tick() { bg.tick() }
}

extension String {
    /// Minúsculas y sin acentos, para buscar y ordenar.
    var folded: String { return self.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es")) }
}
