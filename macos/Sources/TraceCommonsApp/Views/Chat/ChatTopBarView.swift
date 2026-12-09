import AppKit
import SwiftUI
import TCDesign
import TCShellCore

/// Top toolbar of the Chat main pane: sidebar expand (when collapsed), 3-tier
/// model picker, clickable TEE / Privacy proof pill, Temporary toggle,
/// persistent Monitor launcher pill, and Split View tiling button.
struct ChatTopBarView: View {
    let showsSidebar: Bool
    let catalog: DaemonData.ChatModelCatalog?
    let selectedModelId: String?
    let activeModelName: String
    let activeTier: String
    let latestReply: DaemonData.ChatMessage?
    let isTemporary: Bool
    let canToggleTemporary: Bool
    let isStreaming: Bool
    let isReceiptOpen: Bool
    let decisionsOwed: Int?
    let isCoreLoading: Bool
    let onExpandSidebar: () -> Void
    let onSelectModel: (String) -> Void
    let onOpenModelPicker: () -> Void
    let onInspectReceipt: () -> Void
    let onToggleTemporary: () -> Void
    let onOpenMonitor: () -> Void
    let onSplitView: () -> Void
    /// The Chat app says nothing under its top bar when Temporary is on:
    /// the toggle's own state and tooltip carry it (Ron, 2026-12-08).
    private var showsTemporaryHint: Bool { isTemporary && AppRole.current != .chat }

    var body: some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s2) {
            HStack(spacing: GlassTokens.Space.s3) {
                // The Chat app's sit above the pane (`ChatWindowBar`).
                if !showsSidebar, AppRole.current != .chat {
                    Color.clear
                        .frame(width: GlassTokens.Space.windowControlsWidth, height: 1)
                        .accessibilityHidden(true)

                    GlassRoundButton(
                        ChatWords.expandSidebarAccessibility,
                        systemImage: "sidebar.left",
                        small: true,
                        action: onExpandSidebar)
                }

                // The Chat app's model picker is in the composer (Private Chat
                // reference).
                if AppRole.current != .chat {
                    ChatModelPickerView(
                        catalog: catalog,
                        selectedModelId: selectedModelId,
                        activeDisplayName: activeModelName,
                        activeTier: activeTier,
                        isDisabled: isStreaming,
                        onSelect: onSelectModel,
                        onOpen: onOpenModelPicker)
                }

                Spacer(minLength: GlassTokens.Space.s4)

                if let latestReply, latestReply.status == .complete {
                    // The seal leads the proof pill; it opens the checks,
                    // and the receipt from there (fork; Ron, 2026-12-08).
                    ChatProofPill(
                        proof: ChatProof(message: latestReply),
                        modelId: latestReply.receiptSummary?.modelId ?? latestReply.modelId ?? "",
                        isReceiptOpen: isReceiptOpen,
                        onInspectReceipt: onInspectReceipt)
                }

                if AppRole.current == .chat {
                    // The Chat app's toggle is a dashed chat bubble (Ron,
                    // 2026-12-08); the words are its name and tooltip.
                    GlassRoundButton(
                        ChatWords.temporaryToggleAccessibility,
                        icon: .temporaryChat,
                        isOn: isTemporary,
                        help: ChatWords.temporaryHint,
                        action: onToggleTemporary)
                        .disabled(!canToggleTemporary)
                } else {
                Button(action: onToggleTemporary) {
                    HStack(spacing: GlassTokens.Space.s2) {
                        Image(systemName: isTemporary ? "eye.slash.fill" : "eye.slash")
                            .glassGlyph(11, weight: .medium)
                            .accessibilityHidden(true)
                        Text(ChatWords.temporaryToggle)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(GlassButtonStyle(.glass, size: .inline, selected: isTemporary))
                .disabled(!canToggleTemporary)
                .accessibilityLabel(ChatWords.temporaryToggleAccessibility)
                .helpIfAny(ChatWords.temporaryHint)
                }

                // The Monitor pill and split view are the Gateway's (fork).
                if AppRole.current != .chat {
                Button(action: onOpenMonitor) {
                    HStack(spacing: GlassTokens.Space.s2) {
                        Text(ChatWords.openMonitor)
                            .lineLimit(1)
                        if isCoreLoading {
                            GlassBadge(count: nil, subtle: true)
                        } else if let count = decisionsOwed, count > 0 {
                            GlassBadge(count: count)
                        } else if decisionsOwed == nil {
                            GlassBadge(count: nil, subtle: true)
                        }
                    }
                }
                .buttonStyle(GlassButtonStyle(.glass, size: .inline))
                .accessibilityLabel(ChatWords.openMonitorAccessibility)

                GlassRoundButton(
                    ChatWords.splitViewAccessibility,
                    systemImage: "rectangle.split.2x1",
                    small: true,
                    action: onSplitView)
                }
            }
            .padding(.horizontal, GlassTokens.Space.s6)
            .padding(.top, GlassTokens.Space.s4)
            .padding(.bottom, showsTemporaryHint ? GlassTokens.Space.s1 : GlassTokens.Space.s4)

            if showsTemporaryHint {
                Text(ChatWords.temporaryHint)
                    .glassType(GlassTokens.TypeScale.caption)
                    .foregroundStyle(GlassColor.textTertiary)
                    .padding(.horizontal, GlassTokens.Space.s6)
                    .padding(.bottom, GlassTokens.Space.s3)
            }

            // The Chat app's top bar has no rule under it (fork; Ron,
            // 2026-12-08).
            if AppRole.current != .chat { GlassHairline(GlassTokens.Color.rule.color) }
        }
    }
}

/// The Chat app's bar across the window's top, the same in both views (Ron,
/// 2026-12-09): the sidebar button after the window's own buttons, and the
/// chat's title, on the window's backing with no containers. The button and
/// the bar's height never move; the title starts over the chat pane while
/// the sidebar is open, and after the button while it is hidden.
struct ChatWindowBar: View {
    let title: String
    let showsSidebar: Bool
    let onToggleSidebar: () -> Void

    /// From the window's top to the bar's controls, level with the window's
    /// buttons.
    static let top = GlassTokens.Space.s5 + GlassTokens.Space.s1
    /// From the window's top to the chat pane.
    static let height = top + GlassTokens.Size.control + GlassTokens.Space.s4

    private static let buttonLeading = GlassTokens.Space.windowControlsWidth + GlassTokens.Space.s4

    private var titleLeading: CGFloat {
        showsSidebar
            ? GlassTokens.Size.chatSidebarWidth + GlassTokens.Space.s6
            : Self.buttonLeading + GlassTokens.Size.control + GlassTokens.Space.s4
    }

    var body: some View {
        ZStack(alignment: .leading) {
            GlassRoundButton(
                showsSidebar ? ChatWords.collapseSidebarAccessibility : ChatWords.expandSidebarAccessibility,
                icon: .sidebar, small: true, action: onToggleSidebar)
                .padding(.leading, Self.buttonLeading)
            Text(verbatim: title)
                .glassType(GlassTokens.TypeScale.title.weight(.regular))
                .foregroundStyle(GlassColor.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, titleLeading)
        }
        .frame(height: GlassTokens.Size.control)
        .padding(.top, Self.top)
        .padding(.trailing, GlassTokens.Space.s8)
    }
}
