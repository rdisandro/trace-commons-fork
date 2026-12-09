import AppKit
import SwiftUI
import TCDesign
import TCShellCore

/// Primary Near AI Gateway Chat window (Phase 1 of chat-main-experience).
///
/// Floating `.glassWindow()` layout: collapsible 256pt sidebar + `paneGap` +
/// main Chat `GlassPane` + 340pt trailing `AttestationReceiptDrawer` (inside
/// the window's frame in the Chat app, `ChatReceiptRoom`), with
/// `.glassModalHost()` and `.modifier(TermsHoldPresenter())`. In the Chat
/// app the sidebar has no gap and no pane of its own: it comes out from
/// under the chat pane (`ChatSidebarBacking`).
struct ChatWindowView: View {
    let navigation: MainWindowNavigation

    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("chat.showsSidebar") private var showsSidebar = true
    /// The Chat app's sidebar width, as its divider was last left.
    @AppStorage("chat.sidebarWidth") private var keptSidebarWidth = Double(GlassTokens.Size.chatSidebarWidth)
    /// The width while the divider is dragged; nil between drags.
    @State private var draggedSidebarWidth: CGFloat?
    @State private var store = ChatStore(client: nil)
    @State private var threadPendingDelete: DaemonData.ChatThreadSummary?
    @State private var threadPendingRename: DaemonData.ChatThreadSummary?
    @State private var renameDraft = ""
    @State private var receiptRoom = ChatReceiptRoom()
    @State private var closingReceipt: DaemonData.ChatReceipt?

    #if DEBUG
    /// Snapshot hook for deterministic capture renders (`DebugScreenshot`).
    struct Capture {
        let store: ChatStore
        let showsSidebar: Bool

        init(store: ChatStore, showsSidebar: Bool = true) {
            self.store = store
            self.showsSidebar = showsSidebar
        }
    }

    let capture: Capture?

    init(capture: Capture, navigation: MainWindowNavigation) {
        self.navigation = navigation
        self.capture = capture
        _showsSidebar = AppStorage(wrappedValue: capture.showsSidebar, "chat.showsSidebar")
        _store = State(initialValue: capture.store)
    }
    #endif

    init(navigation: MainWindowNavigation) {
        self.navigation = navigation
        #if DEBUG
        self.capture = nil
        #endif
    }

    private var isCoreLoading: Bool {
        model.startup == .starting || store.awaiting
    }

    private var isCoreUnavailable: Bool {
        if case .refused = model.startup { return true }
        return isCoreLoading || store.isCoreDown
    }

    private var coreDownBanner: TracesHealth.Banner? {
        guard store.isCoreDown else { return nil }
        if let down = TracesHealth.coreDownLine {
            return TracesHealth.Banner(title: down.title, detail: down.detail, tone: .outside)
        }
        if let fallback = MonitorWords.table?.requestFailed, !fallback.isEmpty {
            return TracesHealth.Banner(title: fallback, detail: nil, tone: .outside)
        }
        if let unknown = TracesHealth.unknownWord, !unknown.isEmpty {
            return TracesHealth.Banner(title: unknown, detail: nil, tone: .outside)
        }
        return nil
    }

    private var inspectedFallbackSummary: DaemonData.ChatReceiptSummary? {
        guard let messageId = store.inspectedReceiptMessageId else { return nil }
        return store.messages.first(where: { $0.id == messageId })?.receiptSummary
    }

    var body: some View {
        Group {
            if AppRole.current == .chat {
                GeometryReader { proxy in
                    let room = receiptRoom.room(at: proxy.size.width)
                    panes(receiptRoom: room)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .background {
                            ChatWindowBacking(
                                paneLeading: showsSidebar ? sidebarWidth : chatPaneInset,
                                paneTop: chatPaneTop, inset: chatPaneInset, receiptRoom: room)
                        }
                        .overlay(alignment: .topLeading) {
                            ChatWindowBar(
                                title: store.activeThread?.title ?? ChatWords.newChat,
                                showsSidebar: showsSidebar,
                                sidebarWidth: sidebarWidth,
                                onToggleSidebar: { toggleSidebar(!showsSidebar) })
                                // Clear of the receipt's own title.
                                .padding(.trailing, room)
                        }
                        .overlay(alignment: .topLeading) {
                            if showsSidebar { sidebarDivider }
                        }
                }
                .background(GlassWindowProbe { receiptRoom.attach($0) }.frame(width: 0, height: 0))
                .onChange(of: store.inspectedReceiptMessageId != nil) { _, open in
                    if open { closingReceipt = nil }
                    // A window's frame is never set inside SwiftUI's update.
                    GlassWindowFrame.onNextTurn { receiptRoom.set(open: open, reduceMotion: reduceMotion) }
                }
                // What the receipt goes on showing while it closes.
                .onChange(of: store.inspectedReceipt) { _, receipt in
                    if let receipt { closingReceipt = receipt }
                }
            } else {
                panes(receiptRoom: 0)
                    .animation(GlassMotion.standard(reduceMotion), value: store.inspectedReceiptMessageId != nil)
            }
        }
        // The Chat app's standalone buttons have no containers (Ron,
        // 2026-12-09).
        .environment(\.glassBareControls, AppRole.current == .chat)
        .frame(
            minWidth: receiptRoom.minimumWindowWidth,
            minHeight: GlassTokens.Size.chatWindowMinHeight)
        .glassWindow(compactBar: AppRole.current == .chat)
        .modifier(TermsHoldPresenter())
        .glassModal(isPresented: Binding(
            get: { AppRole.current == .chat && navigation.settingsRequest != nil },
            set: { if !$0 { navigation.settingsRequest = nil } })
        ) {
            ChatSettingsDialog(store: store, onClose: { navigation.settingsRequest = nil })
        }
        .glassModalHost()
        .environment(\.glassModalCloseLabel, MonitorWords.table?.close ?? "")
        .glassModal(item: $threadPendingDelete) { thread in
            GlassModal(
                title: ChatWords.deleteConfirmTitle,
                width: .narrow,
                actions: [
                    .cancel(ChatWords.deleteConfirmCancel) {
                        threadPendingDelete = nil
                    },
                    .destructive(ChatWords.deleteConfirmAction) {
                        let id = thread.id
                        threadPendingDelete = nil
                        Task { await store.deleteThread(id) }
                    },
                ],
                onCancel: { threadPendingDelete = nil }
            ) {
                Text(thread.temporary ? ChatWords.deleteConfirmTemporaryBody : ChatWords.deleteConfirmBody)
                    .glassType(GlassTokens.TypeScale.body)
                    .foregroundStyle(GlassColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .glassModal(item: $threadPendingRename) { thread in
            GlassModal(
                title: ChatWords.rename,
                width: .narrow,
                actions: [
                    .cancel(ChatWords.deleteConfirmCancel) {
                        threadPendingRename = nil
                    },
                    GlassModalAction(
                        ChatWords.rename,
                        isDefault: true,
                        isEnabled: !renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        let updatedTitle = renameDraft
                        threadPendingRename = nil
                        Task { await store.renameThread(thread, title: updatedTitle) }
                    },
                ],
                onCancel: { threadPendingRename = nil }
            ) {
                GlassTextField(
                    ChatWords.rename,
                    text: $renameDraft,
                    showsLabel: false)
            }
        }
        .onAppear { model.refreshAll() }
        .onDisappear { store.discardTemporaryChatOnClose() }
        .onChange(of: navigation.chatRequests, initial: true) { _, _ in
            consumePendingChatThread()
        }
        .onChange(of: navigation.newChatRequests) { _, _ in
            store.startNewChat()
        }
        .task(id: MonitorWindowView.Attachment(model)) {
            #if DEBUG
            if capture != nil { return }
            #endif
            let attachment = MonitorWindowView.Attachment(model)
            let client = MonitorWindowView.sampleClient() ?? model.daemonData
            store.attach(client, awaiting: attachment.awaiting)
            await store.run()
        }
    }

    /// The window's panes. `receiptRoom` is the Chat app's room for the
    /// receipt inside the window's frame (`ChatReceiptRoom`).
    private func panes(receiptRoom: CGFloat) -> some View {
        HStack(spacing: 0) {
            if showsSidebar {
                ChatSidebarView(
                    store: store,
                    width: sidebarWidth,
                    isCoreLoading: isCoreLoading,
                    onCollapse: { toggleSidebar(false) },
                    onSelectThread: { threadId in
                        Task { await store.openThread(threadId) }
                    },
                    onNewChat: { store.startNewChat() },
                    onRequestRename: { thread in
                        renameDraft = thread.title
                        threadPendingRename = thread
                    },
                    onRequestDelete: { thread in
                        threadPendingDelete = thread
                    },
                    onOpenMonitor: { destination in
                        OpenMonitor.request(destination)
                    },
                    onOpenSettings: openSettingsWindow)
                    // The Chat app's sidebar meets the chat pane and runs
                    // under it (Ron, 2026-12-08); the Gateway's floats
                    // beside it with the pane gap.
                    .padding(.trailing, AppRole.current == .chat ? 0 : GlassTokens.Space.paneGap)
                    .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
            }

            // Drawn after the sidebar, so it lies over the sidebar's backing.
            // In the Chat app the pane stands in from the window's edge
            // (Ron, 2026-12-08), and from its leading edge too when no
            // sidebar is beside it.
            mainChatPane
                .padding([.trailing, .bottom], chatPaneInset)
                .padding(.top, chatPaneTop)
                .padding(.leading, showsSidebar ? 0 : chatPaneInset)

            if AppRole.current == .chat {
                Color.clear
                    .frame(width: receiptRoom)
                    .overlay(alignment: .topLeading) {
                        if self.receiptRoom.isDrawn { receiptPanel }
                    }
            } else if store.inspectedReceiptMessageId != nil {
                receiptPanel
                    .padding(.leading, GlassTokens.Space.paneGap)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            }
        }
    }

    /// From the settings navigation's width to the receipt's. The Gateway's
    /// sidebar keeps its one width.
    private static let sidebarWidths = GlassTokens.Size.modalNavWidth...GlassTokens.Size.chatReceiptDrawerWidth

    private var sidebarWidth: CGFloat {
        guard AppRole.current == .chat else { return GlassTokens.Size.chatSidebarWidth }
        let width = draggedSidebarWidth ?? CGFloat(keptSidebarWidth)
        return min(Self.sidebarWidths.upperBound, max(Self.sidebarWidths.lowerBound, width))
    }

    /// Over the seam between the sidebar and the chat pane: drag it to set
    /// the sidebar's width (Ron, 2026-12-09).
    private var sidebarDivider: some View {
        GlassColumnDivider(
            width: Binding(get: { sidebarWidth }, set: { draggedSidebarWidth = $0 }),
            in: Self.sidebarWidths
        ) {
            keptSidebarWidth = Double(sidebarWidth)
            draggedSidebarWidth = nil
        }
        .frame(width: GlassTokens.Space.s4)
        .padding(.top, chatPaneTop)
        .padding(.bottom, chatPaneInset)
        .padding(.leading, sidebarWidth - GlassTokens.Space.s4 / 2)
    }

    private var receiptPanel: some View {
        AttestationReceiptDrawer(
            receipt: store.inspectedReceiptMessageId == nil ? closingReceipt : store.inspectedReceipt,
            fallbackSummary: inspectedFallbackSummary,
            isLoading: store.receiptLoading,
            onClose: { closeReceiptDrawer() },
            onOpenLedger: { OpenMonitor.request(.inference) })
    }

    // MARK: Main chat pane

    /// The chat pane's edge. In the Chat app (Ron, 2026-12-08) the pane is
    /// sunk into the surface the sidebar is part of: the sidebar stays flat
    /// up to the seam and the edge drops away into the pane, so the pane
    /// casts no shadow, only the sunken edge. The Gateway's is the plain
    /// pane edge.
    private var chatPaneEdge: [GlassShadow]? {
        AppRole.current == .chat ? GlassTokens.Shadow.chatPaneRidge : nil
    }

    /// How far the Chat app's pane stands in from the window's edge.
    private var chatPaneInset: CGFloat {
        AppRole.current == .chat ? GlassTokens.Space.s4 : 0
    }

    /// From the window's top to the chat pane. In the Chat app the window's
    /// buttons, the sidebar button and the title sit above the pane, with
    /// the sidebar open or hidden (Ron, 2026-12-09).
    private var chatPaneTop: CGFloat {
        AppRole.current == .chat ? ChatWindowBar.height : 0
    }

    private var mainChatPane: some View {
        GlassPane(padding: 0, edge: chatPaneEdge) {
            VStack(spacing: 0) {
                ChatTopBarView(
                    showsSidebar: showsSidebar,
                    catalog: store.catalog,
                    selectedModelId: store.activeModelId,
                    activeModelName: store.activeModelDisplayName,
                    activeTier: store.activeTier,
                    latestReply: store.latestAssistantMessage,
                    isTemporary: store.isTemporaryActive,
                    canToggleTemporary: store.canToggleTemporary,
                    isStreaming: store.isStreaming,
                    isReceiptOpen: store.inspectedReceiptMessageId != nil,
                    decisionsOwed: model.decisionsOwed,
                    isCoreLoading: isCoreLoading,
                    onExpandSidebar: { toggleSidebar(true) },
                    onSelectModel: { store.selectModel($0) },
                    onOpenModelPicker: { Task { await store.loadModels(cacheOnly: true) } },
                    onInspectReceipt: inspectTopBarReceipt,
                    onToggleTemporary: { store.setTemporaryChat(!store.isTemporaryActive) },
                    onOpenMonitor: { OpenMonitor.request(.home(.overview)) },
                    onSplitView: tileWithMonitor)

                statusBannerLayer

                Group {
                    if isCoreLoading && store.messages.isEmpty && store.activeThread == nil {
                        VStack {
                            Spacer(minLength: 0)
                            SettingsAwaiting()
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if store.messages.isEmpty && store.activeThread == nil {
                        ChatEmptyStateView(
                            activeModelName: store.activeModelDisplayName,
                            activeTier: store.activeTier,
                            isTemporary: store.isTemporaryActive,
                            disabled: isCoreUnavailable,
                            onSelectPrompt: { prompt in
                                Task { await store.send(promptOverride: prompt) }
                            },
                            onLaunchTool: launchTool)
                    } else {
                        ChatThreadView(
                            messages: store.messages,
                            isStreaming: store.isStreaming,
                            inspectedMessageId: store.inspectedReceiptMessageId,
                            onRegenerate: { messageId in
                                Task { await store.regenerate(messageId: messageId) }
                            },
                            onInspectReceipt: { messageId in
                                inspectReceipt(messageId)
                            })
                        .id(store.activeThread?.id)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                ChatComposerView(
                    store: store,
                    isDisabledByCore: isCoreUnavailable,
                    onLaunchTool: launchTool)
            }
            // A new chat in the Chat app glows from the base of the pane,
            // behind the composer (Private Chat reference; fork).
            .background(alignment: .bottom) {
                if AppRole.current == .chat, store.messages.isEmpty, store.activeThread == nil {
                    GlassComposerGlow()
                }
            }
        }
    }

    @ViewBuilder
    private var statusBannerLayer: some View {
        if case .refused(let sentence) = model.startup {
            StartupRefusedBanner(sentence: sentence)
                .padding(.horizontal, GlassTokens.Space.s8)
                .padding(.top, GlassTokens.Space.s4)
        } else if let banner = coreDownBanner {
            GlassHealthBanner(banner: banner)
                .padding(.horizontal, GlassTokens.Space.s8)
                .padding(.top, GlassTokens.Space.s4)
        }
    }

    // MARK: Actions

    private func toggleSidebar(_ show: Bool) {
        if reduceMotion {
            showsSidebar = show
        } else {
            withAnimation(GlassMotion.standard(reduceMotion)) {
                showsSidebar = show
            }
        }
    }

    private func inspectTopBarReceipt() {
        if store.inspectedReceiptMessageId != nil {
            closeReceiptDrawer()
            return
        }
        guard let latest = store.latestAssistantMessage else { return }
        inspectReceipt(latest.id)
    }

    private func inspectReceipt(_ messageId: String) {
        Task { await store.inspectReceipt(for: messageId) }
    }

    private func closeReceiptDrawer() {
        if reduceMotion {
            store.closeReceiptDrawer()
        } else {
            withAnimation(GlassMotion.standard(reduceMotion)) {
                store.closeReceiptDrawer()
            }
        }
    }

    private func launchTool(_ slug: String) {
        model.pendingManagedLaunch = slug
        OpenMonitor.request(.inference)
    }

    private func openSettingsWindow() {
        navigation.requestSettings(at: .privateAI)
        // The Chat app's Settings is the dialog over this window.
        if AppRole.current != .chat { openWindow(id: WindowID.settings) }
    }

    private func consumePendingChatThread() {
        guard let threadId = navigation.pendingChatThreadId, !threadId.isEmpty else { return }
        navigation.pendingChatThreadId = nil
        Task { await store.openThread(threadId) }
    }

    private func tileWithMonitor() {
        OpenMonitor.request(.home(.overview))
        GlassWindowFrame.onNextTurn {
            guard let screen = NSScreen.main?.visibleFrame else { return }
            let gap = GlassTokens.Space.paneGap
            let halfWidth = floor((screen.width - gap) / 2)
            let chatFrame = NSRect(x: screen.minX, y: screen.minY, width: halfWidth, height: screen.height)
            let monitorFrame = NSRect(x: screen.minX + halfWidth + gap, y: screen.minY, width: halfWidth, height: screen.height)
            for window in NSApp.windows {
                guard let id = window.identifier?.rawValue else { continue }
                if id == WindowID.chat || id.hasPrefix("\(WindowID.chat)-") {
                    window.setFrame(chatFrame, display: true)
                } else if id == WindowID.monitor || id.hasPrefix("\(WindowID.monitor)-") {
                    window.setFrame(monitorFrame, display: true)
                }
            }
        }
    }
}
