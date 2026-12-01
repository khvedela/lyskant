// Lyskant — native menu bar control for RGB mousepads, with a light language for your apps.
import AppKit

let app = NSApplication.shared
let controller = AppController()
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()
