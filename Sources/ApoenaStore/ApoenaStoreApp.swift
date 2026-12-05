import AppKit
import SwiftUI

@main
struct ApoenaStoreApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = StoreModel()

    var body: some Scene {
        Window("Apoena Store", id: "main") {
            RootView()
                .environment(model)
                .onAppear { model.start() }
        }
        .defaultSize(width: 880, height: 640)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // A bare binary (swift run) is not a bundle; make it a regular app with a Dock icon.
        NSApp.setActivationPolicy(.regular)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
