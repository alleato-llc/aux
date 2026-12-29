import Foundation

/// Thread-safe circular buffer that stores the latest audio samples.
/// The audio tap writes into it; `VisualizerFeed` reads during render.
public final class SampleBuffer: @unchecked Sendable {
    private var samples: [Float]
    private var total = 0
    private let lock = NSLock()
    public let capacity: Int

    /// The default holds about two thirds of a second at 96 kHz: the tap delivers a
    /// tenth of a second at a time, and a frame looks back from inside that.
    public init(capacity: Int = 65_536) {
        self.capacity = capacity
        self.samples = [Float](repeating: 0, count: capacity)
    }

    /// How many samples have ever been written.
    public var written: Int { lock.withLock { total } }

    /// Called from the audio tap thread.
    public func write(_ newSamples: [Float]) {
        lock.withLock {
            for sample in newSamples {
                samples[total % capacity] = sample
                total += 1
            }
        }
    }

    /// The most recent `count` samples in chronological order.
    public func read(count: Int) -> [Float] {
        read(count: count, endingAt: written)
    }

    /// `count` samples up to the `end`th ever written, in chronological order.
    /// Anything no longer held, or not yet written, is silence.
    public func read(count: Int, endingAt end: Int) -> [Float] {
        lock.withLock {
            let held = max(0, total - capacity)..<total
            return (end - min(count, capacity)..<end).map {
                held.contains($0) ? samples[$0 % capacity] : 0
            }
        }
    }
}
