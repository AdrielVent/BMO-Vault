//
//  BMOWidget.swift
//  BMOWidget
//
//  "Now Playing" home-screen widget. Displays the current track title,
//  artist, and progress from the snapshot the app publishes through the
//  shared App Group whenever playback state changes.
//

import WidgetKit
import SwiftUI

// MARK: - Timeline

struct BMONowPlayingEntry: TimelineEntry {
    let date: Date
    let snapshot: NowPlayingSnapshot?

    static let placeholder = BMONowPlayingEntry(
        date: .now,
        snapshot: NowPlayingSnapshot(
            title: "Distant Lands",
            artist: "BMO",
            isPlaying: true,
            elapsedTime: 72,
            duration: 240
        )
    )
}

struct BMONowPlayingProvider: TimelineProvider {
    func placeholder(in context: Context) -> BMONowPlayingEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (BMONowPlayingEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
        } else {
            completion(BMONowPlayingEntry(date: .now, snapshot: NowPlayingSnapshot.load()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<BMONowPlayingEntry>) -> Void) {
        let now = Date()
        let snapshot = NowPlayingSnapshot.load()
        var entries = [BMONowPlayingEntry(date: now, snapshot: snapshot)]

        // When the track is expected to finish, fall back to the idle state
        // in case the app never publishes another snapshot.
        if let snapshot, snapshot.isPlaying {
            let end = snapshot.estimatedEndDate
            if end > now {
                entries.append(BMONowPlayingEntry(date: end, snapshot: nil))
            }
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

private enum BMOHomeWidgetStyle {
    static let accent = Color(red: 1, green: 0.84, blue: 0)
    static let faceTeal = Color(red: 0.71, green: 0.93, blue: 0.78)
    static let screenInk = Color(red: 0.02, green: 0.17, blue: 0.14)
    static let eyeBlue = Color(red: 0.18, green: 0.53, blue: 0.93)
    static let background = Color(red: 0.10, green: 0.10, blue: 0.12)
}

private struct BMOMiniFace: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(BMOHomeWidgetStyle.faceTeal)
                .frame(width: size, height: size)

            VStack(spacing: size * 0.08) {
                HStack(spacing: size * 0.14) {
                    Circle().fill(BMOHomeWidgetStyle.eyeBlue)
                        .frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(BMOHomeWidgetStyle.eyeBlue)
                        .frame(width: size * 0.12, height: size * 0.12)
                }
                RoundedRectangle(cornerRadius: size * 0.03)
                    .fill(BMOHomeWidgetStyle.eyeBlue)
                    .frame(width: size * 0.28, height: size * 0.05)
            }
        }
    }
}

struct BMOWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: BMONowPlayingEntry

    var body: some View {
        if let snapshot = entry.snapshot, !snapshot.title.isEmpty {
            nowPlayingView(snapshot)
        } else {
            idleView
        }
    }

    private func nowPlayingView(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 10) {
            HStack(spacing: 10) {
                BMOMiniFace(size: family == .systemSmall ? 30 : 38)

                if family != .systemSmall {
                    VStack(alignment: .leading, spacing: 2) {
                        titleText(snapshot)
                        artistText(snapshot)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: snapshot.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BMOHomeWidgetStyle.accent)
            }

            if family == .systemSmall {
                VStack(alignment: .leading, spacing: 2) {
                    titleText(snapshot)
                    artistText(snapshot)
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: snapshot.progress(at: entry.date))
                    .progressViewStyle(.linear)
                    .tint(BMOHomeWidgetStyle.accent)

                HStack {
                    Text(timeString(snapshot.elapsedTime))
                    Spacer()
                    Text(timeString(snapshot.duration))
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.6))
                .monospacedDigit()
            }
        }
        .widgetURL(URL(string: "bmovault://player"))
    }

    private var idleView: some View {
        VStack(spacing: 8) {
            BMOMiniFace(size: family == .systemSmall ? 40 : 48)

            Text("Nothing Playing")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)

            Text("Open BMO Vault to play")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(URL(string: "bmovault://library"))
    }

    private func titleText(_ snapshot: NowPlayingSnapshot) -> some View {
        Text(snapshot.title)
            .font(.system(size: family == .systemSmall ? 13 : 15, weight: .semibold))
            .foregroundColor(.white)
            .lineLimit(family == .systemSmall ? 2 : 1)
    }

    private func artistText(_ snapshot: NowPlayingSnapshot) -> some View {
        Text(snapshot.artist.isEmpty ? "BMO Vault" : snapshot.artist)
            .font(.system(size: family == .systemSmall ? 11 : 12))
            .foregroundColor(.white.opacity(0.65))
            .lineLimit(1)
    }

    private func timeString(_ value: TimeInterval) -> String {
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
}

// MARK: - Widget

struct BMOWidget: Widget {
    let kind: String = "BMOWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BMONowPlayingProvider()) { entry in
            BMOWidgetEntryView(entry: entry)
                .containerBackground(BMOHomeWidgetStyle.background, for: .widget)
        }
        .configurationDisplayName("Now Playing")
        .description("Shows what BMO Vault is currently playing.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    BMOWidget()
} timeline: {
    BMONowPlayingEntry.placeholder
    BMONowPlayingEntry(date: .now, snapshot: nil)
}
