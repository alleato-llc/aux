@testable import AuxLib
import Foundation
import Testing

@Suite struct SpectrumAnalyzerTests {
    private func tone(_ frequency: Double, amplitude: Float = 1, for analyzer: SpectrumAnalyzer) -> [Float] {
        (0..<analyzer.windowSize).map {
            amplitude * Float(sin(2 * .pi * frequency * Double($0) / analyzer.sampleRate))
        }
    }

    @Test(arguments: [44_100.0, 48_000, 96_000], [60.0, 440, 1_000, 8_000])
    func aToneShowsAtItsPitch(rate: Double, frequency: Double) {
        let analyzer = SpectrumAnalyzer(sampleRate: rate)
        let levels = analyzer.levels(tone(frequency, for: analyzer))
        let loudest = levels.indices.max { levels[$0] < levels[$1] }!
        let shown = SpectrumAnalyzer.frequency(at: (Double(loudest) + 0.5) / Double(levels.count))
        #expect(abs(log2(shown / frequency)) < 0.15, "\(frequency) Hz showed at \(shown)")
    }

    @Test func aFullScaleToneFillsTheScale() {
        let analyzer = SpectrumAnalyzer(sampleRate: 48_000)
        #expect(analyzer.levels(tone(1_000, for: analyzer)).max()! > 0.97)
    }

    /// Bars used to be stretched so that the loudest always reached the top.
    @Test func quietIsLowerThanLoud() {
        let analyzer = SpectrumAnalyzer(sampleRate: 48_000)
        let loud = analyzer.levels(tone(1_000, amplitude: 0.5, for: analyzer)).max()!
        let quiet = analyzer.levels(tone(1_000, amplitude: 0.05, for: analyzer)).max()!
        #expect(abs((loud - quiet) - 20.0 / 72) < 0.02)
    }

    @Test func gainUndoesTheVolume() {
        let analyzer = SpectrumAnalyzer(sampleRate: 48_000)
        let full = analyzer.levels(tone(500, for: analyzer))
        let turnedDown = analyzer.levels(tone(500, amplitude: 0.25, for: analyzer), gain: 4)
        #expect(zip(full, turnedDown).allSatisfy { abs($0 - $1) < 0.01 })
    }

    @Test func silenceIsNothing() {
        let analyzer = SpectrumAnalyzer(sampleRate: 48_000)
        #expect(analyzer.levels([Float](repeating: 0, count: analyzer.windowSize)).allSatisfy { $0 == 0 })
    }

    @Test func positionAndFrequencyAreInverse() {
        for position in stride(from: 0.0, through: 1, by: 0.1) {
            #expect(abs(SpectrumAnalyzer.position(of: SpectrumAnalyzer.frequency(at: position)) - position) < 1e-9)
        }
    }

    @Test func resamplingKeepsTheLoudest() {
        #expect(SpectrumAnalyzer.resample([0, 1, 0.5, 0.2], to: 2) == [1, 0.5])
        #expect(SpectrumAnalyzer.resample([0.1, 0.9], to: 4) == [0.1, 0.1, 0.9, 0.9])
        #expect(SpectrumAnalyzer.resample([], to: 2) == [0, 0])
        #expect(SpectrumAnalyzer.resample([1], to: 0) == [])
    }
}
