import AppKit
import Foundation
import ServiceManagement

@MainActor
enum LaunchAtLoginService {
    static var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    static var isEnabled: Bool {
        status == .enabled
    }

    static var statusText: String {
        switch status {
        case .enabled:
            return "已开启开机自启"
        case .requiresApproval:
            return "请在“系统设置 → 通用 → 登录项”中允许 DawnMac"
        case .notRegistered, .notFound:
            return "未开启"
        @unknown default:
            return "未知状态"
        }
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    static func openLoginItemsSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
