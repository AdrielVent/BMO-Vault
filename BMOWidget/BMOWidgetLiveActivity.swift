import ActivityKit
import WidgetKit
import SwiftUI

// MARK: - MiniBMOAttributes (widget-local copy)
// The main app target has an identical definition in BMO Vault/MiniBMOLiveActivity.swift.
// Each target compiles its own copy; ActivityKit matches them at runtime via the
// activityType string, so Live Activity updates round-trip correctly.
struct MiniBMOAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var title: String
        var artist: String
        var progress: Double
        var isPlaying: Bool

        init(title: String, artist: String = "", progress: Double, isPlaying: Bool) {
            self.title = title
            self.artist = artist
            self.progress = progress
            self.isPlaying = isPlaying
        }
    }

    var type: String

    init(type: String) {
        self.type = type
    }
}


// MARK: - Live Activity Widget
struct BMOWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MiniBMOAttributes.self) { context in
            // ── Lock Screen / Banner ──────────────────────────────────────
            HStack(spacing: 14) {
                // BMO face avatar
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(red: 0.71, green: 0.93, blue: 0.78))
                        .frame(width: 52, height: 52)

                    // Screen
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                        .frame(width: 36, height: 22)
                        .offset(y: -4)

                    // Eyes
                    HStack(spacing: 6) {
                        Circle().fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                            .frame(width: 7, height: 7)
                        Circle().fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                            .frame(width: 7, height: 7)
                    }
                    .offset(y: -6)

                    // Mouth
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                        .frame(width: 14, height: 3)
                        .offset(y: 2)
                }

                // Track info + progress
                VStack(alignment: .leading, spacing: 5) {
                    Text(context.state.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Text(context.state.artist.isEmpty ? "BMO Vault" : context.state.artist)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(1)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.2))
                                .frame(height: 3)
                            Capsule()
                                .fill(Color(red: 1, green: 0.84, blue: 0))
                                .frame(width: geo.size.width * CGFloat(context.state.progress), height: 3)
                        }
                    }
                    .frame(height: 3)
                }

                Spacer()

                // Play / Pause indicator
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Color(red: 1, green: 0.84, blue: 0))
                    .symbolEffect(.variableColor, isActive: context.state.isPlaying)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color(red: 0.10, green: 0.10, blue: 0.12))
            .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded
                DynamicIslandExpandedRegion(.leading) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(red: 0.71, green: 0.93, blue: 0.78))
                            .frame(width: 38, height: 38)
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Circle().fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                                    .frame(width: 5, height: 5)
                                Circle().fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                                    .frame(width: 5, height: 5)
                            }
                            RoundedRectangle(cornerRadius: 1)
                                .fill(Color(red: 0.18, green: 0.53, blue: 0.93))
                                .frame(width: 10, height: 2)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .foregroundColor(Color(red: 1, green: 0.84, blue: 0))
                        .font(.system(size: 14, weight: .bold))
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 4) {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.2)).frame(height: 3)
                                Capsule()
                                    .fill(Color(red: 1, green: 0.84, blue: 0))
                                    .frame(width: geo.size.width * CGFloat(context.state.progress), height: 3)
                            }
                        }
                        .frame(height: 3)
                        .padding(.horizontal, 4)
                    }
                }
            } compactLeading: {
                ZStack {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(red: 0.71, green: 0.93, blue: 0.78))
                        .frame(width: 22, height: 22)
                    VStack(spacing: 1) {
                        HStack(spacing: 2) {
                            Circle().fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                                .frame(width: 4, height: 4)
                            Circle().fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                                .frame(width: 4, height: 4)
                        }
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                            .frame(width: 7, height: 1.5)
                    }
                }
            } compactTrailing: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundColor(Color(red: 1, green: 0.84, blue: 0))
                    .font(.system(size: 12, weight: .bold))
            } minimal: {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.71, green: 0.93, blue: 0.78))
                        .frame(width: 22, height: 22)
                    HStack(spacing: 2) {
                        Circle().fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                            .frame(width: 3.5, height: 3.5)
                        Circle().fill(Color(red: 0.02, green: 0.17, blue: 0.14))
                            .frame(width: 3.5, height: 3.5)
                    }
                    .offset(y: -1)
                }
            }
        }
    }
}
