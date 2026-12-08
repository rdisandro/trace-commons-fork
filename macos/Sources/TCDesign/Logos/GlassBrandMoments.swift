import SwiftUI

// NEAR AI brand moments for Chat (fork; Ron, 2026-12-08): the thinking mark
// and the glow behind the composer. Both are ported from the nearai-app
// project (`NearMarks.swift`, `Welcome.swift`), which ports the Private Chat
// reference. Their colours, strengths, sizes and paces are tokens taken from
// that project's `design/tokens.json`; the geometry below (the spine, the
// light's dash, the poses, how many lights and how they wander) is artwork
// and stays here, as it does there.

// MARK: - The thinking mark

/// Shown while the model works: the N dims and a light chases its spine as
/// the letter turns once and beats twice. Under Reduce Motion it is the
/// still N.
public struct GlassThinkingMark: View {
    private let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(size: CGFloat = GlassTokens.Size.glyph) {
        self.size = size
    }

    public var body: some View {
        Group {
            if reduceMotion {
                GlassNearMark()
            } else {
                // The shared clock: it slows out of focus and stops unseen.
                GlassAnimationTimeline(minimumInterval: 1 / 60) { date in
                    Canvas { context, canvasSize in
                        Self.draw(
                            in: &context, size: canvasSize, mark: size,
                            at: date.timeIntervalSinceReferenceDate)
                    }
                    // Room for the turn and the beat.
                    .frame(width: size * Art.canvas, height: size * Art.canvas)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static func draw(
        in context: inout GraphicsContext, size canvasSize: CGSize, mark: CGFloat, at time: TimeInterval
    ) {
        guard let letterPath = GlassBrandMark.path(at: .zero, size: Art.grid) else { return }
        let blue = GlassNearWordmark.brandBlue.color
        let unit = mark / Art.grid
        let turn = time.truncatingRemainder(dividingBy: GlassTokens.Motion.thinkingTurn)
            / GlassTokens.Motion.thinkingTurn
        let pose = Art.pose(at: turn)

        var drawing = context
        drawing.translateBy(x: canvasSize.width / 2, y: canvasSize.height / 2)
        drawing.rotate(by: .degrees(pose.turns * 360))
        drawing.scaleBy(x: unit * pose.scale, y: unit * pose.scale)
        drawing.translateBy(x: -Art.grid / 2, y: -Art.grid / 2)

        var letter = drawing
        letter.opacity = GlassTokens.Opacity.thinkingDim
        letter.fill(letterPath, with: .color(blue))

        let chase = time.truncatingRemainder(dividingBy: GlassTokens.Motion.thinkingChase)
            / GlassTokens.Motion.thinkingChase
        var light = drawing
        light.clip(to: letterPath)
        light.addFilter(.shadow(color: blue, radius: Art.lightHalo * unit / 2))
        light.stroke(
            Art.spine,
            with: .color(blue),
            style: StrokeStyle(
                lineWidth: Art.lightWidth, lineCap: .round, lineJoin: .round,
                dash: [Art.lightLength, Art.lightPeriod - Art.lightLength],
                dashPhase: Art.lightPeriod * (1 - chase)))
    }

    /// The mark's artwork, on a 24 grid.
    private enum Art {
        static let grid: CGFloat = 24
        static let canvas: CGFloat = 2
        /// The path the light travels: down the left stem, up the diagonal,
        /// up the right stem.
        static let spine: Path = {
            var path = Path()
            path.move(to: CGPoint(x: 2.6, y: 22.2))
            path.addLine(to: CGPoint(x: 2.6, y: 2.4))
            path.addLine(to: CGPoint(x: 21.4, y: 21.6))
            path.addLine(to: CGPoint(x: 21.4, y: 1.8))
            return path
        }()
        static let lightWidth: CGFloat = 7
        static let lightLength: CGFloat = 10
        static let lightPeriod: CGFloat = 66
        static let lightHalo: CGFloat = 1.5
        /// The letter turns once, rests, then beats twice.
        static let poses: [(at: Double, turns: Double, scale: Double)] = [
            (0, 0, 1), (0.22, 1, 1), (0.50, 1, 1), (0.58, 1, 1.28),
            (0.66, 1, 0.98), (0.74, 1, 1.16), (0.82, 1, 1), (1, 1, 1),
        ]

        static func pose(at progress: Double) -> (turns: Double, scale: Double) {
            guard let next = poses.firstIndex(where: { $0.at >= progress }), next > 0 else {
                return (poses[0].turns, poses[0].scale)
            }
            let from = poses[next - 1]
            let to = poses[next]
            let part = (progress - from.at) / (to.at - from.at)
            let eased = part * part * (3 - 2 * part)
            return (from.turns + (to.turns - from.turns) * eased, from.scale + (to.scale - from.scale) * eased)
        }
    }
}

// MARK: - The composer's glow

/// The glow at the base of a new chat, behind the composer: a row of lights
/// along the bottom edge, each dimming, brightening and passing between the
/// kit's blues at moments of its own. It fades in once. Under Reduce Motion
/// the lights rest; under Increase Contrast it is not drawn.
public struct GlassComposerGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var shown: Bool

    /// `fadesIn: false` draws the glow already lit, where nothing should
    /// move into place.
    public init(fadesIn: Bool = true) {
        _shown = State(initialValue: !fadesIn)
    }

    public var body: some View {
        Group {
            if contrast == .increased {
                Color.clear
            } else if reduceMotion {
                row(at: 0)
            } else {
                // The lights move over seconds; 30 frames a second is enough.
                GlassAnimationTimeline(minimumInterval: 1 / 30) { date in
                    row(at: date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(height: GlassTokens.Size.chatGlowHeight)
        .clipped()
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard !shown else { return }
            if reduceMotion {
                shown = true
            } else {
                // The ported curve, CSS ease-out, is SwiftUI's easeOut.
                withAnimation(
                    .easeOut(duration: GlassTokens.Motion.chatGlowFade)
                        .delay(GlassTokens.Motion.chatGlowDelay)
                ) { shown = true }
            }
        }
    }

    /// The row at `time`, drawn past the sides and below the bottom edge so
    /// the blur has light to draw on at every edge that shows.
    private func row(at time: TimeInterval) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let reach = size.width / Double(Lights.count)
            Canvas { context, canvas in
                let frame = Path(CGRect(origin: .zero, size: canvas))
                for part in Lights.Part.allCases {
                    context.drawLayer { layer in
                        // How strong the glow is in this appearance.
                        layer.clipToLayer { $0.fill(frame, with: .color(GlassTokens.Color.chatGlow.color)) }
                        for index in 0..<Lights.count {
                            let middle = CGPoint(x: (Double(index) + 1.5) * reach, y: canvas.height / 2)
                            let radius = reach * part.share
                            layer.opacity = Lights.level(of: index, at: time)
                            layer.fill(
                                Path(ellipseIn: CGRect(
                                    x: middle.x - radius, y: middle.y - radius,
                                    width: radius * 2, height: radius * 2)),
                                with: .radialGradient(
                                    Gradient(stops: part.stops(in: Lights.color(of: index, at: time))),
                                    center: middle,
                                    startRadius: 0,
                                    endRadius: radius / GlassTokens.Size.chatGlowClearStop))
                        }
                    }
                }
            }
            .frame(width: size.width + reach * 2, height: reach * 2)
            .position(x: size.width / 2, y: size.height)
            .blur(radius: Lights.blur)
        }
    }

    /// The row of lights and how each stands at a moment.
    private enum Lights {
        static let count = 7
        /// The ported blur, scaled down with the lights.
        static let blur = GlassTokens.Size.chatGlowBlur * GlassTokens.Size.chatGlowHaloAspect / CGFloat(count)

        enum Part: CaseIterable {
            case pool, core

            var share: Double {
                switch self {
                case .pool: 1
                case .core: Double(GlassTokens.Size.chatGlowHaloAspect / GlassTokens.Size.chatGlowCoreAspect)
                }
            }

            func stops(in color: Color) -> [Gradient.Stop] {
                switch self {
                case .pool:
                    [
                        .init(color: color.opacity(GlassTokens.Opacity.chatGlowHaloCenter), location: 0),
                        .init(
                            color: color.opacity(GlassTokens.Opacity.chatGlowHaloMid),
                            location: GlassTokens.Size.chatGlowHaloMidStop),
                        .init(color: color.opacity(0), location: GlassTokens.Size.chatGlowClearStop),
                    ]
                case .core:
                    [
                        .init(color: color, location: 0),
                        .init(color: color.opacity(0), location: GlassTokens.Size.chatGlowClearStop),
                    ]
                }
            }
        }

        /// From its dimmest, the glow's middle strength, to full.
        static func level(of light: Int, at time: TimeInterval) -> Double {
            let dimmest = GlassTokens.Opacity.chatGlowHaloMid
            return dimmest + (1 - dimmest) * wander(light, stream: 0, at: time, pace: GlassTokens.Motion.chatGlowDim)
        }

        /// From the deep blue, through the body's blue, to the sky.
        static func color(of light: Int, at time: TimeInterval) -> Color {
            let wander = wander(light, stream: 1, at: time, pace: GlassTokens.Motion.chatGlowHue)
            return wander < 0.5
                ? mix(GlassTokens.Color.chatGlowShade, GlassTokens.Color.chatGlowBody, wander * 2)
                : mix(GlassTokens.Color.chatGlowBody, GlassTokens.Color.chatGlowLight, wander * 2 - 1)
        }

        private static func mix(_ from: GlassRGBA, _ to: GlassRGBA, _ part: Double) -> Color {
            Color(
                .sRGB,
                red: from.red + (to.red - from.red) * part,
                green: from.green + (to.green - from.green) * part,
                blue: from.blue + (to.blue - from.blue) * part)
        }

        /// A value from 0 to 1 that sets out for a new random value every
        /// `pace` and eases into it; each light keeps its own beat.
        private static func wander(_ light: Int, stream: Int, at time: TimeInterval, pace: TimeInterval) -> Double {
            let beats = time / pace + pick(light, stream, .min)
            let beat = beats.rounded(.down)
            let part = beats - beat
            let eased = part * part * (3 - 2 * part)
            let from = pick(light, stream, Int(beat))
            let to = pick(light, stream, Int(beat) + 1)
            return from + (to - from) * eased
        }

        /// A hash to 0...1: the same for the same inputs, so the lights need
        /// no stored state.
        private static func pick(_ light: Int, _ stream: Int, _ beat: Int) -> Double {
            var bits = UInt64(bitPattern: Int64(beat)) &* 0x9E37_79B9_7F4A_7C15
            bits ^= UInt64(bitPattern: Int64(light &+ 1)) &* 0xBF58_476D_1CE4_E5B9
            bits ^= UInt64(bitPattern: Int64(stream &+ 1)) &* 0x94D0_49BB_1331_11EB
            bits ^= bits >> 30
            bits &*= 0xBF58_476D_1CE4_E5B9
            bits ^= bits >> 27
            bits &*= 0x94D0_49BB_1331_11EB
            bits ^= bits >> 31
            return Double(bits >> 11) / Double(1 << 53)
        }
    }
}
