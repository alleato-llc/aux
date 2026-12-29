@testable import AuxLib
import Foundation
import Testing

@Suite struct VisualizerFeedTests {
    private let rate = 44_100.0

    /// Plays a tone through a feed the way the tap delivers it, a tenth of a second at
    /// a time, and says what the feed looked like after each frame.
    private func run(
        seconds: Double, volume: Float = 1, isPlaying: Bool = true, _ frame: (VisualizerFeed) -> Void = { _ in }
    ) -> VisualizerFeed {
        let feed = VisualizerFeed(samples: SampleBuffer())
        let chunk = Int(rate / 10)
        var sent = 0
        for tick in 0..<Int(seconds * 30) {
            let now = Double(tick) / 30
            while Double(sent) / rate < now {
                feed.samples.write((sent..<sent + chunk).map {
                    volume * 0.5 * Float(sin(2 * .pi * 440 * Double($0) / rate))
                })
                sent += chunk
            }
            feed.advance(to: now, volume: volume, isPlaying: isPlaying)
            frame(feed)
        }
        return feed
    }

    /// Between two deliveries the waveform has to move on every frame.
    @Test func movesBetweenDeliveries() {
        var last: [Float] = []
        var still = 0, frames = 0
        _ = run(seconds: 2) { feed in
            frames += 1
            if frames > 15, feed.waveform == last { still += 1 }
            last = feed.waveform
        }
        #expect(still <= 3, "\(still) of \(frames) frames did not move")
    }

    @Test func recordsTheSpectrogramAtASteadyRate() {
        let columns = run(seconds: 4).spectrogram.count
        #expect((52...62).contains(columns), "\(columns)")
    }

    @Test func theSpectrogramForgets() {
        let feed = VisualizerFeed(samples: SampleBuffer())
        for tick in 0..<(VisualizerFeed.history + 200) {
            feed.samples.write([Float](repeating: 0.1, count: 2_940)) // one column's worth
            feed.advance(to: Double(tick) / 15, volume: 1, isPlaying: true)
        }
        #expect(feed.spectrogram.count == VisualizerFeed.history)
    }

    @Test func theVolumeControlDoesNotShrinkTheBars() {
        let full = run(seconds: 1).levels.max()!, low = run(seconds: 1, volume: 0.1).levels.max()!
        #expect(full > 0.5 && abs(full - low) < 0.02)
    }

    @Test func mutedShowsNothing() {
        #expect(run(seconds: 1, volume: 0).levels.allSatisfy { $0 == 0 })
    }

    @Test func barsFallAndTheSpectrogramStopsWhenPaused() {
        let feed = run(seconds: 1)
        let columns = feed.spectrogram.count
        #expect(feed.levels.max()! > 0.5)
        feed.advance(to: 1.1, volume: 1, isPlaying: false)
        #expect(feed.levels.max()! > 0.3, "falls, rather than vanishing")
        for tick in 0..<60 { feed.advance(to: 1.1 + Double(tick) / 30, volume: 1, isPlaying: false) }
        #expect(feed.levels.allSatisfy { $0 == 0 } && feed.peaks.allSatisfy { $0 == 0 })
        #expect(feed.spectrogram.count == columns)
    }

    @Test func peaksStayAboveBars() {
        _ = run(seconds: 1) { feed in
            #expect(zip(feed.peaks, feed.levels).allSatisfy { $0 >= $1 })
        }
    }
}
