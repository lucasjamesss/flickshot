import AppKit
import ServiceManagement

// "Flickshot --open-at-login" switches the login item on from a script, then stops.
if CommandLine.arguments.contains("--open-at-login") {
    try? SMAppService.mainApp.register()
    let on = SMAppService.mainApp.status == .enabled
    print("Open at Login is \(on ? "on" : "off")")
    exit(on ? 0 : 1)
}

let app = NSApplication.shared
let delegate = MacApp()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
