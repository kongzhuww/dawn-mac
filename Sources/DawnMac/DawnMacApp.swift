import AppKit
import SwiftUI

@main
struct DawnMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: LauncherStore!
    private var panelController: PanelController!
    private var hotkeyManager: HotkeyManager!
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        store = LauncherStore()
        panelController = PanelController(store: store)
        hotkeyManager = HotkeyManager()

        store.onAfterLaunch = { [weak self] in
            self?.panelController.hide()
        }
        store.onHotkeyChanged = { [weak self] preset in
            self?.registerHotkey(preset)
        }

        setupStatusBar()
        registerHotkey(store.settings.hotkey)

        // Show immediately on first launch so the user sees the board right away
        panelController.show()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panelController.show()
        return true
    }

    private func registerHotkey(_ preset: HotkeyPreset) {
        hotkeyManager.register(preset: preset) { [weak self] in
            self?.panelController.toggle()
        }
    }

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "square.grid.2x2.fill", accessibilityDescription: "DawnMac")
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        self.statusItem = item
    }

    @objc private func handleStatusBarClick(_ sender: AnyObject?) {
        guard let event = NSApp.currentEvent else {
            panelController.toggle()
            return
        }
        if event.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "显示 / 隐藏面板 (\(store.settings.hotkey.displayName))", action: #selector(togglePanelAction), keyEquivalent: "")
            menu.addItem(withTitle: "重新扫描应用", action: #selector(rescanAction), keyEquivalent: "")
            menu.addItem(NSMenuItem.separator())
            menu.addItem(withTitle: "退出 DawnMac", action: #selector(quitAction), keyEquivalent: "q")
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            panelController.toggle()
        }
    }

    @objc private func togglePanelAction() {
        panelController.toggle()
    }

    @objc private func rescanAction() {
        store.rescanApps()
        panelController.show()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }
}
