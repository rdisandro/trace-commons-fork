import Foundation
import TCShellCore
extension AppModel {
    func refreshFeatureFlags() {
        guard let client = featureFlagClient else { featureFlags = nil; return }
        featureFlagReadGeneration &+= 1
        let requestGeneration = featureFlagReadGeneration
        Task.detached(priority: .utility) {
            let read = Result { try client.featureFlagsSnapshot() }
            let snapshot = try? read.get()
            switch read {
            case .success(let s): FeatureBreadcrumb.flagsRead(claudeDesktop: s.isEnabled("claude_desktop_private_ai"), source: s.source.rawValue)
            case .failure(let error): FeatureBreadcrumb.flagsFailed(error)
            }
            await MainActor.run {
                guard self.featureFlagClient === client, self.featureFlagReadGeneration == requestGeneration else { return }
                // A failed read settles too: the launch then keeps the
                // Monitor, the flag-off default.
                defer { self.featureFlagsSettled = true }
                guard let snapshot else { self.featureFlags = nil; return }
                if let old = self.featureFlags, !old.acceptsSuccessor(snapshot) { return }
                self.featureFlags = snapshot
            }
        }
    }
    func refreshFeatureFlagsAfterWake() {
        guard let client = featureFlagClient else { return }
        Task.detached(priority: .utility) { try? client.requestFeatureFlagsRefresh() }
        refreshFeatureFlags()
    }
    func featureIsEnabled(_ id: String) -> Bool { featureFlags?.isEnabled(id) ?? false }

    /// Whether the Gateway has a chat window of its own, with its menu items
    /// and its place in the rail. Never, in this fork (Ron, 2026-12-09): Chat
    /// is an app of its own. Upstream reads `chat_main_experience` here; the
    /// flag is ignored, so neither a remote rollout nor a local override
    /// brings the window back. Every upstream branch on this stays in place,
    /// off, so the daily upstream merge stays small.
    var chatMainExperienceEnabled: Bool { false }

    /// The launch's answer to "is Chat primary": nil while a running daemon's
    /// flags have not settled (the launch waits), false whenever no running
    /// daemon can answer (the Monitor, the flag-off default).
    var launchChatPrimary: Bool? {
        guard startup == .running else { return false }
        return featureFlagsSettled ? chatMainExperienceEnabled : nil
    }

    /// Settles the flags for the launch after `LaunchRouting.coreAnswerDeadline`
    /// if no read has answered by then, so a slow read never holds a window.
    func armFeatureFlagSettleDeadline() {
        featureFlagsSettled = false
        featureFlagSettleDeadline?.cancel()
        let client = featureFlagClient
        featureFlagSettleDeadline = Task { @MainActor [weak self] in
            try? await Task.sleep(for: LaunchRouting.coreAnswerDeadline)
            guard !Task.isCancelled, let self, self.featureFlagClient === client else { return }
            self.featureFlagsSettled = true
        }
    }
}
