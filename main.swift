import AppKit

// Entry point: tutta la logica è in HalleyAppDelegate*.swift.
let app = NSApplication.shared
let delegate = HalleyAppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
