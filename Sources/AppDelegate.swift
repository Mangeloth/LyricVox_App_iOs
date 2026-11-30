import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        Theme.apply()
        _ = Store.shared
        _ = DeckSync.shared
        Hub.shared.start()
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.backgroundColor = Theme.bg
        w.rootViewController = RootTabs()
        w.makeKeyAndVisible()
        window = w
        showIntro(on: w)
        return true
    }
}

private final class IntroView: UIView {
    var onTap: (() -> Void)?
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { onTap?() }
}

extension AppDelegate {
    /// Introducción al abrir la app, con los logos oficiales (LYRICVOX, pastilla APP y firma de Mike's Customs). Un toque la salta.
    func showIntro(on w: UIWindow) {
        var mode = Prefs.intro
        if mode == "auto" { mode = Prefs.lite ? "short" : "full" }
        if mode == "none" { return }
        if mode == "full" {   // animación completa
            let fx = IntroFx(frame: w.bounds)
            fx.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            w.addSubview(fx)
            return
        }
        let v = IntroView(frame: w.bounds)
        v.backgroundColor = UIColor.black
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let lw: CGFloat = min(270, w.bounds.width - 60)
        let logo = UIImageView(image: UIImage(named: "LogoLyricVox"))
        logo.contentMode = .scaleAspectFit
        logo.frame = CGRect(x: 0, y: 0, width: lw, height: lw * 720 / 4846 + 2)
        let pill = UILabel()
        pill.text = "APP"
        pill.font = Theme.title(14, "Bold")
        pill.textColor = UIColor.black
        pill.backgroundColor = Theme.acc
        pill.textAlignment = .center
        pill.layer.cornerRadius = 10
        pill.layer.masksToBounds = true
        pill.frame = CGRect(x: 0, y: 0, width: 54, height: 22)
        let sig = UIImageView(image: UIImage(named: "LogoMikes"))
        sig.contentMode = .scaleAspectFit
        sig.frame = CGRect(x: 0, y: 0, width: 150, height: 102)
        let cx = v.bounds.midX, cy = v.bounds.midY
        logo.center = CGPoint(x: cx, y: cy - 40)
        pill.center = CGPoint(x: cx, y: cy + 4)
        sig.center = CGPoint(x: cx, y: cy + 90)
        for x in [logo, pill, sig] { x.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]; v.addSubview(x); x.alpha = 0 }
        w.addSubview(v)
        var done = false
        let finish = { [weak v] in
            if done { return }; done = true
            UIView.animate(withDuration: 0.45, animations: { v?.alpha = 0 }, completion: { _ in v?.removeFromSuperview() })
        }
        v.onTap = finish
        UIView.animate(withDuration: 0.4, animations: { logo.alpha = 1 })
        UIView.animate(withDuration: 0.4, delay: 0.25, options: [], animations: { pill.alpha = 1 }, completion: nil)
        UIView.animate(withDuration: 0.4, delay: 0.45, options: [], animations: { sig.alpha = 1 }, completion: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: finish)
    }
}

final class RootTabs: UITabBarController {
    override var childForStatusBarHidden: UIViewController? { return selectedViewController }
    override var childForStatusBarStyle: UIViewController? { return selectedViewController }
    override var childForHomeIndicatorAutoHidden: UIViewController? { return selectedViewController }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.bg
        let stage = StageVC()
        stage.tabBarItem = UITabBarItem(title: "ESCENARIO", image: nil, tag: 0)
        let lib = UINavigationController(rootViewController: LibraryVC())
        lib.tabBarItem = UITabBarItem(title: "BIBLIOTECA", image: nil, tag: 1)
        let set = UINavigationController(rootViewController: SettingsVC())
        set.tabBarItem = UITabBarItem(title: "AJUSTES", image: nil, tag: 2)
        for n in [stage, lib, set] { n.tabBarItem.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -10) }
        viewControllers = [stage, lib, set]
        selectedIndex = 1
        NotificationCenter.default.addObserver(self, selector: #selector(linked), name: .hubLinked, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    /// Enlace logrado con WearVox: confirma y vuelve al escenario.
    @objc private func linked() {
        dismiss(animated: false, completion: nil)
        selectedIndex = 0
        let a = UIAlertController(title: "✓ ENLACE ESTABLECIDO", message: "LyricVox ya puede ser controlado desde WearVox.", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(a, animated: true, completion: nil)
    }
}
