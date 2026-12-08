import AppKit
import Foundation

/// Which NEAR AI app this bundle is (fork, Ron 2026-12-08).
///
/// One executable, three bundles. `make-suite-bundles.sh` copies the Gateway
/// bundle and writes `NearAIAppRole` into each copy's Info.plist; the entry
/// point reads it and starts that app's scenes. A bundle with no key is the
/// Gateway, so the upstream bundle is unchanged.
enum AppRole: String, CaseIterable, Sendable {
    /// Near AI Gateway: the Monitor, its menu-bar item and edge rail.
    case gateway
    /// NEAR AI Chat: the chat window alone.
    case chat
    /// NEAR AI Apps Manager: the list of NEAR AI apps, and its menu-bar item.
    case appsManager = "apps-manager"

    static let infoKey = "NearAIAppRole"

    /// This process's role, read once: it is fixed for the process.
    static let current: AppRole = {
        #if DEBUG
        // `swift run` has no bundle to carry the key.
        if let raw = ProcessInfo.processInfo.environment["NEAR_AI_APP_ROLE"],
           let role = AppRole(rawValue: raw)
        {
            return role
        }
        #endif
        let raw = Bundle.main.object(forInfoDictionaryKey: infoKey) as? String
        return raw.flatMap(AppRole.init(rawValue:)) ?? .gateway
    }()

    /// What follows the Gateway's bundle identifier in this role's.
    var identifierSuffix: String {
        switch self {
        case .gateway: ""
        case .chat: ".chat"
        case .appsManager: ".apps-manager"
        }
    }

    /// The bundle's file name without `.app`, as `make-suite-bundles.sh`
    /// writes it. Nil for the Gateway, whose name is its channel's.
    var bundleName: String? {
        switch self {
        case .gateway: nil
        case .chat: "NEAR AI Chat"
        case .appsManager: "NEAR AI Apps Manager"
        }
    }
}

/// The NEAR AI apps on this Mac: where each is, and opening it.
@MainActor
enum NearAISuite {
    /// The Gateway's bundle identifier, whichever app is asking.
    static var gatewayIdentifier: String? {
        guard let own = Bundle.main.bundleIdentifier else { return nil }
        let suffix = AppRole.current.identifierSuffix
        guard !suffix.isEmpty, own.hasSuffix(suffix) else { return own }
        return String(own.dropLast(suffix.count))
    }

    static func identifier(for role: AppRole) -> String? {
        gatewayIdentifier.map { $0 + role.identifierSuffix }
    }

    /// Where the app is, or nil when it is not installed. A bundle beside
    /// this one wins over Launch Services, so a set of development builds
    /// in one folder opens its own siblings and never an installed copy.
    static func location(of role: AppRole) -> URL? {
        if role == AppRole.current { return Bundle.main.bundleURL }
        guard let identifier = identifier(for: role) else { return nil }
        let folder = Bundle.main.bundleURL.deletingLastPathComponent()
        let siblings = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)) ?? []
        for url in siblings where url.pathExtension == "app" {
            if Bundle(url: url)?.bundleIdentifier == identifier { return url }
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)
    }

    static func isInstalled(_ role: AppRole) -> Bool {
        location(of: role) != nil
    }

    /// Opens the app, or brings it forward when it is running. Returns
    /// false when it is not installed.
    @discardableResult
    static func open(_ role: AppRole) -> Bool {
        if role == AppRole.current {
            NSApp.activate(ignoringOtherApps: true)
            OpenMonitor.request()
            return true
        }
        guard let url = location(of: role) else { return false }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        #if DEBUG
        // A development launch's switches (dry run, sample data, state
        // directory) follow into the app it opens, so a set of review
        // builds stays on one throwaway state.
        configuration.environment = ProcessInfo.processInfo.environment.filter {
            $0.key.hasPrefix("TC_") || $0.key.hasPrefix("TRACE_COMMONS_")
        }
        #endif
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        return true
    }
}
