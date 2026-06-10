import Foundation
@preconcurrency import ActivityKit
import SwiftUI

// MARK: - Interface Manager

/// Unified interface to dispatch visual mood and playback state updates to the active Live Activity.
@MainActor
public final class BMOActivityManager {
    public static let shared = BMOActivityManager()
    
    private var currentActivity: Activity<MiniBMOAttributes>?
    
    private init() {}
    
    public func startActivity(trackTitle: String, isPlaying: Bool) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        
        let attributes = MiniBMOAttributes(type: "BMOPlay")
        let initialState = MiniBMOAttributes.ContentState(
            title: trackTitle,
            artist: "BMO Vault",
            progress: 0.0,
            isPlaying: isPlaying
        )
        
        do {
            if #available(iOS 16.2, *) {
                currentActivity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: initialState, staleDate: nil),
                    pushType: nil
                )
            } else {
                currentActivity = try Activity.request(
                    attributes: attributes,
                    contentState: initialState,
                    pushType: nil
                )
            }
        } catch {
            print("Failed to start activity: \(error.localizedDescription)")
        }
    }
    
    public func updateActivity(trackTitle: String, isPlaying: Bool, progress: Double) {
        Task { @MainActor in
            guard let activity = self.currentActivity else { return }
            let updatedState = MiniBMOAttributes.ContentState(
                title: trackTitle,
                artist: "BMO Vault",
                progress: progress,
                isPlaying: isPlaying
            )
            
            if #available(iOS 16.2, *) {
                await activity.update(ActivityContent(state: updatedState, staleDate: nil))
            } else {
                await activity.update(using: updatedState)
            }
        }
    }
    
    public func stopActivity() {
        Task { @MainActor in
            guard let activity = self.currentActivity else { return }
            if #available(iOS 16.2, *) {
                await activity.end(ActivityContent(state: activity.content.state, staleDate: nil), dismissalPolicy: .immediate)
            } else {
                await activity.end(using: activity.contentState, dismissalPolicy: .immediate)
            }
            self.currentActivity = nil
        }
    }
}
