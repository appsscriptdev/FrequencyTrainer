import SwiftUI

struct ControlDeckView: View {
    @ObservedObject var viewModel: TrainerViewModel
    @ObservedObject var audioEngine: AudioEngineManager
    @FocusState private var isHzFieldFocused: Bool

    var body: some View {
        VStack(spacing: 14) {
            // 1. Transport, A/B Reference & Volume Bar
            transportAndAuditionBar

            // 2. Post-submission result banner
            if let attempt = viewModel.latestAttempt, viewModel.hasSubmittedCurrentPitch {
                attemptFeedbackCard(attempt: attempt)
            }

            // 3. Direct Hertz Entry + Fine Nudge Controls
            hertzInputCard

            // 4. Primary Action Button (Submit Guess / Next Pitch)
            primaryActionButton
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    viewModel.applyTextFieldFrequency()
                    isHzFieldFocused = false
                }
                .font(GameTheme.subheadline(size: 14))
                .foregroundStyle(GameTheme.neonOrange)
            }
        }
        #endif
    }

    // MARK: - Transport & Audition Bar

    private var transportAndAuditionBar: some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    playAndABButtons
                    Spacer()
                    volumeSlider
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        playAndABButtons
                        Spacer()
                    }
                    HStack {
                        Text("VOLUME")
                            .font(GameTheme.badge(size: 10))
                            .foregroundStyle(.secondary)
                        volumeSlider
                    }
                }
            }

            // Post-Submission Ear-Training Comparison Switcher
            if viewModel.hasSubmittedCurrentPitch {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Text("COMPARE:")
                            .font(GameTheme.badge(size: 10))
                            .tracking(0.8)
                            .foregroundStyle(.secondary)

                        auditionButton(
                            title: "ACTUAL (\(ISOFrequencies.formatHz(viewModel.targetFrequency)))",
                            source: .target,
                            activeColor: GameTheme.neonGreen
                        )

                        auditionButton(
                            title: "YOUR GUESS (\(ISOFrequencies.formatHz(viewModel.guessedFrequency)))",
                            source: .userGuess,
                            activeColor: GameTheme.neonOrange
                        )

                        if viewModel.currentSignalMode.supportsABComparison {
                            auditionButton(
                                title: "FLAT PINK",
                                source: .flatPinkReference,
                                activeColor: GameTheme.neonPurple
                            )
                        }
                    }
                    .padding(8)
                }
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private var playAndABButtons: some View {
        // Play / Stop Button
        Button {
            audioEngine.togglePlayback()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: audioEngine.isPlaying ? "stop.fill" : "play.fill")
                    .font(.headline)
                Text(audioEngine.isPlaying ? "STOP AUDIO" : "PLAY SIGNAL")
                    .font(GameTheme.subheadline(size: 13))
                    .tracking(0.8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                audioEngine.isPlaying ? Color.red.opacity(0.85) : GameTheme.neonCyan,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .foregroundStyle(audioEngine.isPlaying ? .white : .black)
            .shadow(color: (audioEngine.isPlaying ? Color.red : GameTheme.neonCyan).opacity(0.35), radius: 6, y: 2)
        }
        .buttonStyle(.plain)

        // Pre-submission A/B Flat vs. EQ toggle (for Pink Noise EQ modes)
        if !viewModel.hasSubmittedCurrentPitch && viewModel.currentSignalMode.supportsABComparison {
            Button {
                audioEngine.toggleEQBypass()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: audioEngine.isEQBypassed ? "waveform.slash" : "slider.vertical.3")
                    Text(audioEngine.isEQBypassed
                         ? "B: FLAT PINK (REF)"
                         : String(format: "A: EQ BOOST (+%.1f dB)", viewModel.difficultyProfile.eqBoostDB))
                        .font(GameTheme.badge(size: 11))
                        .tracking(0.4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    audioEngine.isEQBypassed ? GameTheme.neonPurple.opacity(0.28) : GameTheme.neonOrange.opacity(0.22),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(audioEngine.isEQBypassed ? GameTheme.neonPurple : GameTheme.neonOrange, lineWidth: 1)
                )
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }

    private var volumeSlider: some View {
        HStack(spacing: 6) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: $audioEngine.masterVolume, in: 0.05...1.0)
                .frame(maxWidth: 110)
                .tint(GameTheme.neonCyan)
        }
    }

    private func auditionButton(title: String, source: AuditionSource, activeColor: Color) -> some View {
        let isSelected = audioEngine.currentAuditionSource == source
        return Button {
            audioEngine.setAuditionSource(source)
            if !audioEngine.isPlaying {
                audioEngine.startPlayback()
            }
        } label: {
            Text(title)
                .font(GameTheme.hudSmall(size: 10.5))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    isSelected ? activeColor : Color.white.opacity(0.08),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .black : .white)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Direct Hertz Input Card

    private var hertzInputCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LOCK IN FREQUENCY (HERTZ)")
                        .font(GameTheme.badge(size: 11))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                    Text("Type Hz (e.g. 440 or 2.5k), tap ISO anchors, or drag spectrum")
                        .font(GameTheme.body(size: 11.5))
                        .foregroundStyle(.secondary.opacity(0.85))
                }

                Spacer()

                // Direct numeric text entry
                HStack(spacing: 6) {
                    TextField("Hz", text: $viewModel.frequencyInputText, onEditingChanged: { editing in
                        viewModel.isEditingTextField = editing
                    })
                    .focused($isHzFieldFocused)
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    .submitLabel(.done)
                    #endif
                    .font(GameTheme.hudLarge(size: 20))
                    .multilineTextAlignment(.trailing)
                    .frame(width: 110)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(GameTheme.neonOrange.opacity(0.75), lineWidth: 1.2)
                    )
                    .foregroundStyle(GameTheme.neonOrange)
                    .disabled(viewModel.hasSubmittedCurrentPitch)
                    .onSubmit {
                        viewModel.applyTextFieldFrequency()
                    }

                    Text("Hz")
                        .font(GameTheme.hudMedium(size: 15))
                        .foregroundStyle(.secondary)
                }
            }

            // Fine Nudge Bar (2 rows of 4 on iPhone, 1 row of 8 on wide screens)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    octaveNudgeButtons
                    hzNudgeButtons
                }
                VStack(spacing: 6) {
                    HStack(spacing: 6) { octaveNudgeButtons }
                    HStack(spacing: 6) { hzNudgeButtons }
                }
            }
            .disabled(viewModel.hasSubmittedCurrentPitch)
        }
        .padding(12)
        .background(GameTheme.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var octaveNudgeButtons: some View {
        nudgeButton(label: "-1/3 Oct") { viewModel.nudgeFrequencyByOctaves(-1.0 / 3.0) }
        nudgeButton(label: "-1/12 Oct") { viewModel.nudgeFrequencyByOctaves(-1.0 / 12.0) }
        nudgeButton(label: "+1/12 Oct") { viewModel.nudgeFrequencyByOctaves(1.0 / 12.0) }
        nudgeButton(label: "+1/3 Oct") { viewModel.nudgeFrequencyByOctaves(1.0 / 3.0) }
    }

    @ViewBuilder
    private var hzNudgeButtons: some View {
        nudgeButton(label: "-10 Hz") { viewModel.nudgeFrequencyByHz(-10) }
        nudgeButton(label: "-1 Hz") { viewModel.nudgeFrequencyByHz(-1) }
        nudgeButton(label: "+1 Hz") { viewModel.nudgeFrequencyByHz(1) }
        nudgeButton(label: "+10 Hz") { viewModel.nudgeFrequencyByHz(10) }
    }

    private func nudgeButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(GameTheme.hudSmall(size: 11))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Pitch Attempt Feedback Card

    private func attemptFeedbackCard(attempt: PitchAttempt) -> some View {
        VStack(spacing: 10) {
            HStack {
                HStack(spacing: 10) {
                    Text(attempt.letterGrade.rawValue)
                        .font(GameTheme.heroTitle(size: 24))
                        .frame(width: 46, height: 46)
                        .background(gradeColor(attempt.letterGrade).opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(gradeColor(attempt.letterGrade))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(attempt.accuracyVerdict.uppercased())
                            .font(GameTheme.subheadline(size: 13))
                            .tracking(0.4)
                            .foregroundStyle(.white)
                        Text(String(format: "PITCH SCORE: %.1f / 100", attempt.score))
                            .font(GameTheme.hudSmall(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Dynamic difficulty change badge
                let diffDelta = viewModel.lastDifficultyDelta
                HStack(spacing: 4) {
                    Image(systemName: diffDelta >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    Text(String(format: "DIFF %@%.2f (LVL %d)",
                                diffDelta >= 0 ? "+" : "",
                                diffDelta,
                                viewModel.difficultyProfile.levelNumber))
                        .font(GameTheme.hudSmall(size: 10.5))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    (diffDelta >= 0 ? GameTheme.neonCyan : GameTheme.neonOrange).opacity(0.18),
                    in: Capsule()
                )
                .foregroundStyle(diffDelta >= 0 ? GameTheme.neonCyan : GameTheme.neonOrange)
            }

            Divider().overlay(Color.white.opacity(0.12))

            // Responsive 4-Metric Grid (2x2 on iPhone, 4 columns on Mac/iPad)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 145, maximum: 240), spacing: 10)],
                alignment: .leading,
                spacing: 10
            ) {
                metricCell(
                    title: "ACTUAL TARGET",
                    value: ISOFrequencies.formatHz(attempt.targetFrequency),
                    color: GameTheme.neonGreen
                )
                metricCell(
                    title: "YOUR GUESS",
                    value: ISOFrequencies.formatHz(attempt.guessedFrequency),
                    color: GameTheme.neonOrange
                )
                metricCell(
                    title: "HZ DELTA",
                    value: String(format: "%@%.1f Hz",
                                  attempt.signedHzDelta >= 0 ? "+" : "",
                                  attempt.signedHzDelta),
                    color: .white
                )
                metricCell(
                    title: "OCTAVE / % ERR",
                    value: String(format: "%.2f oct (%.1f%%)",
                                  attempt.absOctaveDelta,
                                  attempt.percentageError),
                    color: GameTheme.neonCyan
                )
            }
        }
        .padding(12)
        .background(
            Color(red: 0.08, green: 0.11, blue: 0.19),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(gradeColor(attempt.letterGrade).opacity(0.55), lineWidth: 1.4)
        )
    }

    private func metricCell(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(GameTheme.badge(size: 9))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text(value)
                .font(GameTheme.hudMedium(size: 13))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Primary Submit / Next Pitch Action Button

    private var primaryActionButton: some View {
        Button {
            isHzFieldFocused = false
            if !viewModel.hasSubmittedCurrentPitch {
                viewModel.submitGuess()
            } else {
                viewModel.advanceToNextPitch()
            }
        } label: {
            HStack(spacing: 10) {
                if !viewModel.hasSubmittedCurrentPitch {
                    Image(systemName: "checkmark.circle.fill")
                    Text("LOCK IN GUESS (\(ISOFrequencies.formatHz(viewModel.guessedFrequency)))")
                        .font(GameTheme.headline(size: 16))
                        .tracking(0.8)
                } else if viewModel.currentPitchIndex >= TrainerViewModel.pitchesPerSession {
                    Image(systemName: "flag.checkered.2.crossed")
                    Text("COMPLETE 25 PITCHES & VIEW FINAL GRADE")
                        .font(GameTheme.headline(size: 16))
                        .tracking(0.8)
                } else {
                    Image(systemName: "arrow.right.circle.fill")
                    Text("NEXT PITCH (\(viewModel.currentPitchIndex + 1) OF \(TrainerViewModel.pitchesPerSession))")
                        .font(GameTheme.headline(size: 16))
                        .tracking(0.8)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: viewModel.hasSubmittedCurrentPitch
                        ? [GameTheme.neonGreen, GameTheme.neonCyan]
                        : [GameTheme.neonOrange, Color(red: 0.98, green: 0.40, blue: 0.12)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .foregroundStyle(.black)
            .shadow(color: (viewModel.hasSubmittedCurrentPitch ? GameTheme.neonGreen : GameTheme.neonOrange).opacity(0.35), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func gradeColor(_ grade: LetterGrade) -> Color {
        switch grade {
        case .s, .aPlus, .a: return GameTheme.neonGreen
        case .bPlus, .b: return GameTheme.neonCyan
        case .c: return .yellow
        case .d, .f: return .red
        }
    }
}
