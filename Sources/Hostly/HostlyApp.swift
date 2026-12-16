import AppKit
import SwiftUI

@main
struct HostlyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Hostly", id: "main") {
            ContentView()
                .frame(minWidth: 520, minHeight: 360)
        }
        .defaultSize(width: 760, height: 560)
        .commands { HostlyCommands() }
    }
}

struct HostlyCommands: Commands {
    private var store: HostsStore { .shared }

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Hostly") {
                let credits = NSMutableAttributedString(
                    string: "The most unfrilled hosts file editor.\nNo frills were harmed in the making of this app.",
                    attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
                let centered = NSMutableParagraphStyle()
                centered.alignment = .center
                credits.addAttribute(.paragraphStyle, value: centered, range: NSRange(location: 0, length: credits.length))
                NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
            }
        }
        CommandGroup(after: .appSettings) {
            if store.helperInstalled {
                Button("Remove Touch ID Helper…") { Task { await store.removeHelper() } }
                    .disabled(store.isBusy)
            }
        }
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .saveItem) {
            Button("Save") { Task { await store.save() } }
                .keyboardShortcut("s")
                .disabled(!store.isDirty || store.isBusy)
            Button("Revert to Saved") { store.revert() }
                .disabled(!store.isDirty || store.isBusy)
            Divider()
            Button(store.isUnlocked ? "Lock" : "Unlock…") { store.toggleLock() }
                .keyboardShortcut("l")
                .disabled(store.isBusy)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Screenshots: --demo --dark
        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--demo") { NSApp.activate(ignoringOtherApps: true) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard HostsStore.shared.isDirty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Quit without saving?"
        alert.informativeText = "Your changes to the hosts file haven't been saved."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Quit Anyway")
        alert.buttons[1].hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
    }
}
