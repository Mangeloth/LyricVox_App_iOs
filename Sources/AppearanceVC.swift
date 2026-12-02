import UIKit

enum Help {
    static let texts: [String: (String, String)] = [
        "guia": ("GUÍA RÁPIDA", "1. BIBLIOTECA: agrega tus canciones (pega la letra, importa un archivo o carga la de ejemplo).\n2. Mete las canciones en un setlist en el orden en que las vas a cantar.\n3. ESCENARIO: abre la canción y usa play/pausa. Las flechas suben o bajan una línea, y las de los lados cambian de canción.\n4. El botón Aa cambia el tamaño, el brillo y el modo de la letra.\n5. AJUSTES: colores, modo ligero y respaldo de tus canciones."),
        "letra": ("AJUSTES DE LETRA", "Modo: CONTINUO deja correr toda la letra con scroll; POR LÍNEA resalta la línea que toca cantar.\n\nTamaño y brillo: si la letra no se lee desde lejos, sube el tamaño y el brillo.\n\nSeguir la frase: la letra avanza sola con la canción.\n\nMetrónomo: un destello, un sonido o una vibración al ritmo (BPM) de la canción."),
        "apar": ("APARIENCIA", "Cambia el estilo, los colores y el fondo animado. Si el fondo te distrae, baja la intensidad o apágalo.\n\nAlto contraste deja el fondo negro y la letra en blanco: es lo mejor con luz fuerte de escenario."),
        "perf": ("RENDIMIENTO", "El modo ligero quita animaciones y brillos para que la app vaya fluida en equipos viejos y gaste menos batería. En AUTOMÁTICO se activa solo cuando hace falta.\n\nLa introducción es la animación del inicio; se aplica al reiniciar la app."),
        "envio": ("PASAR CANCIONES", "ENVIAR BIBLIOTECA manda tus letras y setlists a otro dispositivo con LyricVox. RESPALDO COMPLETO guarda además tus ajustes: úsalo como copia de seguridad.\n\nPara recibir, usa IMPORTAR y elige el archivo. Lo que ya tienes no se duplica."),
        "bpm": ("BPM Y TONALIDAD", "BPM es la velocidad de la canción y la tonalidad es su «nota base». La app los busca sola desde la pantalla de la canción. La clave gratuita solo hace falta para la tonalidad."),
        "deck": ("DECK (OPCIONAL)", "Solo si tienes una Deck. Escribe su dirección y el PIN de 6 números para que se mantengan sincronizadas. Si no tienes una, ignora esta parte: LyricVox funciona solo.")
    ]
}

extension UIViewController {
    func showHelp(_ k: String) {
        let h = Help.texts[k] ?? Help.texts["guia"]!
        let a = DAlert(title: h.0, message: h.1, preferredStyle: .alert)
        a.addAction(DAction(title: "ENTENDIDO", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
    }
}

/// Ajustes de letra, apariencia y rendimiento (los mismos de LyricVox App).
final class AppearanceVC: UITableViewController {
    private enum Kind {
        case segment([String], () -> Int, (Int) -> Void)
        case toggle(() -> Bool, (Bool) -> Void)
        case stepper(Int, Int, () -> Int, (Int) -> Void)
        case slider(Float, Float, () -> Float, (Float) -> Void)
        case choice([String], () -> Int, (Int) -> Void)
        case swatches
        case info(String)
        case action(() -> Void)
    }
    private struct Row { var title: String; var kind: Kind }
    private struct Sec { var title: String; var help: String?; var rows: [Row] }

    private var secs: [Sec] = []
    private let swatchHex = ["#ff6400", "#00d2ff", "#00dd66", "#ff2bd6", "#ffffff", "#ff2a2a"]
    private let swatchName = ["Fuego", "Cyan", "Verde", "Magenta", "Blanco", "Rojo"]

    /// stageOnly: la entrada «Aa» del Escenario solo muestra lo que afecta al Escenario.
    private let stageOnly: Bool
    init(stageOnly: Bool = false) { self.stageOnly = stageOnly; super.init(style: .grouped) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = stageOnly ? "ESCENARIO" : "LETRA Y APARIENCIA"
        Theme.styleTable(tableView)
        build()
    }

    private func vwSet(_ f: @escaping (inout ViewSettings) -> Void) {
        var v = Prefs.vw
        f(&v)
        Prefs.vw = v
    }

    private func lookSet(_ f: @escaping (inout Look) -> Void) {
        var l = Prefs.look
        f(&l)
        Prefs.look = l
    }

    private func build() {
        let modes = ["No", "Destello", "Sonido", "Destello + sonido", "Vibración"]
        secs = [
            Sec(title: "LETRA", help: "letra", rows: [
                Row(title: "Modo", kind: .segment(["POR LÍNEA", "CONTINUO"], { Prefs.vw.un }, { v in self.vwSet { $0.un = v } })),
                Row(title: "Tamaño", kind: .stepper(1, 6, { Prefs.vw.sz }, { v in self.vwSet { $0.sz = v } })),
                Row(title: "Alineación", kind: .segment(["Izq.", "Centro", "Der."], { Prefs.vw.al }, { v in self.vwSet { $0.al = v } })),
                Row(title: "Líneas antes de la actual", kind: .stepper(0, 3, { Prefs.vw.pv }, { v in self.vwSet { $0.pv = v } })),
                Row(title: "Auto-ajustar al ancho", kind: .toggle({ Prefs.vw.fit == 1 }, { v in self.vwSet { $0.fit = v ? 1 : 0 } })),
                Row(title: "Seguir la frase", kind: .toggle({ Prefs.vw.ph == 1 }, { v in self.vwSet { $0.ph = v ? 1 : 0 } })),
                Row(title: "Atenuar las otras líneas", kind: .toggle({ Prefs.vw.dim == 1 }, { v in self.vwSet { $0.dim = v ? 1 : 0 } }))
            ]),
            Sec(title: "PANTALLA", help: nil, rows: [
                Row(title: "Encabezado (título y secciones)", kind: .toggle({ Prefs.vw.hdr == 1 }, { v in self.vwSet { $0.hdr = v ? 1 : 0 } })),
                Row(title: "Pie (AUTO / siguiente)", kind: .toggle({ Prefs.vw.ftr == 1 }, { v in self.vwSet { $0.ftr = v ? 1 : 0 } })),
                Row(title: "Brillo", kind: .segment(["100%", "75%", "55%", "35%"], { Prefs.vw.br }, { v in self.vwSet { $0.br = v } }))
            ]),
            Sec(title: "METRÓNOMO", help: nil, rows: [
                Row(title: "Al ritmo de la canción", kind: .choice(modes, { Prefs.vw.mt }, { v in self.vwSet { $0.mt = v } }))
            ]),
            Sec(title: "APARIENCIA", help: "apar", rows: [
                Row(title: "Estilo", kind: .segment(["Escenario", "Panel", "Minimal"], { ["a", "b", "c"].firstIndex(of: Prefs.look.th) ?? 0 }, { v in self.lookSet { $0.th = ["a", "b", "c"][v] } })),
                Row(title: "Color de acento", kind: .swatches),
                Row(title: "Acento cambia solo", kind: .toggle({ Prefs.look.cyc == 1 }, { v in self.lookSet { $0.cyc = v ? 1 : 0 } })),
                Row(title: "Fondo animado", kind: .toggle({ Prefs.look.fx == 1 }, { v in self.lookSet { $0.fx = v ? 1 : 0 } })),
                Row(title: "Animación", kind: .choice(Anim.names, { Prefs.look.ani }, { v in self.lookSet { $0.ani = v } })),
                Row(title: "Paleta", kind: .choice(Anim.palNames, { Prefs.look.pal }, { v in self.lookSet { $0.pal = v } })),
                Row(title: "Intensidad del fondo", kind: .slider(0, 100, { Float(Prefs.look.inten) }, { v in self.lookSet { $0.inten = Int(v) } })),
                Row(title: "Pulso al ritmo (BPM)", kind: .toggle({ Prefs.look.bpm == 1 }, { v in self.lookSet { $0.bpm = v ? 1 : 0 } })),
                Row(title: "Alto contraste", kind: .toggle({ Prefs.highContrast }, { v in Prefs.highContrast = v; self.tableView.reloadData() }))
            ]),
            Sec(title: "RECORTE DE PANTALLA (NOTCH, ISLA)", help: nil, rows: [
                Row(title: "Integrar el encabezado con el recorte", kind: .toggle({ Prefs.cutFit }, { v in Prefs.cutFit = v })),
                Row(title: "Fondo animado nace del recorte", kind: .toggle({ Prefs.cutBg }, { v in Prefs.cutBg = v })),
                Row(title: "Luz que sale del recorte", kind: .toggle({ Prefs.cutLight }, { v in Prefs.cutLight = v })),
                Row(title: "Onda al cambiar de sección", kind: .toggle({ Prefs.cutSec }, { v in Prefs.cutSec = v })),
                Row(title: "Número «ENTRA» en el recorte", kind: .toggle({ Prefs.cutEntra }, { v in Prefs.cutEntra = v })),
                Row(title: "Ritmo del conteo ENTRA", kind: .segment(["Cada tiempo", "Cada 2"], { Prefs.cdStep == 1 ? 0 : 1 }, { v in Prefs.cdStep = v == 0 ? 1 : 2 })),
                Row(title: "Forma y aro actuales", kind: .info(CutCfg.names[Prefs.cutCfg.mode] + " · " + CutCfg.modes[Prefs.cutCfg.cmode])),
                Row(title: "Editar recorte…  (forma, posición, pulso y contador)", kind: .action({ [weak self] in self?.navigationController?.pushViewController(CutoutEditorVC(), animated: true) })),
                Row(title: "Solo con recorte arriba", kind: .info("Sin recorte físico el editor crea una zona virtual. En modo ligero queda solo la luz fija."))
            ]),
            Sec(title: "RENDIMIENTO", help: "perf", rows: [
                Row(title: "Modo ligero", kind: .choice(["Automático", "Siempre", "Nunca"], { ["auto", "on", "off"].firstIndex(of: Prefs.perf) ?? 0 }, { v in Prefs.perf = ["auto", "on", "off"][v]; self.tableView.reloadData() })),
                Row(title: "Introducción", kind: .choice(["Automática", "Completa", "Corta", "Sin introducción"], { ["auto", "full", "short", "none"].firstIndex(of: Prefs.intro) ?? 0 }, { v in Prefs.intro = ["auto", "full", "short", "none"][v] })),
                Row(title: "Mostrar FPS", kind: .toggle({ Prefs.showFPS }, { v in Prefs.showFPS = v })),
                Row(title: "Estado", kind: .info(Prefs.lite ? "Modo ligero activo" + (Prefs.whyLite.isEmpty ? "" : " (" + Prefs.whyLite + ")") : "Modo completo"))
            ])
        ]
        if stageOnly {
            // En el Escenario solo: letra, pantalla, metrónomo y recorte (sin apariencia global ni rendimiento)
            secs = secs.filter { ["LETRA", "PANTALLA", "METRÓNOMO"].contains($0.title) || $0.title.hasPrefix("RECORTE") }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        build()
        tableView.reloadData()
    }

    // MARK: tabla

    override func numberOfSections(in tableView: UITableView) -> Int { return secs.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return secs[section].rows.count }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let v = UIView()
        let l = UILabel()
        l.text = secs[section].title
        l.font = Theme.title(13, "SemiBold")
        l.textColor = Theme.dim
        l.frame = CGRect(x: 16, y: 14, width: 260, height: 20)
        v.addSubview(l)
        if let h = secs[section].help {
            let b = UIButton(type: .system)
            b.setTitle("?", for: .normal)
            b.titleLabel?.font = Theme.title(15, "Bold")
            b.tintColor = Theme.acc
            b.tag = section
            b.frame = CGRect(x: 276, y: 8, width: 32, height: 28)
            b.addTarget(self, action: #selector(helpTap(_:)), for: .touchUpInside)
            _ = h
            v.addSubview(b)
        }
        return v
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat { return 40 }

    @objc private func helpTap(_ b: UIButton) { if let h = secs[b.tag].help { showHelp(h) } }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = secs[indexPath.section].rows[indexPath.row]
        let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
        Theme.styleCell(c)
        c.textLabel?.text = row.title
        c.textLabel?.font = Theme.body(16)
        c.selectionStyle = .none
        let ip = indexPath
        switch row.kind {
        case .toggle(let get, let set):
            let s = UISwitch()
            s.isOn = get()
            s.onTintColor = Theme.acc
            s.addAction(.valueChanged) { set(s.isOn) }
            c.accessoryView = s
        case .stepper(let lo, let hi, let get, let set):
            let st = UIStepper()
            st.minimumValue = Double(lo); st.maximumValue = Double(hi); st.stepValue = 1
            st.value = Double(get())
            st.tintColor = Theme.acc
            c.detailTextLabel?.text = String(get())
            c.detailTextLabel?.textColor = Theme.acc
            st.addAction(.valueChanged) { set(Int(st.value)); c.detailTextLabel?.text = String(Int(st.value)) }
            c.accessoryView = st
        case .slider(let lo, let hi, let get, let set):
            let sl = UISlider(frame: CGRect(x: 0, y: 0, width: 150, height: 30))
            sl.minimumValue = lo; sl.maximumValue = hi
            sl.value = get()
            sl.tintColor = Theme.acc
            sl.addAction(.valueChanged) { set(sl.value) }
            c.accessoryView = sl
        case .segment(let items, let get, let set):
            let sc = UISegmentedControl(items: items)
            sc.selectedSegmentIndex = get()
            sc.tintColor = Theme.acc
            sc.addAction(.valueChanged) { set(sc.selectedSegmentIndex) }
            sc.frame = CGRect(x: 0, y: 0, width: min(240, CGFloat(items.count) * 70), height: 30)
            sc.setTitleTextAttributes([.font: Theme.title(12, "SemiBold")], for: .normal)
            c.accessoryView = sc
            if items.count > 2 { c.textLabel?.text = row.title }
        case .choice(let opts, let get, _):
            c.detailTextLabel?.text = opts[max(0, min(opts.count - 1, get()))]
            c.detailTextLabel?.textColor = Theme.acc
            c.accessoryType = .disclosureIndicator
            c.selectionStyle = .default
        case .swatches:
            let box = UIView(frame: CGRect(x: 0, y: 0, width: 230, height: 32))
            for (i, h) in swatchHex.enumerated() {
                let b = UIButton(type: .custom)
                b.frame = CGRect(x: CGFloat(i) * 33, y: 2, width: 28, height: 28)
                b.layer.cornerRadius = 14
                b.backgroundColor = Color.hex(h)
                b.layer.borderWidth = Prefs.look.acc.lowercased() == h ? 3 : 1
                b.layer.borderColor = (Prefs.look.acc.lowercased() == h ? UIColor.white : Theme.line).cgColor
                b.accessibilityLabel = swatchName[i]
                b.addAction { self.lookSet { $0.acc = h }; self.tableView.reloadRows(at: [ip], with: .none) }
                box.addSubview(b)
            }
            c.accessoryView = box
            c.textLabel?.text = "Acento"
        case .info(let t):
            c.detailTextLabel?.text = t
            c.detailTextLabel?.textColor = Theme.dim
        case .action:
            c.textLabel?.textColor = Theme.acc
            c.accessoryType = .disclosureIndicator
            c.selectionStyle = .default
        }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let row = secs[indexPath.section].rows[indexPath.row]
        if case .action(let go) = row.kind { go(); return }
        if case .choice(let opts, let get, let set) = row.kind {
            let a = DAlert(title: row.title, message: nil, preferredStyle: .actionSheet)
            for (i, o) in opts.enumerated() {
                a.addAction(DAction(title: (i == get() ? "✓ " : "") + o, style: .default, handler: { _ in
                    set(i)
                    self.tableView.reloadRows(at: [indexPath], with: .none)
                }))
            }
            a.addAction(DAction(title: "Cancelar", style: .cancel, handler: nil))
            if let p = a.popoverPresentationController, let cell = tableView.cellForRow(at: indexPath) {
                p.sourceView = cell; p.sourceRect = cell.bounds
            }
            present(a, animated: true, completion: nil)
        }
    }
}

// MARK: acciones de controles con cierres

private final class Action: NSObject {
    let f: () -> Void
    init(_ f: @escaping () -> Void) { self.f = f }
    @objc func fire() { f() }
}

private var actionKey = "lv.action"

extension UIControl {
    func addAction(_ ev: UIControl.Event = .touchUpInside, _ f: @escaping () -> Void) {
        let a = Action(f)
        objc_setAssociatedObject(self, &actionKey, a, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        addTarget(a, action: #selector(Action.fire), for: ev)
    }
}
