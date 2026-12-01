import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = TrainerViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isShowingIntroScreen {
                    IntroScreenView(
                        viewModel: viewModel,
                        outputDetector: viewModel.outputDetector,
                        audioEngine: viewModel.audioEngine
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                } else {
                    activeGameArena
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: viewModel.isShowingIntroScreen)
            .navigationTitle(viewModel.isShowingIntroScreen ? "Frequency Trainer" : "Pitch \(viewModel.currentPitchIndex) of 25")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItemGroup(placement: .automatic) {
                    if !viewModel.isShowingIntroScreen {
                        Button {
                            viewModel.returnToIntroScreen()
                        } label: {
                            Label("Level Select", systemImage: "gamecontroller.fill")
                        }
                        .help("Return to Intro & Start Level Selection")

                        Button {
                            viewModel.prepareNewSession(keepDifficulty: true, autoPlay: false)
                        } label: {
                            Label("Restart 25 Pitches", systemImage: "arrow.counterclockwise")
                        }
                        .help("Restart 25-pitch session at current difficulty")
                    }

                    Button {
                        viewModel.showingHistoryAndSettings = true
                    } label: {
                        Label("Settings & History", systemImage: "slider.horizontal.3")
                    }
                    .help("Configure difficulty, signal modes, and view 25-pitch session history")
                }
            }
            .sheet(isPresented: $viewModel.showingSessionSummary) {
                if let summary = viewModel.completedSessionSummary {
                    SessionSummaryView(summary: summary) { keepDifficulty in
                        if keepDifficulty {
                            viewModel.prepareNewSession(keepDifficulty: true, autoPlay: true)
                        } else {
                            viewModel.returnToIntroScreen()
                        }
                    }
                }
            }
            .sheet(isPresented: $viewModel.showingHistoryAndSettings) {
                HistoryAndSettingsView(viewModel: viewModel)
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 820, minHeight: 720)
        #endif
    }

    // MARK: - Active 25-Pitch Game Arena

    private var activeGameArena: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 1. Studio Header, Speaker Guard Pill & Dynamic Difficulty Status Bar
                difficultyHeaderCard

                // 2. 25-Pitch Visual Progress Strip & Live Average Deltas
                sessionProgressAndTelemetryCard

                // 3. Interactive Logarithmic 20Hz - 20kHz Spectrum Analyzer & Cursor
                SpectrumInputView(viewModel: viewModel)

                // 4. Audio Transport, A/B Bypass, Direct Hz Input & Submit/Next Deck
                ControlDeckView(viewModel: viewModel, audioEngine: viewModel.audioEngine)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: 960)
            .frame(maxWidth: .infinity)
        }
        .background(
            LinearGradient(
                colors: [GameTheme.bgTop, GameTheme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }

    // MARK: - Difficulty & Mode Header Card

    private var difficultyHeaderCard: some View {
        let tierColor = GameTheme.tierColor(for: viewModel.difficultyProfile.levelNumber)

        return VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 10) {
                    headerLevelTitleBlock(tierColor: tierColor)
                    Spacer()
                    headerActionPills
                }
                VStack(alignment: .leading, spacing: 8) {
                    headerLevelTitleBlock(tierColor: tierColor)
                    headerActionPills
                }
            }

            // Dynamic Difficulty Meter (1.0 -> 10.0)
            GeometryReader { geo in
                let progress = CGFloat((viewModel.difficultyProfile.difficultyScore - 1.0) / 9.0)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [GameTheme.neonCyan, GameTheme.neonGreen, GameTheme.neonOrange, GameTheme.neonPink],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(12, geo.size.width * progress))
                }
            }
            .frame(height: 6)
        }
        .padding(14)
        .background(GameTheme.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tierColor.opacity(0.35), lineWidth: 1)
        )
    }

    private func headerLevelTitleBlock(tierColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(viewModel.difficultyProfile.levelTitle.uppercased())
                    .font(GameTheme.headline(size: 15))
                    .tracking(0.6)
                    .foregroundStyle(.white)

                Text(String(format: "LVL %.1f / 10", viewModel.difficultyProfile.difficultyScore))
                    .font(GameTheme.hudSmall(size: 11))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(tierColor.opacity(0.22), in: Capsule())
                    .foregroundStyle(tierColor)
            }

            Text(viewModel.currentSignalMode.descriptionText)
                .font(GameTheme.body(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private var headerActionPills: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: viewModel.outputDetector.routeKind.iconName)
                    .font(.caption2)
                Text(viewModel.outputDetector.isInternalSpeakerProtectionActive
                     ? "Speaker Guard ≥\(Int(viewModel.outputDetector.effectiveMinFrequencyFloor))Hz"
                     : "Full 20Hz–20kHz")
                    .font(GameTheme.badge(size: 10))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                (viewModel.outputDetector.isInternalSpeakerProtectionActive ? GameTheme.neonOrange : GameTheme.neonGreen).opacity(0.18),
                in: Capsule()
            )
            .foregroundStyle(
                viewModel.outputDetector.isInternalSpeakerProtectionActive ? GameTheme.neonOrange : GameTheme.neonGreen
            )

            Button {
                viewModel.returnToIntroScreen()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gamecontroller.fill")
                    Text("Change Level")
                        .font(GameTheme.caption(size: 11))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.09), in: Capsule())
                .foregroundStyle(GameTheme.neonCyan)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 25-Pitch Progress Bar & Running Average Deltas

    private var sessionProgressAndTelemetryCard: some View {
        VStack(spacing: 12) {
            // 25-Slot Segmented Pitch Indicator
            HStack(spacing: 3) {
                ForEach(1...TrainerViewModel.pitchesPerSession, id: \.self) { index in
                    let attempt = viewModel.currentSessionAttempts.first(where: { $0.pitchNumber == index })
                    let isCurrent = (index == viewModel.currentPitchIndex) && !viewModel.hasSubmittedCurrentPitch

                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(slotColor(attempt: attempt, isCurrent: isCurrent))
                        .frame(height: isCurrent ? 12 : 8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(isCurrent ? Color.white : Color.clear, lineWidth: 1)
                        )
                }
            }

            // Responsive Session Telemetry Grid (2x2 on iPhone, 4 columns on Mac/iPad)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 150, maximum: 260), spacing: 8)],
                spacing: 8
            ) {
                telemetryPill(
                    label: "PITCH PROGRESS",
                    value: "\(viewModel.currentPitchIndex) / \(TrainerViewModel.pitchesPerSession)",
                    accent: .white
                )

                telemetryPill(
                    label: "AVG OCTAVE / % Δ",
                    value: viewModel.currentSessionAttempts.isEmpty
                        ? "—"
                        : String(format: "%.2f oct (%.1f%%)",
                                 viewModel.currentAverageOctaveDelta,
                                 viewModel.currentAveragePercentError),
                    accent: GameTheme.neonCyan
                )

                telemetryPill(
                    label: "AVG HERTZ Δ",
                    value: viewModel.currentSessionAttempts.isEmpty
                        ? "—"
                        : String(format: "%.1f Hz", viewModel.currentAverageHzDelta),
                    accent: GameTheme.neonOrange
                )

                telemetryPill(
                    label: "SESSION GRADE",
                    value: viewModel.currentSessionAttempts.isEmpty
                        ? "—"
                        : String(format: "%@ (%.1f)",
                                 viewModel.currentRunningGrade.rawValue,
                                 viewModel.currentRunningScore),
                    accent: GameTheme.neonGreen
                )
            }
        }
        .padding(12)
        .background(GameTheme.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func telemetryPill(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(GameTheme.badge(size: 9))
                .tracking(0.8)
                .foregroundStyle(.secondary)
            Text(value)
                .font(GameTheme.hudMedium(size: 13))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func slotColor(attempt: PitchAttempt?, isCurrent: Bool) -> Color {
        if let attempt = attempt {
            switch attempt.letterGrade {
            case .s, .aPlus, .a: return GameTheme.neonGreen
            case .bPlus, .b: return GameTheme.neonCyan
            case .c: return .yellow
            case .d, .f: return .red
            }
        } else if isCurrent {
            return GameTheme.neonOrange
        } else {
            return Color.white.opacity(0.12)
        }
    }
}
