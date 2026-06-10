import ActivityKit
import AppIntents
import WidgetKit
import SwiftUI

// MARK: - MiniBMOAttributes (widget-local copy)
// The main app target has an identical definition in BMO Vault/MiniBMOLiveActivity.swift.
// Field names and types MUST stay in sync — ActivityKit matches them by their
// encoded representation, so Live Activity updates round-trip correctly.
struct MiniBMOAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var title: String
        var artist: String
        var progress: Double
        var isPlaying: Bool
        var elapsedTime: TimeInterval
        var duration: TimeInterval
        /// Anchor for auto-ticking timers: at `lastUpdated`, playback was
        /// exactly `elapsedTime` into the track.
        var lastUpdated: Date

        init(
            title: String,
            artist: String = "",
            progress: Double,
            isPlaying: Bool,
            elapsedTime: TimeInterval = 0,
            duration: TimeInterval = 0,
            lastUpdated: Date = Date()
        ) {
            self.title = title
            self.artist = artist
            self.progress = progress
            self.isPlaying = isPlaying
            self.elapsedTime = elapsedTime
            self.duration = duration
            self.lastUpdated = lastUpdated
        }

        /// The moment playback (virtually) started, given the anchor.
        var startDate: Date {
            lastUpdated.addingTimeInterval(-max(elapsedTime, 0))
        }

        /// The moment playback will end at 1x speed.
        var endDate: Date {
            startDate.addingTimeInterval(max(duration, elapsedTime, 1))
        }
    }

    var type: String

    init(type: String) {
        self.type = type
    }
}

// MARK: - Shared styling

private enum BMOWidgetStyle {
    static let accent = Color(red: 1, green: 0.84, blue: 0)
    static let faceTeal = Color(red: 0.71, green: 0.93, blue: 0.78)
    static let screenInk = Color(red: 0.02, green: 0.17, blue: 0.14)
    static let eyeBlue = Color(red: 0.18, green: 0.53, blue: 0.93)
    static let background = Color(red: 0.10, green: 0.10, blue: 0.12)
}

private func bmoTimeString(_ value: TimeInterval) -> String {
    guard value.isFinite, value > 0 else { return "0:00" }
    let total = Int(value.rounded())
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let seconds = total % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%d:%02d", minutes, seconds)
}

// MARK: - BMO face artwork

private struct BMOFaceArtwork: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(BMOWidgetStyle.faceTeal)
                .frame(width: size, height: size)

            VStack(spacing: size * 0.08) {
                HStack(spacing: size * 0.14) {
                    Circle().fill(BMOWidgetStyle.eyeBlue)
                        .frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(BMOWidgetStyle.eyeBlue)
                        .frame(width: size * 0.12, height: size * 0.12)
                }
                RoundedRectangle(cornerRadius: size * 0.03)
                    .fill(BMOWidgetStyle.eyeBlue)
                    .frame(width: size * 0.28, height: size * 0.05)
            }
        }
    }
}

// MARK: - Elapsed / remaining time labels

private struct BMOTimeLabels: View {
    let state: MiniBMOAttributes.ContentState

    var body: some View {
        HStack {
            if state.isPlaying {
                Text(timerInterval: state.startDate...state.endDate, countsDown: false)
                    .monospacedDigit()
                    .frame(maxWidth: 56, alignment: .leading)
            } else {
                Text(bmoTimeString(state.elapsedTime))
                    .monospacedDigit()
            }

            Spacer()

            if state.isPlaying {
                Text(timerInterval: state.startDate...state.endDate, countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 56, alignment: .trailing)
            } else {
                Text("-" + bmoTimeString(max(state.duration - state.elapsedTime, 0)))
                    .monospacedDigit()
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundColor(.white.opacity(0.6))
    }
}

// MARK: - Auto-advancing progress bar

private struct BMOProgressBar: View {
    let state: MiniBMOAttributes.ContentState

    var body: some View {
        Group {
            if state.isPlaying {
                ProgressView(timerInterval: state.startDate...state.endDate, countsDown: false) {
                } currentValueLabel: {
                }
            } else {
                ProgressView(value: min(max(state.progress, 0), 1))
            }
        }
        .progressViewStyle(.linear)
        .tint(BMOWidgetStyle.accent)
    }
}

// MARK: - Transport controls (Apple Music layout)

private struct BMOTransportControls: View {
    let isPlaying: Bool
    var compact = false

    private var sideSize: CGFloat { compact ? 18 : 22 }
    private var playSize: CGFloat { compact ? 36 : 44 }

    var body: some View {
        HStack {
            Button(intent: BMOPreviousTrackIntent()) {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: sideSize - 4, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: sideSize + 14, height: sideSize + 14)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(intent: BMOSkipBackward15Intent()) {
                Image(systemName: "gobackward.15")
                    .font(.system(size: sideSize, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: sideSize + 14, height: sideSize + 14)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(intent: BMOTogglePlayPauseIntent()) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: playSize * 0.42, weight: .bold))
                    .foregroundColor(BMOWidgetStyle.screenInk)
                    .frame(width: playSize, height: playSize)
                    .background(Circle().fill(BMOWidgetStyle.accent))
            }
            .buttonStyle(.plain)

            Spacer()

            Button(intent: BMOSkipForward15Intent()) {
                Image(systemName: "goforward.15")
                    .font(.system(size: sideSize, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: sideSize + 14, height: sideSize + 14)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(intent: BMONextTrackIntent()) {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: sideSize - 4, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: sideSize + 14, height: sideSize + 14)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Live Activity Widget

struct BMOWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MiniBMOAttributes.self) { context in
            // ── Lock Screen / Banner (Apple Music style) ──────────────────
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    BMOFaceArtwork(size: 52)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(context.state.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        Text(context.state.artist.isEmpty ? "BMO Vault" : context.state.artist)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }

                    Spacer()

                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(BMOWidgetStyle.accent)
                        .symbolEffect(.variableColor, isActive: context.state.isPlaying)
                }

                VStack(spacing: 4) {
                    BMOProgressBar(state: context.state)
                    BMOTimeLabels(state: context.state)
                }

                BMOTransportControls(isPlaying: context.state.isPlaying)
                    .padding(.horizontal, 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .activityBackgroundTint(BMOWidgetStyle.background)
            .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded
                DynamicIslandExpandedRegion(.leading) {
                    BMOFaceArtwork(size: 40)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(context.state.artist.isEmpty ? "BMO Vault" : context.state.artist)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .foregroundColor(BMOWidgetStyle.accent)
                        .font(.system(size: 14, weight: .bold))
                        .symbolEffect(.variableColor, isActive: context.state.isPlaying)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        BMOProgressBar(state: context.state)
                        BMOTimeLabels(state: context.state)
                        BMOTransportControls(isPlaying: context.state.isPlaying, compact: true)
                            .padding(.horizontal, 6)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                BMOFaceArtwork(size: 22)
            } compactTrailing: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundColor(BMOWidgetStyle.accent)
                    .font(.system(size: 12, weight: .bold))
            } minimal: {
                ZStack {
                    Circle()
                        .fill(BMOWidgetStyle.faceTeal)
                        .frame(width: 22, height: 22)
                    HStack(spacing: 2) {
                        Circle().fill(BMOWidgetStyle.screenInk)
                            .frame(width: 3.5, height: 3.5)
                        Circle().fill(BMOWidgetStyle.screenInk)
                            .frame(width: 3.5, height: 3.5)
                    }
                    .offset(y: -1)
                }
            }
        }
    }
}
