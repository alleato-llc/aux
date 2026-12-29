import Accelerate

/// Turns samples into loudness by pitch: `bandCount` bands, evenly spaced to the ear
/// from 40 Hz to 16 kHz, each 0 (silent) to 1 (as loud as it gets).
///
/// The scale is fixed, so a quiet passage looks quiet. It is in decibels, tilted up
/// by 3 dB an octave: music has that much less energy the higher it goes, and without
/// it treble barely shows.
public final class SpectrumAnalyzer {
    public static let bandCount = 256
    public static let frequencies: ClosedRange<Double> = 40...16_000
    private static let range: Float = 72 // dB from silent to full

    public let sampleRate: Double
    /// How many samples one spectrum looks at: about a twelfth of a second.
    public let windowSize: Int
    private let log2Size: vDSP_Length
    private let setup: FFTSetup
    private let window: [Float]
    private let bands: [(bins: ClosedRange<Float>, tilt: Float)]

    public init(sampleRate: Double) {
        self.sampleRate = sampleRate
        log2Size = vDSP_Length(log2(max(sampleRate, 8_000) * 0.085).rounded())
        let size = 1 << Int(log2Size)
        windowSize = size
        setup = vDSP_create_fftsetup(log2Size, FFTRadix(kFFTRadix2))!
        var window = [Float](repeating: 0, count: size)
        vDSP_hann_window(&window, vDSP_Length(size), Int32(vDSP_HANN_DENORM))
        self.window = window
        let last = Float(size / 2 - 1)
        bands = (0..<Self.bandCount).map { band in
            func bin(_ edge: Int) -> Float {
                min(Float(Self.frequency(at: Double(edge) / Double(Self.bandCount)) / sampleRate * Double(size)), last)
            }
            let middle = Self.frequency(at: (Double(band) + 0.5) / Double(Self.bandCount))
            return (bin(band)...bin(band + 1), 3 * Float(log2(middle / 1_000)))
        }
    }

    deinit { vDSP_destroy_fftsetup(setup) }

    /// The frequency a share of the way up the scale, and back.
    public static func frequency(at position: Double) -> Double {
        frequencies.lowerBound * pow(frequencies.upperBound / frequencies.lowerBound, position)
    }

    public static func position(of frequency: Double) -> Double {
        log(frequency / frequencies.lowerBound) / log(frequencies.upperBound / frequencies.lowerBound)
    }

    /// The loudness of each band in `windowSize` samples. `gain` undoes the volume
    /// control, which the samples have already been through.
    public func levels(_ samples: [Float], gain: Float = 1) -> [Float] {
        precondition(samples.count == windowSize)
        let half = windowSize / 2
        var windowed = [Float](repeating: 0, count: windowSize)
        vDSP_vmul(samples, 1, window, 1, &windowed, 1, vDSP_Length(windowSize))
        var real = [Float](repeating: 0, count: half)
        var imaginary = [Float](repeating: 0, count: half)
        var magnitudes = [Float](repeating: 0, count: half)
        real.withUnsafeMutableBufferPointer { real in
            imaginary.withUnsafeMutableBufferPointer { imaginary in
                var split = DSPSplitComplex(realp: real.baseAddress!, imagp: imaginary.baseAddress!)
                windowed.withUnsafeBytes {
                    vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                }
                vDSP_fft_zrip(setup, &split, 1, log2Size, FFTDirection(kFFTDirection_Forward))
                split.imagp[0] = 0 // holds the Nyquist bin, which no band reaches
                vDSP_zvabs(&split, 1, &magnitudes, 1, vDSP_Length(half))
            }
        }
        // vDSP doubles its results and the window halves them: a full-scale tone
        // comes out as half the window's size.
        let scale = gain * 2 / Float(windowSize)
        return bands.map { band in
            let decibels = 20 * log10(max(Self.peak(magnitudes, in: band.bins) * scale, 1e-9)) + band.tilt
            return min(max(1 + decibels / Self.range, 0), 1)
        }
    }

    /// The loudest bin in a range. Low bands are narrower than a bin, so they read
    /// between bins, which keeps the bass from turning into steps.
    static func peak(_ magnitudes: [Float], in bins: ClosedRange<Float>) -> Float {
        func value(_ position: Float) -> Float {
            let low = min(Int(position), magnitudes.count - 1)
            let high = min(low + 1, magnitudes.count - 1)
            let share = position - Float(low)
            return magnitudes[low] * (1 - share) + magnitudes[high] * share
        }
        var loudest = max(value(bins.lowerBound), value(bins.upperBound))
        let first = Int(bins.lowerBound.rounded(.up)), last = Int(bins.upperBound)
        if first <= last { loudest = max(loudest, magnitudes[first...min(last, magnitudes.count - 1)].max() ?? 0) }
        return loudest
    }

    /// The bands shared out over `count` columns or rows: the loudest where several
    /// fall on one, the nearest where one covers several.
    public static func resample(_ levels: [Float], to count: Int) -> [Float] {
        guard !levels.isEmpty else { return [Float](repeating: 0, count: max(count, 0)) }
        return (0..<max(count, 0)).map { i in
            let low = i * levels.count / count
            let high = max(low + 1, (i + 1) * levels.count / count)
            return levels[low..<high].max()!
        }
    }
}
