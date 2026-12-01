import SwiftUI

struct SessionSummaryView: View {
    let summary: SessionSummary
    var onStartNextSession: (_ keepDifficulty: Bool) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // 1. Hero Grade Header Card
                    heroGradeCard

                    // 2. Average Deltas & Difficulty Progression Card
                    telemetryGrid

                    // 3. Per-Band Accuracy Breakdown
                    bandBreakdownSection

                    // 4. All 25 Pitches Log
                    attemptsLogSection

                    // 5. Action Buttons
                    actionButtonsSection
                }
                .padding(20)
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("25-Pitch Ear Training Report")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 680, minHeight: 620)
        #endif
    }

    // MARK: - Hero Grade Card

    private var heroGradeCard: some View {
        HStack(spacing: 20) {
            VStack(spacing: 4) {
                Text("FINAL GRADE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                Text(summary.overallGrade.rawValue)
                    .font(.system(size: 54, weight: .black, design: .rounded))
                    .foregroundStyle(gradeColor(summary.overallGrade))
            }
            .frame(width: 110, height: 110)
            .background(gradeColor(summary.overallGrade).opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(gradeColor(summary.overallGrade).opacity(0.55), lineWidth: 1.5)
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(summary.overallGrade.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)

                Text(String(format: "Average Score: %.1f / 100 across %d pitches", summary.averageScore, summary.totalPitches))
                    .font(.subheadline.monospaced())
                    .foregroundStyle(.cyan)

                Text(String(format: "Difficulty Progression: Level %.1f → Level %.1f", summary.startingDifficulty, summary.endingDifficulty))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)

                if let best = summary.bestAttempt {
                    Text("Best Pitch: #\(best.pitchNumber) • Target \(ISOFrequencies.formatHz(best.targetFrequency)) vs Guess \(ISOFrequencies.formatHz(best.guessedFrequency)) (Δ \(String(format: "%.1f Hz", best.absHzDelta)))")
                        .font(.caption2)
                        .foregroundStyle(.green)
                }
            }

            Spacer()
        }
        .padding(18)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Telemetry Summary Grid

    private var telemetryGrid: some View {
        HStack(spacing: 12) {
            summaryStatBox(
                title: "AVG OCTAVE DELTA",
                value: String(format: "%.3f oct", summary.averageOctaveDelta),
                subtitle: String(format: "%.0f cents avg", summary.averageOctaveDelta * 1200.0),
                color: .cyan
            )
            summaryStatBox(
                title: "AVG % FREQUENCY ERR",
                value: String(format: "%.1f%%", summary.averagePercentageError),
                subtitle: "Relative spectral delta",
                color: .orange
            )
            summaryStatBox(
                title: "AVG RAW HZ DELTA",
                value: String(format: "%.1f Hz", summary.averageHzDelta),
                subtitle: "Mean |Target - Guess|",
                color: .white
            )
        }
    }

    private func summaryStatBox(title: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Per-Band Breakdown

    private var bandBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ACCURACY BY FREQUENCY SPECTRUM BAND")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            ForEach(summary.bandPerformance(), id: \.band.id) { item in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.band.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text("\(item.band.rangeDescription) • \(item.count) pitch\(item.count == 1 ? "" : "es")")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 150, alignment: .leading)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(bandScoreColor(item.avgScore))
                                .frame(width: max(8, geo.size.width * CGFloat(item.avgScore / 100.0)))
                        }
                    }
                    .frame(height: 10)

                    Text(String(format: "Δ %.2f oct (%.0f Hz)", item.avgOctaveDelta, item.avgHzDelta))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .frame(width: 145, alignment: .trailing)

                    Text(String(format: "%.0f%%", item.avgScore))
                        .font(.caption.monospaced().weight(.bold))
                        .foregroundStyle(bandScoreColor(item.avgScore))
                        .frame(width: 42, alignment: .trailing)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 25-Pitch Log

    private var attemptsLogSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("25-PITCH DETAILED LOG")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            ForEach(summary.attempts) { attempt in
                HStack(spacing: 10) {
                    Text("#\(attempt.pitchNumber)")
                        .font(.caption.monospaced().weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(attempt.signalMode.shortName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                        if attempt.signalMode != .pureSine {
                            Text(String(format: "+%.1f dB • Lvl %d", attempt.eqBoostDB, attempt.difficultyLevel))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.cyan)
                        } else {
                            Text("Lvl \(attempt.difficultyLevel)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.cyan)
                        }
                    }
                    .frame(width: 115, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Target: \(ISOFrequencies.formatHz(attempt.targetFrequency))")
                            .font(.caption.monospaced().weight(.semibold))
                            .foregroundStyle(.green)
                        Text("Guess:  \(ISOFrequencies.formatHz(attempt.guessedFrequency))")
                            .font(.caption.monospaced())
                            .foregroundStyle(.orange)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "Δ %.1f Hz (%.1f%%)", attempt.absHzDelta, attempt.percentageError))
                            .font(.caption.monospaced())
                            .foregroundStyle(.white)
                        Text(String(format: "%.2f oct • %.1f pts", attempt.absOctaveDelta, attempt.score))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Text(attempt.letterGrade.rawValue)
                        .font(.caption.weight(.black))
                        .frame(width: 28, height: 28)
                        .background(gradeColor(attempt.letterGrade).opacity(0.20), in: RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(gradeColor(attempt.letterGrade))
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Next Session Action Buttons

    private var actionButtonsSection: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
                onStartNextSession(true)
            } label: {
                HStack {
                    Image(systemName: "play.circle.fill")
                    Text(String(format: "Start Next 25 Pitches (Continue at Level %.1f)", summary.endingDifficulty))
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.cyan, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)

            Button {
                dismiss()
                onStartNextSession(false)
            } label: {
                Text("Reset to Level 1")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }

    private func gradeColor(_ grade: LetterGrade) -> Color {
        switch grade {
        case .s, .aPlus, .a: return .green
        case .bPlus, .b: return .cyan
        case .c: return .yellow
        case .d, .f: return .red
        }
    }

    private func bandScoreColor(_ score: Double) -> Color {
        switch score {
        case 85...: return .green
        case 70..<85: return .cyan
        case 55..<70: return .orange
        default: return .red
        }
    }
}
