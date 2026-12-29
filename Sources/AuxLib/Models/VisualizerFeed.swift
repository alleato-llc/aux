import Foundation

/// What the visualizers draw, moved on once a frame. Renderers only read it.
///
/// Sound arrives a tenth of a second at a time, which would move everything in jerks.
/// The feed plays each delivery out at the speed it was recorded, so what is on
/// screen trails what is heard by up to that long.
public final class VisualizerFeed {
    /// Spectrogram columns recorded each second.
    static let columnsPerSecond = 15.0
    /// The most the spectrogram remembers: enough for a very wide window.
    static let history = 600

    public let samples: SampleBuffer
    private let outputRate: () -> Double
    private var analyzer: SpectrumAnalyzer
    private var lastTime: TimeInterval?
    /// The sample now being heard, as far as the screen is concerned.
    private var position = 0.0
    private var nextColumn = 0.0
    private var peakAges = [Double](repeating: 0, count: SpectrumAnalyzer.bandCount)

    /// Loudness by band, smoothed: quick to rise, slower to fall.
    public private(set) var levels = [Float](repeating: 0, count: SpectrumAnalyzer.bandCount)
    /// The highest each band has been lately.
    public private(set) var peaks = [Float](repeating: 0, count: SpectrumAnalyzer.bandCount)
    /// Loudness by band at moments in the past, oldest first.
    public private(set) var spectrogram: [[Float]] = []
    /// The samples under the needle, for the oscilloscope.
    public private(set) var waveform: [Float] = []

    /// - Parameter outputRate: The samples' rate, asked for when a track starts. It is
    ///   the output device's, not the file's, so it changes with the headphones.
    public init(samples: SampleBuffer, outputRate: @escaping () -> Double = { 44_100 }) {
        self.samples = samples
        self.outputRate = outputRate
        analyzer = SpectrumAnalyzer(sampleRate: 44_100)
    }

    /// Called when a track starts.
    public func restart() {
        let rate = outputRate()
        if rate > 0, rate != analyzer.sampleRate { analyzer = SpectrumAnalyzer(sampleRate: rate) }
    }

    /// Moves on to `now` (in seconds, from any clock).
    public func advance(to now: TimeInterval, volume: Float, isPlaying: Bool) {
        let elapsed = min(max(now - (lastTime ?? now), 0), 0.25)
        lastTime = now
        let rate = analyzer.sampleRate
        let written = Double(samples.written)
        position = min(position + elapsed * rate, written)
        // Far behind: after a pause, or a stall. Rejoin about one delivery back.
        if written - position > rate * 0.25 { position = written - rate * 0.1 }

        // The tap comes after the volume control. Turned down is not quiet music.
        let gain = volume > 0.01 ? 1 / volume : 0
        let heard = isPlaying && gain > 0
        waveform = heard ? samples.read(count: Int(rate * 0.023), endingAt: Int(position)) : []
        let now = heard ? spectrum(at: position, gain: gain) : nil
        settle(towards: now, elapsed: elapsed)

        guard heard else { return }
        let step = rate / Self.columnsPerSecond
        if abs(position - nextColumn) > step * 4 { nextColumn = position }
        while nextColumn <= position {
            spectrogram.append(spectrum(at: nextColumn, gain: gain))
            nextColumn += step
        }
        if spectrogram.count > Self.history { spectrogram.removeFirst(spectrogram.count - Self.history) }
    }

    private func spectrum(at position: Double, gain: Float) -> [Float] {
        analyzer.levels(samples.read(count: analyzer.windowSize, endingAt: Int(position)), gain: gain)
    }

    private func settle(towards target: [Float]?, elapsed: Double) {
        let rise = Float(1 - exp(-elapsed / 0.025))
        let fall = Float(elapsed * 1.4)
        for band in levels.indices {
            let goal = target?[band] ?? 0
            levels[band] = goal > levels[band]
                ? levels[band] + (goal - levels[band]) * rise
                : max(goal, levels[band] - fall)
            peakAges[band] += elapsed
            if levels[band] >= peaks[band] {
                peaks[band] = levels[band]
                peakAges[band] = 0
            } else if peakAges[band] > 0.5 {
                peaks[band] = max(levels[band], peaks[band] - Float(elapsed * 0.6))
            }
        }
    }
}
