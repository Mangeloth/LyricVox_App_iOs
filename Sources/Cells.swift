// Cells.swift — LyricVox iOS
// Fila de lista genérica, clase base ListScreen y drag-to-reorder.
// Equivalente a Cells.kt en la versión Android.

import UIKit
import ObjectiveC

// MARK: - cell() — constructor de fila

/// Fila genérica: título, subtítulo opcional, chevron, tap y long-press.
func cell(title: String, sub: String? = nil, selected: Bool = false,
          chevron: Bool = true, onClick: @escaping () -> Void,
          onLong: (() -> Void)? = nil) -> UIView {

    let r = UIView()
    r.backgroundColor = selected ? Theme.acc.withAlphaComponent(0.15) : Theme.cell

    let titleLabel = UILabel()
    titleLabel.text = title
    titleLabel.font = Theme.title(16)
    titleLabel.textColor = selected ? Theme.acc : Theme.text
    titleLabel.numberOfLines = 1

    let textStack: UIStackView
    if let sub = sub {
        let subLabel = UILabel()
        subLabel.text = sub
        subLabel.font = Theme.body(13)
        subLabel.textColor = Theme.dim
        subLabel.numberOfLines = 1
        textStack = UIStackView(arrangedSubviews: [titleLabel, subLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
    } else {
        textStack = UIStackView(arrangedSubviews: [titleLabel])
        textStack.axis = .vertical
    }
    textStack.translatesAutoresizingMaskIntoConstraints = false
    textStack.setContentHuggingPriority(.defaultLow, for: .horizontal)

    r.addSubview(textStack)
    NSLayoutConstraint.activate([
        textStack.leadingAnchor.constraint(equalTo: r.leadingAnchor, constant: 16),
        textStack.centerYAnchor.constraint(equalTo: r.centerYAnchor),
        textStack.trailingAnchor.constraint(lessThanOrEqualTo: r.trailingAnchor, constant: chevron ? -36 : -16)
    ])
    r.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true

    if chevron {
        let chev = UILabel()
        chev.text = "›"
        chev.font = UIFont.systemFont(ofSize: 20, weight: .light)
        chev.textColor = Theme.dim
        chev.translatesAutoresizingMaskIntoConstraints = false
        r.addSubview(chev)
        NSLayoutConstraint.activate([
            chev.trailingAnchor.constraint(equalTo: r.trailingAnchor, constant: -14),
            chev.centerYAnchor.constraint(equalTo: r.centerYAnchor)
        ])
    }

    let sep = UIView()
    sep.backgroundColor = Theme.line
    sep.translatesAutoresizingMaskIntoConstraints = false
    r.addSubview(sep)
    NSLayoutConstraint.activate([
        sep.leadingAnchor.constraint(equalTo: r.leadingAnchor, constant: 16),
        sep.trailingAnchor.constraint(equalTo: r.trailingAnchor),
        sep.bottomAnchor.constraint(equalTo: r.bottomAnchor),
        sep.heightAnchor.constraint(equalToConstant: 0.5)
    ])

    // tap
    let tap = UITapGestureRecognizer(target: CellTarget.shared, action: #selector(CellTarget.handleTap(_:)))
    r.addGestureRecognizer(tap)
    CellTarget.shared.register(view: r, tap: onClick, long: onLong)

    // long press
    if onLong != nil {
        let lp = UILongPressGestureRecognizer(target: CellTarget.shared, action: #selector(CellTarget.handleLong(_:)))
        lp.minimumPressDuration = 0.5
        r.addGestureRecognizer(lp)
    }

    return r
}

// Dispatch helper para los gestos (evita capturar self en las celdas)
private final class CellTarget: NSObject {
    static let shared = CellTarget()
    private var tapMap: [ObjectIdentifier: () -> Void] = [:]
    private var longMap: [ObjectIdentifier: () -> Void] = [:]

    func register(view: UIView, tap: @escaping () -> Void, long: (() -> Void)?) {
        let id = ObjectIdentifier(view)
        tapMap[id] = tap
        if let long = long { longMap[id] = long }
    }

    @objc func handleTap(_ g: UITapGestureRecognizer) {
        guard let v = g.view else { return }
        tapMap[ObjectIdentifier(v)]?()
    }

    @objc func handleLong(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, let v = g.view else { return }
        longMap[ObjectIdentifier(v)]?()
    }
}

// MARK: - ListScreen — pantalla de lista con auto-refresh

/// Clase base para pantallas de lista que se actualizan automáticamente
/// al detectar cambios en Store. Equivalente a ListScreen abstract en Android.
class ListScreen: UIViewController {

    let scroll = UIScrollView()
    let box = UIStackView()
    private var storeToken: NSObjectProtocol?
    private var savedOffset: CGFloat = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        setupScroll()
        fill()
        subscribeToStore()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
    }

    deinit {
        if let t = storeToken { NotificationCenter.default.removeObserver(t) }
    }

    // MARK: - Subclass API

    /// Reconstruye el contenido de la lista. Debe llamar a box para agregar filas.
    func fill() { }

    /// Vista fija encima de la lista (encabezado permanente).
    func header() -> UIView? { return nil }

    // MARK: - Refresh

    func refresh() {
        savedOffset = scroll.contentOffset.y
        box.arrangedSubviews.forEach { $0.removeFromSuperview() }
        fill()
        // Restaurar posición de scroll en el próximo ciclo de layout
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.scroll.contentOffset = CGPoint(x: 0, y: self.savedOffset)
        }
    }

    func empty(_ text: String) {
        let label = UILabel()
        label.text = text
        label.font = Theme.body(16)
        label.textColor = Theme.dim
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        box.addArrangedSubview(label)

        // Centrar verticalmente aproximando con padding
        let spacer = UIView()
        spacer.heightAnchor.constraint(equalToConstant: 80).isActive = true
        box.insertArrangedSubview(spacer, at: 0)
    }

    // MARK: - Layout

    private func setupScroll() {
        let outerStack = UIStackView()
        outerStack.axis = .vertical
        outerStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(outerStack)
        NSLayoutConstraint.activate([
            outerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            outerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            outerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            outerStack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        if let hdr = header() {
            outerStack.addArrangedSubview(hdr)
        }

        scroll.alwaysBounceVertical = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        outerStack.addArrangedSubview(scroll)

        box.axis = .vertical
        box.spacing = 0
        box.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(box)
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: scroll.topAnchor),
            box.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            box.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            box.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -40),
            box.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])
    }

    private func subscribeToStore() {
        storeToken = NotificationCenter.default.addObserver(
            forName: .storeDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in self?.refresh() }
    }
}

// MARK: - dragHandle() — drag-to-reorder

/// Manija de arrastre para reordenar ítems en un UIScrollView.
/// Devuelve una UIView con icono ≡ que al arrastrarse mueve las filas.
func dragHandle(scroll: UIScrollView, count: Int, idx: Int,
                rowAt: @escaping (Int) -> UIView,
                onMove: @escaping (Int, Int) -> Void) -> UIView {

    let handle = UILabel()
    handle.text = "≡"
    handle.font = UIFont.systemFont(ofSize: 20, weight: .regular)
    handle.textColor = Theme.dim
    handle.textAlignment = .center
    handle.isUserInteractionEnabled = true
    handle.frame = CGRect(x: 0, y: 0, width: 44, height: 44)

    let state = DragState(scroll: scroll, count: count, startIdx: idx, rowAt: rowAt, onMove: onMove)
    let pan = UIPanGestureRecognizer(target: state, action: #selector(DragState.onPan(_:)))
    handle.addGestureRecognizer(pan)
    // Retener state con associated object
    objc_setAssociatedObject(handle, &DragState.key, state, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)

    return handle
}

private final class DragState: NSObject {
    static var key = "drag"
    weak var scroll: UIScrollView?
    let count: Int
    var startIdx: Int
    var currentIdx: Int
    let rowAt: (Int) -> UIView
    let onMove: (Int, Int) -> Void
    var snapshot: UIView?
    var originalY: CGFloat = 0
    var rowHeight: CGFloat = 52

    init(scroll: UIScrollView, count: Int, startIdx: Int,
         rowAt: @escaping (Int) -> UIView, onMove: @escaping (Int, Int) -> Void) {
        self.scroll = scroll
        self.count = count
        self.startIdx = startIdx
        self.currentIdx = startIdx
        self.rowAt = rowAt
        self.onMove = onMove
    }

    @objc func onPan(_ g: UIPanGestureRecognizer) {
        guard let scroll = scroll, let stack = scroll.subviews.first as? UIStackView ?? scroll.subviews.compactMap({ $0 as? UIStackView }).first else { return }
        let loc = g.location(in: scroll)

        switch g.state {
        case .began:
            if let row = stack.arrangedSubviews[safe: startIdx] {
                rowHeight = row.frame.height
                originalY = row.frame.midY
                // Crear snapshot visual
                let snap = rowAt(startIdx)
                snap.alpha = 0.85
                snap.frame = row.frame
                scroll.addSubview(snap)
                snapshot = snap
                row.alpha = 0.3
            }
        case .changed:
            if let snap = snapshot {
                let newY = originalY + g.translation(in: scroll).y
                snap.center = CGPoint(x: snap.center.x, y: newY)
                // Calcular nuevo índice
                let newIdx = max(0, min(count - 1, Int(newY / rowHeight)))
                if newIdx != currentIdx {
                    onMove(currentIdx, newIdx)
                    currentIdx = newIdx
                }
            }
        case .ended, .cancelled:
            snapshot?.removeFromSuperview()
            snapshot = nil
            if let row = stack.arrangedSubviews[safe: currentIdx] {
                row.alpha = 1
            }
        default: break
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Notificación de cambio de Store

extension Notification.Name {
    static let storeDidChange = Notification.Name("LyricVoxStoreDidChange")
}
