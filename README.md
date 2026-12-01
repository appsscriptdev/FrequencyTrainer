# Frequency Trainer

An iOS and macOS ear-training application built in SwiftUI and `AVAudioEngine` for audio engineers, live sound techs, and mix/mastering engineers.

## Features

- **Real-Time Synthesis & DSP (`AVAudioEngine`)**:
  - Phase-continuous pure sine waves
  - Paul Kellet 7-pole `-3 dB/octave` pink noise generator
  - Robert Bristow-Johnson (RBJ) Peaking Parametric EQ and Band-Pass biquad filters
  - Live **A/B EQ Bypass** toggle (compare boosted pink noise against flat pink noise) and post-guess **3-way audition switcher** (*Actual Target* vs. *Your Guess* vs. *Flat Pink*)
- **25-Pitch Graded Challenge & Dynamic Difficulty (`Levels 1–10`)**:
  - Starts with pure sine waves at ISO octave centers and dynamically scales into band-pass pink noise, parametric EQ boosts (`+10 dB` down to subtle `+2.0 dB` micro boosts), narrower `Q` factors, and continuous `1 Hz` resolution based on your rolling octave accuracy.
  - Logarithmic octave scoring (`S`, `A+`, `A`, `B+`, `B`, `C`, `D`, `F`) alongside raw Hertz delta, cents error, percentage error, and per-band performance breakdown (*Sub-Bass* through *Brilliance/Air*).
- **Automatic Internal Speaker Sub-Bass Guard**:
  - Detects built-in iPhone/iPad and Mac speakers (`AVAudioSession` / `CoreAudio`) and automatically filters out inaudible sub-bass pitches (`< 85–100 Hz`), unlocking the full `20 Hz – 20 kHz` spectrum when headphones or studio monitors are connected.
- **Interactive Logarithmic Spectrum Analyzer**:
  - Drag directly across `20 Hz – 20 kHz`, tap ISO octave anchors, use fine `±Hz` / `±Octave` nudge controls, or type frequencies directly (`440`, `2.5k`, etc.).

## Requirements

- Xcode 15+
- iOS 17.0+ / macOS 14.0+

## Building & Running

1. Open `FrequencyTrainer.xcodeproj` in Xcode.
2. Select **My Mac** or an **iPhone / iPad** destination.
3. Press **Cmd + R** to build and run.
