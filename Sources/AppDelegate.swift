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

extension AppDelegate {
    /// Introducción al abrir la app, con los logos oficiales (LYRICVOX, pastilla APP y firma de Mike's Customs). Un toque la salta.
    func showIntro(on w: UIWindow) {
        var mode = Prefs.intro
        if mode == "auto" { mode = Prefs.lite ? "short" : "full" }
        if mode == "none" { return }
        // Completa: torbellino → destello → nombre → firma. Corta: arranca en el destello y corre más rápido (misma coreografía, ~2.8 s).
        let full = mode == "full"
        let fx = IntroFx(frame: w.bounds, skip: full ? 0 : 1500, speed: full ? 1 : 1.9)
        fx.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        w.addSubview(fx)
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
