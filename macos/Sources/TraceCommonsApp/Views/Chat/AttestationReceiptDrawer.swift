import AppKit
import SwiftUI
import TCBridge
import TCDesign
import TCShellCore

/// Trailing 340pt panel inspecting a single turn's TDX attestation
/// receipt (or gateway-only proof for Incognito models).
///
/// Never shows TDX quote or MRTD rows unless `proof == .verified` (`verifiedQuoteSha256`
/// / `verifiedMrtd`). Escape closes via `.onExitCommand`.
struct AttestationReceiptDrawer: View {
    let receipt: DaemonData.ChatReceipt?
    let fallbackSummary: DaemonData.ChatReceiptSummary?
    let isLoading: Bool
    let onClose: () -> Void
    let onOpenLedger: () -> Void

    /// In the Chat app the receipt is inside the window's frame (Ron,
    /// 2026-12-09); in the Gateway it is a floating pane.
    private let inWindowFrame = AppRole.current == .chat

    private static let insightsCopy = TCInsights.copy() ?? [:]

    var body: some View {
        Group {
            if inWindowFrame {
                // The title and close button in the window's bar, as the
                // chat's title is, over the receipt's own inset pane.
                VStack(spacing: 0) {
                    header
                        .frame(height: GlassTokens.Size.control)
                        .padding(.top, ChatWindowBar.top)
                        .padding(.leading, GlassTokens.Space.s6)
                        .padding(.trailing, GlassTokens.Space.s4)
                        .frame(height: ChatWindowBar.height, alignment: .top)
                    GlassPane(insets: GlassPaneInsets.inspector, edge: GlassTokens.Shadow.chatPaneRidge) {
                        content
                    }
                    .padding(.bottom, GlassTokens.Space.s4)
                }
            } else {
                GlassPane(insets: GlassPaneInsets.inspector) {
                    VStack(alignment: .leading, spacing: GlassTokens.Space.s5) {
                        header
                        GlassHairline(GlassTokens.Color.rule.color)
                        content
                    }
                }
            }
        }
        .frame(width: GlassTokens.Size.chatReceiptDrawerWidth)
        .onExitCommand(perform: onClose)
    }

    private var header: some View {
        HStack(spacing: GlassTokens.Space.s3) {
            Text(ChatWords.receiptTitle)
                .glassType(inWindowFrame ? GlassTokens.TypeScale.title.weight(.regular) : GlassTokens.TypeScale.title)
                .foregroundStyle(inWindowFrame ? GlassColor.textSecondary : GlassColor.textPrimary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: GlassTokens.Space.s2)
            GlassRoundButton(
                ChatWords.receiptCloseAccessibility,
                systemImage: "xmark",
                small: true,
                action: onClose)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s5) {
            if isLoading {
                VStack {
                    Spacer(minLength: GlassTokens.Space.s8)
                    SettingsAwaiting()
                    Spacer(minLength: GlassTokens.Space.s8)
                }
                .frame(maxWidth: .infinity)
            } else if let receipt {
                ScrollView {
                    VStack(alignment: .leading, spacing: GlassTokens.Space.s5) {
                        receiptHeader(
                            proof: receipt.proofLabel,
                            tier: receipt.tier,
                            isVerifiedTEE: receipt.isVerifiedTEE)

                        fieldRow(label: ChatWords.receiptFieldStatus, value: InferenceWords.proof(receipt.proofLabel))
                        fieldRow(label: ChatWords.receiptFieldModel, value: receipt.modelId, mono: true)
                        fieldRow(label: ChatWords.receiptFieldTier, value: ChatWords.tierBadge(for: receipt.tier))

                        if let quote = receipt.verifiedQuoteSha256, !quote.isEmpty {
                            CopyableHashRow(
                                label: ChatWords.receiptFieldQuoteHash,
                                value: quote,
                                copyAccessibility: ChatWords.receiptCopyQuoteAccessibility)
                        }
                        if let mrtd = receipt.verifiedMrtd, !mrtd.isEmpty {
                            CopyableHashRow(
                                label: ChatWords.receiptFieldMrtd,
                                value: mrtd,
                                copyAccessibility: ChatWords.receiptCopyMrtdAccessibility)
                        }
                        if let reqHash = receipt.requestSha256, !reqHash.isEmpty {
                            CopyableHashRow(
                                label: ChatWords.receiptFieldPromptHash,
                                value: reqHash,
                                copyAccessibility: ChatWords.receiptCopyPromptHashAccessibility)
                        }
                        if let resHash = receipt.responseSha256, !resHash.isEmpty {
                            CopyableHashRow(
                                label: ChatWords.receiptFieldResponseHash,
                                value: resHash,
                                copyAccessibility: ChatWords.receiptCopyResponseHashAccessibility)
                        }

                        fieldRow(
                            label: ChatWords.receiptFieldUsage,
                            value: usageLine(
                                inputTokens: receipt.inputTokens,
                                outputTokens: receipt.outputTokens,
                                pricedMicros: receipt.pricedMicros),
                            mono: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.never)
            } else if let summary = fallbackSummary {
                ScrollView {
                    VStack(alignment: .leading, spacing: GlassTokens.Space.s5) {
                        receiptHeader(
                            proof: summary.proofLabel,
                            tier: summary.tier,
                            isVerifiedTEE: summary.isVerifiedTEE)
                        fieldRow(label: ChatWords.receiptFieldStatus, value: InferenceWords.proof(summary.proofLabel))
                        fieldRow(label: ChatWords.receiptFieldModel, value: summary.modelId, mono: true)
                        fieldRow(label: ChatWords.receiptFieldTier, value: ChatWords.tierBadge(for: summary.tier))
                        fieldRow(
                            label: ChatWords.receiptFieldUsage,
                            value: usageLine(
                                inputTokens: summary.inputTokens,
                                outputTokens: summary.outputTokens,
                                pricedMicros: summary.pricedMicros),
                            mono: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.never)
            } else {
                Text(ChatWords.receiptUnverifiedSummary)
                    .glassType(GlassTokens.TypeScale.caption)
                    .foregroundStyle(GlassColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            GlassHairline(GlassTokens.Color.rule.color)

            ChatProofVerifyLink()

            Button(action: onOpenLedger) {
                HStack(spacing: GlassTokens.Space.s2) {
                    Text(ChatWords.receiptOpenLedger)
                        .lineLimit(1)
                    Image(systemName: "arrow.up.right")
                        .glassGlyph(10, weight: .semibold)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassButtonStyle(.glass, size: .inline))
            .accessibilityLabel(ChatWords.receiptOpenLedgerAccessibility)
        }
    }

    /// The seal, what it says and the checks behind it (fork; Ron,
    /// 2026-12-08, Private Chat reference).
    @ViewBuilder
    private func receiptHeader(proof: DaemonData.ProofLabel, tier: String, isVerifiedTEE: Bool) -> some View {
        let state = ChatProof(label: proof, tier: tier)
        VStack(alignment: .leading, spacing: GlassTokens.Space.s5) {
            ChatProofHeader(proof: state)
            if proof == .gatewayOnly || tier == "incognito" {
                GlassTag(ChatWords.receiptNoProviderTee, tone: .ask)
            }
            ChatProofChecklist(proof: state)
        }
    }

    private func fieldRow(label: String, value: String, mono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s1) {
            Text(label)
                .glassType(GlassTokens.TypeScale.eyebrow)
                .foregroundStyle(GlassColor.textTertiary)
            Text(verbatim: value)
                .glassType(mono ? GlassTokens.TypeScale.mono : GlassTokens.TypeScale.label)
                .foregroundStyle(GlassColor.textPrimary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func usageLine(inputTokens: Int64?, outputTokens: Int64?, pricedMicros: Int64?) -> String {
        let inputLabel = InsightsOverviewWords.text("metric_input_tokens", Self.insightsCopy)
        let outputLabel = InsightsOverviewWords.text("metric_output_tokens", Self.insightsCopy)
        let inputFigure = inputTokens.flatMap { $0 >= 0 ? UInt64($0) : nil }
            .map { InsightsOverviewWords.figure($0, copy: Self.insightsCopy) } ?? ChatWords.unknownValue
        let outputFigure = outputTokens.flatMap { $0 >= 0 ? UInt64($0) : nil }
            .map { InsightsOverviewWords.figure($0, copy: Self.insightsCopy) } ?? ChatWords.unknownValue
        let cost = pricedMicros.map { micros in
            (Double(micros) / 1_000_000).formatted(.currency(code: "USD").precision(.fractionLength(2 ... 4)))
        } ?? ChatWords.unknownValue
        var parts: [String] = []
        if !inputLabel.isEmpty {
            parts.append("\(inputLabel) \(inputFigure)")
        } else {
            parts.append(inputFigure)
        }
        if !outputLabel.isEmpty {
            parts.append("\(outputLabel) \(outputFigure)")
        } else {
            parts.append(outputFigure)
        }
        parts.append(cost)
        return parts.joined(separator: " · ")
    }
}

private struct CopyableHashRow: View {
    let label: String
    let value: String
    let copyAccessibility: String

    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: GlassTokens.Space.s1) {
            HStack(spacing: GlassTokens.Space.s2) {
                Text(label)
                    .glassType(GlassTokens.TypeScale.eyebrow)
                    .foregroundStyle(GlassColor.textTertiary)
                Spacer(minLength: GlassTokens.Space.s2)
                Button {
                    let board = NSPasteboard.general
                    board.clearContents()
                    board.setString(value, forType: .string)
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                } label: {
                    HStack(spacing: GlassTokens.Space.s1) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .glassGlyph(10, weight: .medium)
                            .accessibilityHidden(true)
                        Text(copied ? ChatWords.copied : ChatWords.copy)
                            .glassType(GlassTokens.TypeScale.caption)
                    }
                    .foregroundStyle(GlassColor.textSecondary)
                }
                .buttonStyle(GlassPressStyle())
                .accessibilityLabel(copyAccessibility)
            }
            Text(verbatim: value)
                .glassType(GlassTokens.TypeScale.mono)
                .foregroundStyle(GlassColor.textPrimary)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }
}
