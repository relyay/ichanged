import UIKit
import Bridge

@main final class App: UIResponder, UIApplicationDelegate {
    override init() {
        // Limit the override to this process, including ANGLE's first frames.
        setenv("MTL_HUD_ENABLED", "0", 1)
        // Override mkxp's default portrait support for its separate SDL window.
        setenv("SDL_IOS_ORIENTATIONS", "LandscapeLeft LandscapeRight", 1)
        super.init()
    }

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Game", sessionRole: session.role)
        config.delegateClass = GameScene.self
        return config
    }
}

final class GameScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    let controls = Controls()
    static weak var current: GameScene?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        Self.current = self
        let window = UIWindow(windowScene: scene)
        self.window = window
        window.windowLevel = .normal + 2
        window.backgroundColor = .clear
        window.isOpaque = false
        window.rootViewController = controls
        window.makeKeyAndVisible()
        let source = Bundle.main.bundleURL.appendingPathComponent("Game")
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let game = try Storage.prepare(source: source, documents: URL.documentsDirectory)
                try Language.sync(game: game, preferences: Locale.preferredLanguages)
                DispatchQueue.main.async {
                    self.controls.game = game
                    // Enter SDL from a run loop timer. Its nested event loop
                    // needs the main dispatch queue free for rendering.
                    self.perform(#selector(self.start), with: nil, afterDelay: 0.1)
                }
            } catch {
                DispatchQueue.main.async { self.controls.status.text = error.localizedDescription }
            }
        }
    }

    @objc func start() {
        guard let game = controls.game else { return }
        guard let scene = window?.windowScene else { return }
        guard scene.activationState == .foregroundActive, scene.interfaceOrientation.isLandscape,
              controls.view.bounds.width > controls.view.bounds.height else {
            perform(#selector(start), with: nil, afterDelay: 0.1)
            return
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        mkxp_setLauncherIdentity("ChangedIOS", version ?? "")
        mkxp_setDebugLogPath(URL.documentsDirectory.appendingPathComponent("engine.log").path)
        mkxp_setSetting("rubyVersion", "31")
        mkxp_setSetting("syntaxTransform", "legacy")
        let preload = Bundle.main.bundleURL.appendingPathComponent("ChangedVX.rb")
        let config = ["preloadScript": [preload.path]]
        do {
            let data = try JSONEncoder().encode(config)
            mkxp_setConfigOverlayJSON(String(decoding: data, as: UTF8.self))
        } catch {
            controls.status.text = error.localizedDescription
            return
        }
        mkxp_setUserDataDirectory(game.path)
        mkxp_applyPerGameSettings(MKXP_VALIGN_CENTER, true)
        mkxp_resetSessionState()
        mkxp_setTouchMouseEnabled(false)
        mkxp_setNetworkEnabled(false)
        mkxp_setErrorMessageCallback({ message, _ in
            let text = message.map { String(cString: $0) } ?? "RGSS"
            DispatchQueue.main.async {
                guard let host = GameScene.current?.controls else { mkxp_signalErrorDismissed(); return }
                host.message(text)
            }
        }, nil)
        mkxp_setEngineTerminatedCallback({ _ in
            DispatchQueue.main.async { GameScene.current?.controls.finish() }
        }, nil)
        mkxp_setGamePath(game.path)
        controls.view.setNeedsLayout()
        controls.poll()
        _ = mkxp_run_app(1, CommandLine.unsafeArgv)
        controls.finish()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        controls.releaseKeys()
        if controls.running { mkxp_requestPause() }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        if controls.running {
            mkxp_requestResume()
            controls.refreshDisplay()
        }
    }
}
