import AVFoundation
import Observation

// MARK: - EQ Preset Model

/// A named set of dB gains for the 5-band parametric EQ.
struct EQPreset: Identifiable, Equatable {
    /// Stable string ID (also used as storage key).
    let id: String
    let displayName: String
    let description: String
    /// Per-band gains in dB: [SubBass, Bass, Mid, Presence, Treble]
    let gains: [Float]  // count must equal BMOEQEngine.bandCount

    static let all: [EQPreset] = [
        EQPreset(id: "Clean",       displayName: "Clean",        description: "Original sound, no processing",          gains: [ 0,  0,  0,  0,  0]),
        EQPreset(id: "VoiceBoost",  displayName: "Voice Boost",  description: "Makes speech easier to hear",            gains: [-2, -1, +4, +5, +3]),
        EQPreset(id: "BassReducer", displayName: "Bass Reducer", description: "Tames bass-heavy content",               gains: [-6, -4,  0, +1, +2]),
        EQPreset(id: "NightMode",   displayName: "Night Mode",   description: "Softer, even listening at low volumes",  gains: [-3, +2, +1, -1, -4]),
        EQPreset(id: "CarMode",     displayName: "Car Mode",     description: "Cuts road noise, lifts voices",          gains: [-4, -2, +3, +6, +2]),
        EQPreset(id: "LoudFix",     displayName: "Loud Fix",     description: "Tones down harsh-sounding content",     gains: [ 0, +2, -2, -5, -4]),
        EQPreset(id: "BassBoost",   displayName: "Bass Boost",   description: "Extra punch and warmth for music",       gains: [+6, +4,  0, -1, -1]),
        EQPreset(id: "Podcast",     displayName: "Podcast",      description: "Warm vocal clarity, reduced sibilance", gains: [-2, +1, +3, +2, -2]),
    ]

    static let `default` = EQPreset.all[0]  // "Clean"
}

// MARK: - EQ Band Descriptor

struct EQBandDescriptor {
    let frequency: Float           // Hz
    let bandwidth: Float           // octaves (used only for parametric bands)
    let filterType: AVAudioUnitEQFilterType
    let label: String
}

// MARK: - Thread-safe smoothed gain storage

/// Holds per-band target gains (written on the main thread) and provides
/// smoothed gain values for the Core Audio render thread.
///
/// Smoothing strategy: on each render callback, `read(smoothed:sampleRate:)`
/// linearly interpolates each band's *current* value toward its *target* value
/// over `kSmoothingDurationSeconds`. This prevents abrupt coefficient changes
/// that cause audible clicks and buzzing when presets are switched.
final class EQGainBox {
    // Number of EQ bands (must match BMOEQEngine.bandCount).
    private let bandCount: Int
    // How long (in seconds) to ramp from current → target gain.
    private static let kSmoothingDurationSeconds: Float = 0.030  // 30 ms

    private let lock = NSLock()
    // Target gains — written from the main thread on every preset/slider change.
    private var _targetGains: [Float]
    // Current (smoothed) gains — maintained entirely on the render thread.
    // Do NOT read/write _currentGains outside of the render callback.
    private var _currentGains: [Float]

    init(gains: [Float]) {
        self.bandCount = gains.count
        self._targetGains  = gains
        self._currentGains = gains  // start with no ramp needed
    }

    // MARK: Main-thread write
    /// Sets new target gains. The render thread will interpolate toward them.
    func write(_ gains: [Float]) {
        lock.lock(); defer { lock.unlock() }
        _targetGains = gains
    }

    // MARK: Render-thread read (smoothed)
    /// Returns smoothed gains, advancing the interpolation state by `frameCount` frames.
    /// Call ONLY from the Core Audio real-time render thread.
    func read(frameCount: Int, sampleRate: Float) -> [Float] {
        // Snapshot targets under lock (brief, contention is microseconds).
        lock.lock()
        let targets = _targetGains
        lock.unlock()

        let alpha: Float
        if sampleRate > 0 && frameCount > 0 {
            let smoothFrames = Self.kSmoothingDurationSeconds * sampleRate
            alpha = Float(frameCount) / max(smoothFrames, Float(frameCount))
        } else {
            alpha = 1.0  // degenerate: instant switch
        }
        let clampedAlpha = min(max(alpha, 0), 1)

        for i in 0..<min(bandCount, targets.count) {
            _currentGains[i] += (_targetGains[i] - _currentGains[i]) * clampedAlpha
        }
        return _currentGains
    }
}

// MARK: - BMOEQEngine

/// Owns the real-time EQ graph.
///
/// Architecture:
///  • An `AVMutableAudioMix` with an `MTAudioProcessingTap` is installed on
///    each `AVPlayerItem`. The tap intercepts decoded PCM on the Core Audio
///    render thread and applies per-band biquad filters (Audio EQ Cookbook).
///  • Gain changes are propagated through `EQGainBox`, which smoothly
///    interpolates to target values over ~30 ms, eliminating click/buzz artifacts.
///  • Per-band, per-channel biquad state (w1/w2) is stored in `TapContext`
///    and persists across render callbacks, preventing discontinuities.
@Observable
@MainActor
final class BMOEQEngine {

    // MARK: Shared instance
    static let shared = BMOEQEngine()

    // MARK: Band configuration (constant, nonisolated — safe from any thread)
    static let bandCount = 5
    nonisolated static let bandDescriptors: [EQBandDescriptor] = [
        EQBandDescriptor(frequency:    60, bandwidth: 1.0, filterType: .lowShelf,   label: "Sub-Bass"),
        EQBandDescriptor(frequency:   250, bandwidth: 1.0, filterType: .parametric, label: "Bass"),
        EQBandDescriptor(frequency: 1_000, bandwidth: 1.0, filterType: .parametric, label: "Mid"),
        EQBandDescriptor(frequency: 4_000, bandwidth: 1.0, filterType: .parametric, label: "Presence"),
        EQBandDescriptor(frequency:12_000, bandwidth: 1.0, filterType: .highShelf,  label: "Treble"),
    ]

    /// Convenience alias for SwiftUI layer.
    static var bands: [EQBandDescriptor] { bandDescriptors }

    // MARK: Observable state

    /// The currently-active preset, or `nil` when bands are in a custom state.
    private(set) var activePreset: EQPreset? = .default

    /// Per-band gain values (dB). Setting this updates the render thread smoothly.
    var bandGains: [Float] {
        didSet {
            gainBox.write(bandGains)
            _syncGainsToUINode(bandGains)
            activePreset = EQPreset.all.first { $0.gains == bandGains }
            persistGains()
        }
    }

    // MARK: Audio graph (UI / persistence only — not on the hot path)
    /// Used only for persisting band configuration; the MTAudioProcessingTap
    /// does all actual DSP via inline biquad math.
    let eqNode: AVAudioUnitEQ

    // MARK: Internals
    /// Shared with the C tap callback (via Unmanaged reference).
    let gainBox: EQGainBox

    private var tapContext: TapContext?
    private var currentItem: AVPlayerItem?

    // MARK: Init
    private init() {
        let count = Self.bandCount
        self.eqNode = AVAudioUnitEQ(numberOfBands: count)

        let saved = Self.loadPersistedGains(count: count)
        self.gainBox   = EQGainBox(gains: saved)
        self.bandGains = saved

        // Configure AVAudioUnitEQ bands (UI reflection / logging only).
        for (i, d) in Self.bandDescriptors.enumerated() {
            let b = eqNode.bands[i]
            b.filterType = d.filterType
            b.frequency  = d.frequency
            b.bandwidth  = d.bandwidth
            b.bypass     = false
            b.gain       = saved[i]
        }
    }

    // MARK: Preset API

    /// Applies a named preset. The change is smoothly ramped on the render thread.
    func applyPreset(_ preset: EQPreset) {
        guard preset.gains.count == Self.bandCount else { return }
        activePreset = preset
        let g = preset.gains
        gainBox.write(g)
        _syncGainsToUINode(g)
        // Assign directly to avoid re-triggering the didSet preset-detection:
        bandGains = g
        persistGains()
    }

    // MARK: Attach / Detach

    /// Install the EQ tap on a new `AVPlayerItem`.
    /// Call this each time `AVPlayer` loads a new item.
    func attach(to playerItem: AVPlayerItem?) {
        detachCurrentTap()
        guard let playerItem else { return }
        currentItem = playerItem

        // Run entirely on the @MainActor — `AVAssetTrack` is non-Sendable and
        // must not cross actor boundaries.
        Task { @MainActor [weak self] in
            guard let self, self.currentItem === playerItem else { return }
            let asset = playerItem.asset
            _ = try? await asset.load(.tracks)
            let tracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
            guard let track = tracks.first else { return }
            guard self.currentItem === playerItem else { return }
            self.installTap(on: track, for: playerItem)
        }
    }

    // MARK: Private – tap installation

    private func installTap(on track: AVAssetTrack, for item: AVPlayerItem) {
        let ctx = TapContext(gainBox: gainBox, bandCount: Self.bandCount)
        self.tapContext = ctx

        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: UnsafeMutableRawPointer(Unmanaged.passRetained(ctx).toOpaque()),
            init: bmoTapInit,
            finalize: bmoTapFinalize,
            prepare: bmoTapPrepare,
            unprepare: bmoTapUnprepare,
            process: bmoTapProcess
        )

        var tapOut: MTAudioProcessingTap?
        let status = MTAudioProcessingTapCreate(
            kCFAllocatorDefault,
            &callbacks,
            kMTAudioProcessingTapCreationFlag_PostEffects,
            &tapOut
        )

        guard status == noErr, let tap = tapOut else {
            print("[BMOEQEngine] MTAudioProcessingTapCreate failed: \(status)")
            return
        }

        // Retain an extra reference so the tap stays alive for the TapContext's lifetime.
        // AVMutableAudioMixInputParameters holds one reference; this is the second.
        ctx.tapRetained = Unmanaged.passRetained(tap)

        let params = AVMutableAudioMixInputParameters(track: track)
        params.audioTapProcessor = tap

        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]
        item.audioMix = mix
    }

    private func detachCurrentTap() {
        currentItem?.audioMix = nil
        tapContext = nil
        currentItem = nil
    }

    // MARK: Private – UI node sync

    private func _syncGainsToUINode(_ gains: [Float]) {
        for (i, gain) in gains.enumerated() {
            guard i < eqNode.bands.count else { break }
            eqNode.bands[i].gain = max(-24, min(24, gain))
        }
    }

    // MARK: Private – persistence

    private static let gainKey = "bmo_eq_band_gains_v2"

    private static func loadPersistedGains(count: Int) -> [Float] {
        if let stored = UserDefaults.standard.array(forKey: gainKey) as? [Float],
           stored.count == count { return stored }
        return Array(repeating: 0, count: count)
    }

    private func persistGains() {
        UserDefaults.standard.set(bandGains, forKey: Self.gainKey)
    }
}

// MARK: - TapContext

/// Heap box kept alive by `Unmanaged.passRetained` for the lifetime of the tap.
/// Owns per-band biquad filter state so it persists across render callbacks —
/// this is what prevents clicks at render-buffer boundaries.
final class TapContext {
    let gainBox: EQGainBox
    var tapRetained: Unmanaged<MTAudioProcessingTap>?

    /// Set in `prepare`; used for accurate biquad coefficient calculation.
    var sampleRate: Float = 44_100
    var channelCount: Int = 2

    /// Per-band, per-channel biquad state vectors [band][channel] → (w1, w2).
    /// Persisting these across render callbacks is what prevents discontinuity buzzing.
    var biquadState: [[(w1: Float, w2: Float)]]  // [bandIndex][channelIndex]

    init(gainBox: EQGainBox, bandCount: Int) {
        self.gainBox     = gainBox
        self.biquadState = Array(
            repeating: Array(repeating: (w1: Float(0), w2: Float(0)), count: 8),  // max 8 channels
            count: bandCount
        )
    }

    /// Resets all biquad state — called when sample rate changes or on prepare.
    func resetBiquadState() {
        for b in biquadState.indices {
            for c in biquadState[b].indices {
                biquadState[b][c] = (0, 0)
            }
        }
    }
}

// MARK: - C Tap Callbacks

private let bmoTapInit: MTAudioProcessingTapInitCallback = { _, clientInfo, tapStorageOut in
    tapStorageOut.pointee = clientInfo
}

private let bmoTapFinalize: MTAudioProcessingTapFinalizeCallback = { tap in
    Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
}

private let bmoTapPrepare: MTAudioProcessingTapPrepareCallback = { tap, _, processingFormat in
    let ctx = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap))
        .takeUnretainedValue()
    let asbd = processingFormat.pointee
    if asbd.mSampleRate > 0 {
        let newRate = Float(asbd.mSampleRate)
        if newRate != ctx.sampleRate {
            ctx.sampleRate = newRate
            // Reset filter state when sample rate changes to avoid glitches.
            ctx.resetBiquadState()
        }
    }
    ctx.channelCount = Int(asbd.mChannelsPerFrame)
}

private let bmoTapUnprepare: MTAudioProcessingTapUnprepareCallback = { tap in
    // Reset biquad state on unprepare so the next prepare starts clean.
    let ctx = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap))
        .takeUnretainedValue()
    ctx.resetBiquadState()
}

/// Hot path — Core Audio real-time render thread.
/// Pulls PCM, reads smoothed gains, and applies stateful biquad filters in-place.
private let bmoTapProcess: MTAudioProcessingTapProcessCallback = {
    tap, numberFrames, _, bufferListInOut, numberFramesOut, flagsOut in

    MTAudioProcessingTapGetSourceAudio(tap, numberFrames, bufferListInOut, flagsOut, nil, numberFramesOut)

    let ctx = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap))
        .takeUnretainedValue()

    let frameCount    = Int(numberFrames)
    let sampleRate    = ctx.sampleRate
    let descriptors   = BMOEQEngine.bandDescriptors  // nonisolated static constant

    // Obtain smoothed gains for this render quantum.
    let gains = ctx.gainBox.read(frameCount: frameCount, sampleRate: sampleRate)

    let abl = UnsafeMutableAudioBufferListPointer(bufferListInOut)
    guard let firstBuf = abl.first, let rawData = firstBuf.mData else { return }

    let channelCount = Int(firstBuf.mNumberChannels)
    let samples = rawData.bindMemory(to: Float.self, capacity: frameCount * channelCount)

    for (bandIdx, descriptor) in descriptors.enumerated() {
        let gainDB = bandIdx < gains.count ? gains[bandIdx] : 0
        guard abs(gainDB) > 0.01 else {
            // Gain is ~unity — clear state to avoid stale history on next non-unity render.
            if bandIdx < ctx.biquadState.count {
                for ch in 0..<min(channelCount, ctx.biquadState[bandIdx].count) {
                    ctx.biquadState[bandIdx][ch] = (0, 0)
                }
            }
            continue
        }

        applyBiquadInPlace(
            samples:      samples,
            frameCount:   frameCount,
            channelCount: channelCount,
            gainDB:       gainDB,
            frequency:    descriptor.frequency,
            sampleRate:   sampleRate,
            filterType:   descriptor.filterType,
            state:        &ctx.biquadState[bandIdx]
        )
    }
}

// MARK: - Biquad DSP (Audio EQ Cookbook)

/// Stateful DF-II transposed biquad applied in-place to interleaved Float32 PCM.
/// State (w1, w2) persists across calls, preventing discontinuity artifacts.
///
/// Parameters follow the Audio EQ Cookbook by Robert Bristow-Johnson.
private func applyBiquadInPlace(
    samples:      UnsafeMutablePointer<Float>,
    frameCount:   Int,
    channelCount: Int,
    gainDB:       Float,
    frequency:    Float,
    sampleRate:   Float,
    filterType:   AVAudioUnitEQFilterType,
    state:        inout [(w1: Float, w2: Float)]  // [channelIndex]
) {
    let A     = pow(10.0, gainDB / 40.0)  // amplitude (half-gain linear)
    let w0    = 2.0 * Float.pi * frequency / sampleRate
    let cosW0 = cos(w0)
    let sinW0 = sin(w0)
    let sqrtA = sqrt(A)
    let S: Float = 1.0  // shelf slope

    var b0: Float, b1: Float, b2: Float
    var a0: Float, a1: Float, a2: Float

    switch filterType {
    case .lowShelf:
        let alpha = sinW0 / 2.0 * sqrt((A + 1.0/A) * (1.0/S - 1.0) + 2.0)
        b0 =     A * ((A+1) - (A-1)*cosW0 + 2*sqrtA*alpha)
        b1 = 2 * A * ((A-1) - (A+1)*cosW0)
        b2 =     A * ((A+1) - (A-1)*cosW0 - 2*sqrtA*alpha)
        a0 =         (A+1) + (A-1)*cosW0  + 2*sqrtA*alpha
        a1 =    -2 * ((A-1) + (A+1)*cosW0)
        a2 =         (A+1) + (A-1)*cosW0  - 2*sqrtA*alpha

    case .highShelf:
        let alpha = sinW0 / 2.0 * sqrt((A + 1.0/A) * (1.0/S - 1.0) + 2.0)
        b0 =     A * ((A+1) + (A-1)*cosW0 + 2*sqrtA*alpha)
        b1 =    -2 * A * ((A-1) + (A+1)*cosW0)
        b2 =     A * ((A+1) + (A-1)*cosW0 - 2*sqrtA*alpha)
        a0 =         (A+1) - (A-1)*cosW0  + 2*sqrtA*alpha
        a1 =     2 * ((A-1) - (A+1)*cosW0)
        a2 =         (A+1) - (A-1)*cosW0  - 2*sqrtA*alpha

    default:  // .parametric / peaking EQ
        let BW: Float = 1.0
        let alpha = sinW0 * sinh(log(2) / 2 * BW * w0 / sinW0)
        b0 =  1 + alpha * A
        b1 = -2 * cosW0
        b2 =  1 - alpha * A
        a0 =  1 + alpha / A
        a1 = -2 * cosW0
        a2 =  1 - alpha / A
    }

    guard a0 != 0 else { return }
    let ib0 = b0/a0, ib1 = b1/a0, ib2 = b2/a0
    let ia1 = a1/a0, ia2 = a2/a0

    // Apply DF-II transposed biquad, per channel, with persistent state.
    let maxCh = min(channelCount, state.count)
    for ch in 0..<maxCh {
        var w1 = state[ch].w1
        var w2 = state[ch].w2
        var i  = ch
        while i < frameCount * channelCount {
            let x  = samples[i]
            let y  = ib0*x + w1
            w1     = ib1*x - ia1*y + w2
            w2     = ib2*x - ia2*y
            samples[i] = y
            i += channelCount
        }
        state[ch] = (w1, w2)  // persist for next render callback
    }
}
