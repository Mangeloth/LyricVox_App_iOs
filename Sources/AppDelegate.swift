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
