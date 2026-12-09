import AppKit
import SwiftUI
import TCDesign
import TCShellCore

/// The Apps Manager window (fork; Ron's concept canvas, rulings of
/// 2026-12-07): one window, the NEAR AI wordmark and the app's name over
/// one list of apps, each in its own card with its action
/// (`design/CONVENTIONS.md`). It has no side panel (Ron, 2026-12-09).
struct AppsManagerView: View {
    /// Which of the suite's apps are on this Mac, re-read whenever the
    /// window comes forward: an install happens outside this app.
    @State private var installed = AppsManagerView.readInstalled()

    /// The concept's window, 900 by 740. No token names this size yet.
    static let defaultSize = CGSize(width: 900, height: 740)
    /// The wordmark's height: the design system's logo size.
    static let wordmarkHeight: CGFloat = GlassTokens.Space.s10

    @MainActor
    static func readInstalled() -> [AppRole: Bool] {
        Dictionary(uniqueKeysWithValues: AppRole.allCases.map { ($0, NearAISuite.isInstalled($0)) })
    }

    var body: some View {
        // 12 on the sides, beside the compact bar's window buttons, so the
        // wordmark and the cards start under them; the header is the Chat
        // app's height (Ron, 2026-12-09). The list runs to the foot.
        GlassPane(insets: EdgeInsets(
            top: GlassTokens.Space.s5, leading: GlassTokens.Space.s6, bottom: 0, trailing: GlassTokens.Space.s6)
        ) {
            appList
        }
        .frame(
            minWidth: GlassTokens.Size.chatWindowMinWidth,
            minHeight: GlassTokens.Size.chatWindowMinHeight)
        // Under the hidden title bar, as the Monitor's panes are.
        .ignoresSafeArea(.container, edges: .top)
        .glassWindow(compactBar: true)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            installed = Self.readInstalled()
        }
    }

    // MARK: App list

    private var appList: some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s8) {
            VStack(alignment: .leading, spacing: GlassTokens.Space.s3) {
                GlassNearWordmark()
                    .frame(height: Self.wordmarkHeight)
                Text(AppsManagerWords.shortName)
                    .glassType(GlassTokens.TypeScale.label)
                    .foregroundStyle(GlassColor.textSecondary)
                    .accessibilityAddTraits(.isHeader)
            }
            // Clear of the window's close, minimise and zoom buttons.
            .padding(.top, GlassTokens.Space.windowControlsInset)

            ScrollView {
                VStack(alignment: .leading, spacing: GlassTokens.Space.cardGap) {
                    eyebrow(AppsManagerWords.onThisMac)
                    if installed[.chat] == true { chatCard }
                    menuBarCard
                    if installed[.gateway] == true { gatewayCard }

                    eyebrow(AppsManagerWords.moreApps)
                        .padding(.top, GlassTokens.Space.s4)
                    if installed[.gateway] != true { gatewayCard }
                    ForEach(AppsManagerEntry.partners) { entry in
                        partnerCard(entry)
                    }
                    Text(AppsManagerWords.footnote)
                        .glassType(GlassTokens.TypeScale.caption)
                        .foregroundStyle(GlassColor.textTertiary)
                }
                .padding(.bottom, GlassTokens.Space.s6)
            }
            .scrollIndicators(.never)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func eyebrow(_ title: String) -> some View {
        Text(title)
            .glassType(GlassTokens.TypeScale.eyebrow)
            .foregroundStyle(GlassColor.textTertiary)
            .accessibilityAddTraits(.isHeader)
    }

    private var chatCard: some View {
        GlassIconCard(
            systemImage: "bubble.left", title: AppsManagerWords.chatName,
            subtitle: [AppsManagerWords.chatLine],
            trailing: {
            actionButton(AppsManagerWords.actionOpen, name: AppsManagerWords.chatName) {
                NearAISuite.open(.chat)
            }
        })
    }

    private var menuBarCard: some View {
        GlassIconCard(
            systemImage: "menubar.rectangle", title: AppsManagerWords.menuBarName,
            subtitle: [AppsManagerWords.menuBarLine],
            // Nothing to switch here: it comes with the install.
            trailing: { GlassTag(AppsManagerWords.included) })
    }

    private var gatewayCard: some View {
        GlassIconCard(
            systemImage: "point.3.connected.trianglepath.dotted", title: AppsManagerWords.gatewayName,
            subtitle: [AppsManagerWords.gatewayLine],
            trailing: {
            if installed[.gateway] == true {
                actionButton(AppsManagerWords.actionOpen, name: AppsManagerWords.gatewayName) {
                    NearAISuite.open(.gateway)
                }
            } else if let download = AppsManagerEntry.gatewayDownload {
                actionButton(AppsManagerWords.actionInstall, name: AppsManagerWords.gatewayName) {
                    NSWorkspace.shared.open(download)
                }
            }
        })
    }

    private func partnerCard(_ entry: AppsManagerEntry) -> some View {
        GlassIconCard(
            systemImage: entry.systemImage, title: entry.name, subtitle: [entry.line],
            trailing: {
            HStack(spacing: GlassTokens.Space.s4) {
                if entry.partner { GlassTag(AppsManagerWords.partner) }
                switch entry.action {
                case .open(let url):
                    actionButton(AppsManagerWords.actionOpen, name: entry.name) { NSWorkspace.shared.open(url) }
                case .install(let url):
                    actionButton(AppsManagerWords.actionInstall, name: entry.name) { NSWorkspace.shared.open(url) }
                case nil:
                    GlassTag(AppsManagerWords.comingSoon)
                }
            }
        })
    }

    /// A card's action: a glass pill, never coloured (Install buttons are
    /// glass). Its accessibility name carries the app's name.
    private func actionButton(_ title: String, name: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GlassButtonStyle(.glass))
            .accessibilityLabel("\(title) \(name)")
    }
}
