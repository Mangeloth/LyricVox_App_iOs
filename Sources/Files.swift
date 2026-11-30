import UIKit

/// Selector de Archivos de iOS: elegir dónde guardar un archivo y de dónde importarlo.
final class FilePicker: NSObject, UIDocumentPickerDelegate {
    static let shared = FilePicker()
    private var onPick: ((URL) -> Void)?
    private var tmp: URL?

    func save(name: String, data: Data, from vc: UIViewController, done: @escaping (Bool) -> Void) {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: u, options: .atomic) } catch { done(false); return }
        tmp = u
        onPick = { _ in done(true) }
        cancelDone = { done(false) }
        let p = UIDocumentPickerViewController(url: u, in: .exportToService)
        p.delegate = self
        vc.present(p, animated: true, completion: nil)
    }

    func open(from vc: UIViewController, picked: @escaping (URL) -> Void) {
        onPick = picked
        cancelDone = nil
        let p = UIDocumentPickerViewController(documentTypes: ["public.json", "public.text", "public.data", "public.item"], in: .import)
        p.delegate = self
        vc.present(p, animated: true, completion: nil)
    }

    private var cancelDone: (() -> Void)?

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let u = urls.first { onPick?(u) }
        cleanup()
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        cancelDone?()
        cleanup()
    }

    private func cleanup() {
        if let t = tmp { try? FileManager.default.removeItem(at: t) }
        tmp = nil; onPick = nil; cancelDone = nil
    }
}

extension UIViewController {
    func toast(_ title: String, _ msg: String? = nil) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
    }

    func ask(_ title: String, _ msg: String?, ok: String, destructive: Bool = false, _ go: @escaping () -> Void) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.addAction(UIAlertAction(title: ok, style: destructive ? .destructive : .default, handler: { _ in go() }))
        present(a, animated: true, completion: nil)
    }

    func askText(_ title: String, _ placeholder: String, initial: String = "", ok: String = "Aceptar", _ go: @escaping (String) -> Void) {
        let a = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        a.addTextField { tf in
            tf.placeholder = placeholder
            tf.text = initial
            tf.autocapitalizationType = .allCharacters
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.addAction(UIAlertAction(title: ok, style: .default, handler: { _ in
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { go(t) }
        }))
        present(a, animated: true, completion: nil)
    }

    /// Pide un texto tal cual (sin pasarlo a mayúsculas); `secure` oculta lo escrito (PIN, claves).
    func askRaw(_ title: String, _ message: String?, placeholder: String, initial: String = "", keyboard: UIKeyboardType = .default, _ go: @escaping (String) -> Void) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addTextField { tf in
            tf.placeholder = placeholder
            tf.text = initial
            tf.keyboardType = keyboard
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
        }
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel, handler: nil))
        a.addAction(UIAlertAction(title: "Guardar", style: .default, handler: { _ in go((a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespaces)) }))
        present(a, animated: true, completion: nil)
    }

    /// Importa un archivo elegido con el selector de Archivos.
    func importFromFiles() {
        FilePicker.shared.open(from: self) { [weak self] url in
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let d = try? Data(contentsOf: url) else { self?.toast("No se pudo leer el archivo"); return }
            do {
                let r = try Store.shared.importData(d)
                let st = Store.shared.applySettings(from: d)
                DispatchQueue.main.async { self?.toast("Importado", String(r.nuevas) + " canciones nuevas" + (r.completadas > 0 ? " · " + String(r.completadas) + " completadas" : "") + (r.setlists > 0 ? " · " + String(r.setlists) + " setlists" : "") + (st ? " · ajustes restaurados" : "")) }
            } catch {
                self?.toast("Ese archivo no es una biblioteca de LyricVox")
            }
        }
    }

    /// full = respaldo completo (incluye ajustes de letra, apariencia y orden manual).
    func exportToFiles(full: Bool = false) {
        let n = Date()
        let c = Calendar.current.dateComponents([.year, .month, .day], from: n)
        let name = String(format: (full ? "lyricvox-respaldo-%04d%02d%02d.json" : "lyricvox-%04d%02d%02d.json"), c.year ?? 0, c.month ?? 0, c.day ?? 0)
        FilePicker.shared.save(name: name, data: full ? Store.shared.exportFull() : Store.shared.exportData(), from: self) { [weak self] ok in
            if ok {
                Prefs.lastExport = Date().timeIntervalSince1970
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.toast("Archivo guardado") }
            }
        }
    }
}
