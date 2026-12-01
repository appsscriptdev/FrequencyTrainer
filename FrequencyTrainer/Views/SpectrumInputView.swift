import SwiftUI

struct SpectrumInputView: View {
    @ObservedObject var viewModel: TrainerViewModel

    private let gridFrequencies: [(Double, String)] = [
        (31.5, "31.5"),
        (63, "63"),
        (125, "125"),
        (250, "250"),
        (500, "500"),
        (1000, "1k"),
        (2000, "2k"),
        (4000, "4k"),
        (8000, "8k"),
        (16000, "16k")
    ]

    private let minLog = log10(20.0)
    private let maxLog = log10(20000.0)

    var body: some View {
        VStack(spacing: 10) {
            // Top bar of analyzer: Band indicator + Signal Parameters
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: viewModel.currentSignalMode.iconName)
                        .foregroundStyle(GameTheme.neonCyan)
                    Text(viewModel.currentSignalMode.rawValue.uppercased())
                        .font(GameTheme.subheadline(size: 13))
                        .tracking(0.6)
                        .foregroundStyle(.white)
                }

                if viewModel.currentSignalMode == .parametricEQPinkNoise || viewModel.currentSignalMode == .sineInPinkNoise {
                    Text(String(format: "+%.1f dB • Q %.1f", viewModel.difficultyProfile.eqBoostDB, viewModel.difficultyProfile.filterQ))
                        .font(GameTheme.hudSmall(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(GameTheme.neonCyan.opacity(0.18), in: Capsule())
                        .foregroundStyle(GameTheme.neonCyan)
                } else if viewModel.currentSignalMode == .bandpassPinkNoise {
                    Text(String(format: "BW Q %.1f", viewModel.difficultyProfile.filterQ))
                        .font(GameTheme.hudSmall(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(GameTheme.neonCyan.opacity(0.18), in: Capsule())
                        .foregroundStyle(GameTheme.neonCyan)
                }

                Spacer()

                let activeBand = AudioFrequencyBand.band(for: viewModel.guessedFrequency)
                HStack(spacing: 6) {
                    Text(activeBand.rawValue.uppercased())
                        .font(GameTheme.badge(size: 11))
                        .tracking(0.8)
                        .foregroundStyle(GameTheme.neonOrange)
                    Text("(\(activeBand.rangeDescription))")
                        .font(GameTheme.hudSmall(size: 10))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(GameTheme.neonOrange.opacity(0.14), in: Capsule())
            }

            // Main Interactive Logarithmic Spectrum Canvas
            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    // Studio dark analyzer backdrop
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.04, green: 0.06, blue: 0.11),
                                    Color(red: 0.08, green: 0.10, blue: 0.17)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                        )

                    // Frequency Band Columns & Grid Lines
                    Canvas { context, canvasSize in
                        drawGrid(context: &context, size: canvasSize)

                        // Shade internal-speaker low-end cutoff zone if active
                        if viewModel.outputDetector.isInternalSpeakerProtectionActive {
                            drawSpeakerCutoffZone(
                                context: &context,
                                size: canvasSize,
                                cutoffHz: viewModel.outputDetector.effectiveMinFrequencyFloor
                            )
                        }

                        // Draw User Guess Curve
                        drawResponseCurve(
                            context: &context,
                            size: canvasSize,
                            centerFrequency: viewModel.guessedFrequency,
                            color: GameTheme.neonOrange,
                            fillOpacity: 0.20
                        )

                        // If submitted, draw Actual Target Curve & Delta Connector
                        if viewModel.hasSubmittedCurrentPitch {
                            drawResponseCurve(
                                context: &context,
                                size: canvasSize,
                                centerFrequency: viewModel.targetFrequency,
                                color: GameTheme.neonGreen,
                                fillOpacity: 0.25
                            )
                            drawDeltaBridge(context: &context, size: canvasSize)
                        }
                    }

                    // Frequency Axis Labels at bottom
                    ForEach(gridFrequencies, id: \.0) { freq, label in
                        let xPos = xForFrequency(freq, width: size.width)
                        Text(label)
                            .font(GameTheme.hudSmall(size: 10))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .position(x: xPos, y: size.height - 12)
                    }

                    // Band headers at top
                    ForEach(AudioFrequencyBand.allCases) { band in
                        let midLog = (log10(band.frequencyRange.lowerBound) + log10(band.frequencyRange.upperBound)) * 0.5
                        let midFreq = pow(10.0, midLog)
                        let xPos = xForFrequency(midFreq, width: size.width)
                        Text(band.rawValue.uppercased())
                            .font(GameTheme.badge(size: 8.5))
                            .tracking(0.5)
                            .foregroundStyle(Color.white.opacity(0.35))
                            .position(x: xPos, y: 14)
                    }

                    // User Guess Draggable Handle Pill
                    let guessX = xForFrequency(viewModel.guessedFrequency, width: size.width)
                    VStack(spacing: 2) {
                        Text("YOUR GUESS")
                            .font(GameTheme.badge(size: 8))
                            .tracking(0.6)
                            .foregroundStyle(.black.opacity(0.75))
                        Text(ISOFrequencies.formatHz(viewModel.guessedFrequency))
                            .font(GameTheme.hudMedium(size: 12))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(GameTheme.neonOrange, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: GameTheme.neonOrange.opacity(0.45), radius: 6, y: 2)
                    .position(
                        x: min(max(54, guessX), size.width - 54),
                        y: viewModel.hasSubmittedCurrentPitch ? 58 : 46
                    )

                    // Target Frequency Reveal Pill (after submission)
                    if viewModel.hasSubmittedCurrentPitch {
                        let targetX = xForFrequency(viewModel.targetFrequency, width: size.width)
                        VStack(spacing: 2) {
                            Text("ACTUAL TARGET")
                                .font(GameTheme.badge(size: 8))
                                .tracking(0.6)
                                .foregroundStyle(.black.opacity(0.75))
                            Text(ISOFrequencies.formatHz(viewModel.targetFrequency))
                                .font(GameTheme.hudMedium(size: 12))
                                .foregroundStyle(.black)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(GameTheme.neonGreen, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .shadow(color: GameTheme.neonGreen.opacity(0.45), radius: 6, y: 2)
                        .position(
                            x: min(max(58, targetX), size.width - 58),
                            y: size.height - 46
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !viewModel.hasSubmittedCurrentPitch else { return }
                            let minAllowed = viewModel.outputDetector.effectiveMinFrequencyFloor
                            let rawFreq = frequencyForX(value.location.x, width: size.width)
                            viewModel.selectPresetFrequency(max(minAllowed, rawFreq).rounded())
                        }
                )
            }
            .frame(minHeight: 205, maxHeight: 265)

            // Quick ISO Anchor Bar (filters out < cutoff anchors when internal speaker protection is active)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("ISO ANCHORS:")
                        .font(GameTheme.badge(size: 10))
                        .tracking(0.6)
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 2)

                    let minAllowed = viewModel.outputDetector.effectiveMinFrequencyFloor
                    ForEach(ISOFrequencies.fullOctave.filter { $0 >= minAllowed }, id: \.self) { isoFreq in
                        let isSelected = abs(viewModel.guessedFrequency - isoFreq) < 1.0
                        Button {
                            guard !viewModel.hasSubmittedCurrentPitch else { return }
                            viewModel.selectPresetFrequency(isoFreq)
                        } label: {
                            Text(ISOFrequencies.formatCompact(isoFreq))
                                .font(GameTheme.hudSmall(size: 11))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    isSelected ? GameTheme.neonOrange : Color.white.opacity(0.08),
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? .black : .white)
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.hasSubmittedCurrentPitch)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Coordinate Conversions

    private func xForFrequency(_ freq: Double, width: CGFloat) -> CGFloat {
        let clamped = max(20.0, min(20000.0, freq))
        let norm = (log10(clamped) - minLog) / (maxLog - minLog)
        let pad: CGFloat = 18
        return pad + CGFloat(norm) * max(1, width - 2 * pad)
    }

    private func frequencyForX(_ x: CGFloat, width: CGFloat) -> Double {
        let pad: CGFloat = 18
        let usableWidth = max(1, width - 2 * pad)
        let norm = Double(min(max(0, x - pad), usableWidth) / usableWidth)
        let logVal = minLog + norm * (maxLog - minLog)
        return pow(10.0, logVal)
    }

    // MARK: - Canvas Drawing Helpers

    private func drawGrid(context: inout GraphicsContext, size: CGSize) {
        let midY = size.height * 0.52

        var zeroLine = Path()
        zeroLine.move(to: CGPoint(x: 12, y: midY))
        zeroLine.addLine(to: CGPoint(x: size.width - 12, y: midY))
        context.stroke(zeroLine, with: .color(.white.opacity(0.18)), lineWidth: 1)

        for (freq, _) in gridFrequencies {
            let x = xForFrequency(freq, width: size.width)
            var vLine = Path()
            vLine.move(to: CGPoint(x: x, y: 24))
            vLine.addLine(to: CGPoint(x: x, y: size.height - 24))
            context.stroke(
                vLine,
                with: .color(.white.opacity(freq == 1000 ? 0.22 : 0.08)),
                style: StrokeStyle(lineWidth: 1, dash: freq == 1000 ? [] : [3, 3])
            )
        }
    }

    private func drawSpeakerCutoffZone(context: inout GraphicsContext, size: CGSize, cutoffHz: Double) {
        let cutoffX = xForFrequency(cutoffHz, width: size.width)
        let rect = CGRect(x: 14, y: 24, width: max(0, cutoffX - 14), height: size.height - 48)
        context.fill(Path(rect), with: .color(Color.red.opacity(0.10)))

        var cutoffLine = Path()
        cutoffLine.move(to: CGPoint(x: cutoffX, y: 24))
        cutoffLine.addLine(to: CGPoint(x: cutoffX, y: size.height - 24))
        context.stroke(
            cutoffLine,
            with: .color(GameTheme.neonOrange.opacity(0.65)),
            style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])
        )
    }

    private func drawResponseCurve(
        context: inout GraphicsContext,
        size: CGSize,
        centerFrequency: Double,
        color: Color,
        fillOpacity: Double
    ) {
        let midY = size.height * 0.52
        let maxCurveHeight = size.height * 0.34
        let steps = 160
        let pad: CGFloat = 18
        let usableWidth = max(1, size.width - 2 * pad)

        let q = viewModel.difficultyProfile.filterQ
        let boost = viewModel.difficultyProfile.eqBoostDB
        let coeffs = BiquadCoefficients.peakingEQ(
            frequency: centerFrequency,
            sampleRate: 48000.0,
            q: viewModel.currentSignalMode == .pureSine ? 8.0 : q,
            dbGain: viewModel.currentSignalMode == .pureSine ? 10.0 : boost
        )

        var strokePath = Path()
        var fillPath = Path()

        for i in 0...steps {
            let frac = CGFloat(i) / CGFloat(steps)
            let x = pad + frac * usableWidth
            let f = frequencyForX(x, width: size.width)
            let db = coeffs.magnitudeDB(at: f, sampleRate: 48000.0)
            let normDB = min(1.0, max(-1.0, db / 11.5))
            let y = midY - CGFloat(normDB) * maxCurveHeight

            if i == 0 {
                strokePath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: midY))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                strokePath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
        }

        fillPath.addLine(to: CGPoint(x: pad + usableWidth, y: midY))
        fillPath.closeSubpath()

        context.fill(fillPath, with: .color(color.opacity(fillOpacity)))
        context.stroke(strokePath, with: .color(color), lineWidth: 2.2)

        let centerX = xForFrequency(centerFrequency, width: size.width)
        var stem = Path()
        stem.move(to: CGPoint(x: centerX, y: 24))
        stem.addLine(to: CGPoint(x: centerX, y: size.height - 24))
        context.stroke(stem, with: .color(color.opacity(0.85)), lineWidth: 1.5)
    }

    private func drawDeltaBridge(context: inout GraphicsContext, size: CGSize) {
        let guessX = xForFrequency(viewModel.guessedFrequency, width: size.width)
        let targetX = xForFrequency(viewModel.targetFrequency, width: size.width)
        let minX = min(guessX, targetX)
        let maxX = max(guessX, targetX)

        let bridgeRect = CGRect(
            x: minX,
            y: 26,
            width: max(2, maxX - minX),
            height: size.height - 52
        )
        context.fill(Path(bridgeRect), with: .color(GameTheme.neonCyan.opacity(0.12)))
    }
}
