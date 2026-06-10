import SwiftUI
import AVFoundation

public enum BMOFacialExpression {
    case idle, dancing, sleeping
}

@Observable @MainActor
public final class BMOFaceStateManager {
    public var eyeScaleX: CGFloat = 1.0
    public var eyeScaleY: CGFloat = 1.0
    public var mouthPathState: CGFloat = 0.0 // 0.0 = closed line, 1.0 = wide open
    public var facialExpression: BMOFacialExpression = .idle
    public var isLandscapePowerMode: Bool = false
    
    public init() {
        setupBatteryMonitoring()
    }
    
    private func setupBatteryMonitoring() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        checkBatteryState()
        
        NotificationCenter.default.addObserver(
            forName: UIDevice.batteryStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                PlaybackService.shared.faceStateManager.checkBatteryState()
            }
        }
    }
    
    public func checkBatteryState() {
        let state = UIDevice.current.batteryState
        self.isLandscapePowerMode = (state == .charging || state == .full)
    }
    
    /// Updates the mouth state based on raw audio buffer RMS
    public func updateFromAudioBuffer(rms: Float) {
        // Clamp and normalize RMS to a 0.0 - 1.0 scale
        let normalized = CGFloat(min(max(rms * 4.0, 0.0), 1.0))
        self.mouthPathState = normalized
    }
}

public struct BMOFaceEngineView: View {
    private var stateManager: BMOFaceStateManager
    
    // Pre-instantiated static paths for zero-allocation 120Hz vector redraws
    private static let baseEyePath: Path = {
        let rect = CGRect(x: -12, y: -20, width: 24, height: 40)
        return Path(roundedRect: rect, cornerRadius: 12)
    }()
    
    private static let closedMouthPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -30, y: 0))
        path.addQuadCurve(
            to: CGPoint(x: 30, y: 0),
            control: CGPoint(x: 0, y: 15)
        )
        return path
    }()
    
    private static let openMouthPath: Path = {
        let rect = CGRect(x: -30, y: -20, width: 60, height: 40)
        return Path(roundedRect: rect, cornerSize: CGSize(width: 15, height: 15))
    }()
    
    public init(stateManager: BMOFaceStateManager) {
        self.stateManager = stateManager
    }
    
    public var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            
            // Layout dimensions based on orientation
            let eyeSpacing: CGFloat = stateManager.isLandscapePowerMode ? 140 : 80
            let eyeYOffset: CGFloat = stateManager.isLandscapePowerMode ? -20 : -30
            let mouthYOffset: CGFloat = stateManager.isLandscapePowerMode ? 60 : 40
            
            // Draw Eyes
            let leftEyeCenter = CGPoint(x: center.x - eyeSpacing, y: center.y + eyeYOffset)
            let rightEyeCenter = CGPoint(x: center.x + eyeSpacing, y: center.y + eyeYOffset)
            
            drawEye(in: &context, center: leftEyeCenter)
            drawEye(in: &context, center: rightEyeCenter)
            
            // Draw Mouth
            let mouthCenter = CGPoint(x: center.x, y: center.y + mouthYOffset)
            drawMouth(in: &context, center: mouthCenter, openness: stateManager.mouthPathState)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.bmoScreenTeal)
        .animation(.snappy(duration: 0.15), value: stateManager.mouthPathState)
        .animation(.spring, value: stateManager.isLandscapePowerMode)
    }
    
    private func drawEye(in context: inout GraphicsContext, center: CGPoint) {
        var copy = context
        copy.translateBy(x: center.x, y: center.y)
        copy.scaleBy(x: stateManager.eyeScaleX, y: stateManager.eyeScaleY)
        copy.fill(Self.baseEyePath, with: .color(Color.bmoScreenInk))
    }
    
    private func drawMouth(in context: inout GraphicsContext, center: CGPoint, openness: CGFloat) {
        var copy = context
        copy.translateBy(x: center.x, y: center.y)
        
        if openness < 0.1 {
            // Closed smile
            copy.stroke(Self.closedMouthPath, with: .color(Color.bmoScreenInk), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        } else {
            // Open singing/talking mouth
            let currentScale = max(0.1, openness)
            copy.scaleBy(x: 1.0, y: currentScale)
            copy.fill(Self.openMouthPath, with: .color(Color.bmoScreenInk))
        }
    }
}

// MARK: - Color Extension
// Colors bmoScreenTeal and bmoScreenInk are now resolved from global extensions (Color+BMO.swift and Color+Theme.swift)

