import AppKit
import SwiftUI

@main
struct StudyBuddyFinderApp: App {
    init() {
        // `swift run` launches this as a bare executable, not an app bundle, so AppKit
        // defaults to an inactive/background activation policy and the window never
        // surfaces. Force it to behave like a normal foreground app.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
