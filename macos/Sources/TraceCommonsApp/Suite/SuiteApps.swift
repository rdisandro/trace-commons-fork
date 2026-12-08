import AppKit
import SwiftUI
import TCDesign
import TCShellCore

// The two NEAR AI apps beside the Gateway (fork, Ron 2026-12-08): the Apps
// Manager and the standalone Chat. Each is this executable in its own
// bundle (`AppRole`), with its own scenes and menus, on the same core: the
// first of the three to start hosts it and the others attach
// (`DaemonStartup`).

enum SuiteWindowID {
    static let appsManager = "near-ai-apps-manager"
}

/// The launch work the Gateway's `Launcher` does, for an app that has no
/// Monitor: the window opener, the service start, and the stop at quit.
@MainActor
enum SuiteBootstrap {
    private static var started = false

    static func start(
        model: AppModel, navigation: MainWindowNavigation, appDelegate: AppDelegate,
        open: @escaping (MonitorDestination?) -> Void
    ) {
        guard !started else { return }
        started = true
        OpenMonitor.handler = { destination, activate in
            if activate { NSApp.activate(ignoringOtherApps: true) }
            open(destination)
        }
        appDelegate.model = model
        navigation.registerServiceStart { model.start() }
        navigation.activateServicesIfNeeded { model.start() }
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { model.shutdown() }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                model.refreshBalanceOnActivation()
                model.refreshCredentialOnActivation()
            }
        }
        // The Gateway's capture hook: pins one appearance for a review run.
        switch ProcessInfo.processInfo.environment["TRACE_COMMONS_APPEARANCE"] {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
    }
}

/// File > Open Apps Manager, in every NEAR AI app but the Apps Manager
/// itself. Drawn only while the Apps Manager is on this Mac.
struct OpenAppsManagerMenuItem: View {
    /// Read once: a menu is rebuilt often, and the answer is a disk read.
    @MainActor static let available = NearAISuite.isInstalled(.appsManager)

    var body: some View {
        if AppRole.current != .appsManager, Self.available {
            Button(AppsManagerWords.open) { NearAISuite.open(.appsManager) }
        }
    }
}

// MARK: - Apps Manager

struct AppsManagerShell: App {
    @State private var model = AppModel()
    @State private var navigation = MainWindowNavigation()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            AppsManagerMenuPanel()
                .environmentObject(model)
                .tint(GlassTokens.Color.purpleSoft.color)
                .focusEffectDisabled()
        } label: {
            AppsManagerMenuLabel(model: model, navigation: navigation, appDelegate: appDelegate)
        }
        .menuBarExtraStyle(.window)

        Window(AppsManagerWords.appName, id: SuiteWindowID.appsManager) {
            AppsManagerRoot()
                .environmentObject(model)
                .tint(GlassTokens.Color.purpleSoft.color)
                .focusEffectDisabled()
                .glassAnimationVisibility()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: AppsManagerView.defaultSize.width, height: AppsManagerView.defaultSize.height)
        .windowResizability(.contentMinSize)
        .commands { AppsManagerCommands() }

        AboutScene()
    }
}

/// The Apps Manager's window: the new first run until it has been finished
/// once, then the list of apps.
private struct AppsManagerRoot: View {
    @State private var firstRun = SuiteFirstRunGate.needed

    var body: some View {
        if firstRun {
            SuiteFirstRunView { firstRun = false }
        } else {
            AppsManagerView()
        }
    }
}

struct AppsManagerCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            OpenAppWindowButton(title: AppsManagerWords.shortName, id: SuiteWindowID.appsManager)
                .keyboardShortcut("0", modifiers: .command)
        }
        CommandGroup(replacing: .appInfo) {
            OpenAppWindowButton(title: MonitorWords.table?.aboutApp ?? "", id: WindowID.about)
        }
    }
}

private struct OpenAppWindowButton: View {
    let title: String
    let id: String
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(title) { openWindow(id: id) }
    }
}

/// The Apps Manager's menu-bar item: the N mark alone, and the launch work.
private struct AppsManagerMenuLabel: View {
    let model: AppModel
    let navigation: MainWindowNavigation
    let appDelegate: AppDelegate
    @Environment(\.openWindow) private var openWindow
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Image(nsImage: Self.mark(scale: displayScale))
            .accessibilityLabel(AppsManagerWords.appName)
            .task {
                SuiteBootstrap.start(model: model, navigation: navigation, appDelegate: appDelegate) { _ in
                    openWindow(id: SuiteWindowID.appsManager)
                }
            }
    }

    /// The Gateway strip's mark with no graph and no badge.
    static func mark(scale: CGFloat) -> NSImage {
        func render(_ scheme: ColorScheme) -> NSImage {
            let renderer = ImageRenderer(content: GlassMenuBarStrip(
                traces: [], privateAI: nil, condition: .live, badge: nil, graph: false)
                .environment(\.colorScheme, scheme))
            renderer.scale = scale
            return renderer.nsImage ?? NSImage()
        }
        return MenuBarItemImage.adaptive(dark: render(.dark), light: render(.light))
    }
}

/// The Apps Manager's menu-bar panel (concept canvas): the wordmark and
/// Quit, a card for each app with its action, then Open Apps Manager.
struct AppsManagerMenuPanel: View {
    @Environment(\.openWindow) private var openWindow
    @State private var installed = AppsManagerView.readInstalled()

    var body: some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s4) {
            HStack(spacing: GlassTokens.Space.s2) {
                GlassNearWordmark()
                    .frame(height: MenuBarGlassPanel.wordmarkHeight)
                    .padding(.leading, GlassTokens.Space.s4)
                Spacer(minLength: GlassTokens.Space.s4)
                GlassRoundButton(AppsManagerWords.quit, systemImage: "power") { NSApp.terminate(nil) }
            }
            if installed[.chat] == true {
                appRow(AppsManagerWords.chatName, line: AppsManagerWords.chatLine,
                       action: AppsManagerWords.actionOpen) { NearAISuite.open(.chat) }
            }
            if installed[.gateway] == true {
                appRow(AppsManagerWords.gatewayName, line: AppsManagerWords.gatewayMenuLine,
                       action: AppsManagerWords.actionOpen) { NearAISuite.open(.gateway) }
            } else if let download = AppsManagerEntry.gatewayDownload {
                appRow(AppsManagerWords.gatewayName, line: AppsManagerWords.gatewayMenuLine,
                       action: AppsManagerWords.actionInstall) { NSWorkspace.shared.open(download) }
            }
            GlassMenuItem(AppsManagerWords.open) {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: SuiteWindowID.appsManager)
            }
        }
        .padding(GlassTokens.Space.s5)
        .frame(width: MenuBarGlassPanel.width)
        .onAppear { installed = AppsManagerView.readInstalled() }
    }

    private func appRow(_ name: String, line: String, action: String, perform: @escaping () -> Void) -> some View {
        GlassCard(quiet: true) {
            HStack(spacing: GlassTokens.Space.s4) {
                VStack(alignment: .leading, spacing: GlassTokens.Space.s1) {
                    Text(name)
                        .glassType(GlassTokens.TypeScale.bodyStrong)
                        .foregroundStyle(GlassColor.textPrimary)
                    Text(line)
                        .glassType(GlassTokens.TypeScale.caption)
                        .foregroundStyle(GlassColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: GlassTokens.Space.s2)
                Button(action, action: perform)
                    .buttonStyle(GlassButtonStyle(.glass))
                    .accessibilityLabel("\(action) \(name)")
            }
        }
    }
}

// MARK: - Chat

struct NearAIChatShell: App {
    @State private var model = AppModel()
    @State private var compute = ComputeModel()
    @State private var navigation = MainWindowNavigation()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window(AppRole.chat.bundleName ?? ChatWords.windowTitle, id: WindowID.chat) {
            ChatWindowView(navigation: navigation)
                .environmentObject(model)
                // Under the hidden title bar, as the Monitor's panes are.
                .ignoresSafeArea(.container, edges: .top)
                .modifier(ChatAppLaunch(model: model, navigation: navigation, appDelegate: appDelegate))
                .tint(GlassTokens.Color.purpleSoft.color)
                .focusEffectDisabled()
                .glassAnimationVisibility()
                .windowBreadcrumb(.chat)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: GlassTokens.Size.chatWindowWidth, height: GlassTokens.Size.chatWindowHeight)
        .windowResizability(.contentMinSize)
        .commands { ChatAppCommands(navigation: navigation) }

        SettingsScene(model: model, compute: compute, navigation: navigation)

        AboutScene()
    }
}

/// The Chat app's launch work, on its one window: the window is the first
/// scene, so it is up at launch and this runs once.
private struct ChatAppLaunch: ViewModifier {
    let model: AppModel
    let navigation: MainWindowNavigation
    let appDelegate: AppDelegate
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.task {
            SuiteBootstrap.start(model: model, navigation: navigation, appDelegate: appDelegate) { destination in
                switch destination {
                case nil:
                    openWindow(id: WindowID.chat)
                case .chat(let threadId):
                    navigation.leaveChat(threadId: threadId)
                    openWindow(id: WindowID.chat)
                case .settings(let section):
                    navigation.requestSettings(at: section)
                    openWindow(id: WindowID.settings)
                default:
                    // A Gateway place: the Gateway, or the Apps Manager,
                    // where it can be installed.
                    if !NearAISuite.open(.gateway) { NearAISuite.open(.appsManager) }
                }
            }
        }
    }
}

struct ChatAppCommands: Commands {
    let navigation: MainWindowNavigation

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(ChatWords.newChat) {
                navigation.requestNewChat()
                OpenMonitor.request(.chat(threadId: nil))
            }
            .keyboardShortcut(KeyEquivalent(MonitorCommands.newChatKey), modifiers: .command)
            Divider()
            OpenAppsManagerMenuItem()
        }
        CommandGroup(replacing: .appInfo) {
            OpenAppWindowButton(title: MonitorWords.table?.aboutApp ?? "", id: WindowID.about)
        }
        CommandGroup(replacing: .appSettings) {
            ChatSettingsButton(navigation: navigation)
        }
    }
}

private struct ChatSettingsButton: View {
    let navigation: MainWindowNavigation
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(MonitorWords.table?.settings ?? "") {
            navigation.requestSettings()
            openWindow(id: WindowID.settings)
        }
        .keyboardShortcut(",", modifiers: .command)
    }
}
