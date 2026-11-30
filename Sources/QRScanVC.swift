import UIKit
import AVFoundation

/// Lector de QR (cámara) para enlazar con WearVox. Devuelve el texto leído y se cierra.
final class QRScanVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    private let session = AVCaptureSession()
    private var preview: AVCaptureVideoPreviewLayer?
    private let hint = UILabel()
    private var done = false
    var onCode: ((String) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black
        title = "QR DE WEARVOX"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Cancelar", style: .plain, target: self, action: #selector(cancel))
        hint.text = "Apunta al QR de WearVox"
        hint.textColor = UIColor.white
        hint.textAlignment = .center
        hint.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        hint.numberOfLines = 0
        view.addSubview(hint)
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async { if ok { self.setup() } else { self.hint.text = "No hay permiso de cámara.\nActívalo en Ajustes › LyricVox › Cámara." } }
        }
    }

    private func setup() {
        guard let dev = AVCaptureDevice.default(for: .video), let inp = try? AVCaptureDeviceInput(device: dev), session.canAddInput(inp) else {
            hint.text = "No se pudo abrir la cámara."; return
        }
        session.addInput(inp)
        let out = AVCaptureMetadataOutput()
        guard session.canAddOutput(out) else { return }
        session.addOutput(out)
        out.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        out.metadataObjectTypes = [.qr]
        let p = AVCaptureVideoPreviewLayer(session: session)
        p.videoGravity = .resizeAspectFill
        p.frame = view.bounds
        view.layer.insertSublayer(p, at: 0)
        preview = p
        DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
        let ins = view.safeAreaInsets
        hint.frame = CGRect(x: 16, y: view.bounds.height - ins.bottom - 90, width: view.bounds.width - 32, height: 60)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    @objc private func cancel() { dismiss(animated: true, completion: nil) }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !done, let o = metadataObjects.first as? AVMetadataMachineReadableCodeObject, let s = o.stringValue else { return }
        done = true
        session.stopRunning()
        dismiss(animated: true) { self.onCode?(s) }
    }
}
