import SwiftUI

struct HistoryAndSettingsView: View {
    @ObservedObject var viewModel: TrainerViewModel
    @State private var selectedSummaryForDetail: SessionSummary? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 1. Training Mode & Dynamic Difficulty Calibration
                    difficultyAndModeSection

                    // 2. Frequency Range Constraints
                    frequencyRangeLimitsSection

                    // 3. Difficulty Progression Reference Table (Levels 1-10)
                    difficultyProgressionReferenceSection

                    // 4. Past 25-Pitch Session History
                    sessionHistorySection
                }
                .padding(20)
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Studio Settings & Session History")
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
            .sheet(item: $selectedSummaryForDetail) { summary in
                SessionSummaryView(summary: summary) { keepDiff in
                    viewModel.prepareNewSession(keepDifficulty: keepDiff, autoPlay: true)
                }
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 660, minHeight: 580)
        #endif
    }

    // MARK: - Training Mode & Difficulty Level Section

    private var difficultyAndModeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("TRAINING MODE & DYNAMIC DIFFICULTY")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Signal Progression Mode")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                Picker("Training Mode", selection: $viewModel.trainingModeSelection) {
                    ForEach(TrainingModeSelection.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .tint(.cyan)
            }

            Divider().overlay(Color.white.opacity(0.10))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Current Dynamic Difficulty")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(String(format: "Level %.2f / 10.0 (+%.1f dB Boost)",
                                viewModel.difficultyProfile.difficultyScore,
                                viewModel.difficultyProfile.eqBoostDB))
                        .font(.caption.monospaced().weight(.bold))
                        .foregroundStyle(.cyan)
                }

                Slider(
                    value: Binding(
                        get: { viewModel.difficultyProfile.difficultyScore },
                        set: { viewModel.setStartingDifficultyLevel($0) }
                    ),
                    in: 1.0...10.0,
                    step: 0.5
                )
                .tint(.cyan)

                Text(viewModel.difficultyProfile.levelTitle)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Custom Frequency Range Limits

    private var frequencyRangeLimitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $viewModel.useCustomFrequencyLimits) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Custom Speaker / Headphone Frequency Limits")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Constrain target pitches if training on small monitors without sub-bass")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(.cyan)

            if viewModel.useCustomFrequencyLimits {
                HStack(spacing: 16) {
                    VStack(alignment: .leading) {
                        Text("Min Frequency: \(ISOFrequencies.formatHz(viewModel.customMinFrequency))")
                            .font(.caption.monospaced())
                        Slider(value: $viewModel.customMinFrequency, in: 20...1000, step: 10)
                            .tint(.orange)
                    }

                    VStack(alignment: .leading) {
                        Text("Max Frequency: \(ISOFrequencies.formatHz(viewModel.customMaxFrequency))")
                            .font(.caption.monospaced())
                        Slider(value: $viewModel.customMaxFrequency, in: 2000...20000, step: 250)
                            .tint(.orange)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Difficulty Progression Tier Guide

    private var difficultyProgressionReferenceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DYNAMIC DIFFICULTY TIERS (HOW LEVELS SCALE)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            tierRow(
                levels: "Levels 1 – 2",
                title: "Pure Sine Waves (ISO Octave & 1/2 Octave)",
                detail: "Fundamental sine tones across 50 Hz – 10 kHz to establish core pitch-to-Hz landmarks."
            )
            tierRow(
                levels: "Levels 3 – 4",
                title: "Band-Pass & High-Boost Pink Noise (+8.5 to +10 dB)",
                detail: "Introduces filtered pink noise and strong parametric EQ bell boosts at 1/3-octave ISO centers."
            )
            tierRow(
                levels: "Levels 5 – 7",
                title: "Moderate EQ Boosts (+4.5 to +7.5 dB) & Sine-in-Pink-Noise",
                detail: "Reduces EQ boost gain, sharpens Q bandwidth, and introduces continuous Hz target frequencies."
            )
            tierRow(
                levels: "Levels 8 – 10",
                title: "Mastering Grade Micro Boosts (+2.0 to +3.5 dB)",
                detail: "Ultra-subtle 2–3 dB EQ boosts and masked sine tones in pink noise across the full 20 Hz – 20 kHz spectrum."
            )
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func tierRow(levels: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(levels)
                .font(.caption.monospaced().weight(.bold))
                .foregroundStyle(.cyan)
                .frame(width: 85, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Session History Section

    private var sessionHistorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("COMPLETED 25-PITCH SESSIONS (\(viewModel.sessionHistory.count))")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !viewModel.sessionHistory.isEmpty {
                    Button(role: .destructive) {
                        viewModel.clearHistory()
                    } label: {
                        Text("Clear History")
                            .font(.caption2)
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }

            if viewModel.sessionHistory.isEmpty {
                Text("Complete a 25-pitch session to record your overall grade, average delta, and spectrum breakdown here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(viewModel.sessionHistory) { session in
                    Button {
                        selectedSummaryForDetail = session
                    } label: {
                        HStack(spacing: 14) {
                            Text(session.overallGrade.rawValue)
                                .font(.title3.weight(.black))
                                .frame(width: 42, height: 42)
                                .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(.cyan)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.completedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Text(String(format: "Avg Score: %.1f • Avg Δ: %.2f oct (%.1f%% / %.0f Hz)",
                                            session.averageScore,
                                            session.averageOctaveDelta,
                                            session.averagePercentageError,
                                            session.averageHzDelta))
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text(String(format: "Lvl %.1f→%.1f", session.startingDifficulty, session.endingDifficulty))
                                .font(.caption2.monospaced())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.08), in: Capsule())
                                .foregroundStyle(.orange)

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
