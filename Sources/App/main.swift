import AppKit

// For trying the app out without waiting or touching real data:
// FARPOINT_DATA is another data folder, FARPOINT_SPEED makes time run faster. The names from before 0.13.0 work too.
let environment = ProcessInfo.processInfo.environment
let trial = environment["FARPOINT_DATA"] ?? environment["SMART_TIMER_DATA"]
let folder = trial.map { URL(fileURLWithPath: $0) } ?? realFolder()
// Fast time never writes to the real data.
let speed = trial == nil ? 1 : (environment["FARPOINT_SPEED"] ?? environment["SMART_TIMER_SPEED"]).flatMap(Double.init) ?? 1
let launch = Date()

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let model = AppModel(store: Store(folder: folder), places: Bundle.main.resourceURL!.appendingPathComponent("Places")) {
        speed == 1 ? Date() : launch + Date().timeIntervalSince(launch) * speed
    }
    let delegate = AppDelegate(model: model)
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}

/// The first time, statistics and settings come over from Smart Timer, the former name.
func realFolder() -> URL {
    let new = URL.applicationSupportDirectory.appendingPathComponent("Farpoint")
    let settings = UserDefaults.standard, done = "cameFromSmartTimer"
    if settings.bool(forKey: done) { return new }
    let folder = FormerName.bring(from: URL.applicationSupportDirectory.appendingPathComponent("Smart Timer"), to: new)
    guard folder == new else { return folder }
    for (key, value) in settings.persistentDomain(forName: "local.smarttimer.app") ?? [:] where settings.object(forKey: key) == nil {
        settings.set(value, forKey: key)
    }
    settings.set(true, forKey: done)
    return new
}
