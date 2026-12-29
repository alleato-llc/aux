@testable import AuxLib
import Foundation
import Testing
@testable import Tint

private let capturesFolder = ProcessInfo.processInfo.environment["AUX_CAPTURES"]

/// Draws the landing page's pictures of aux: see site/scripts/captures.py, which runs
/// this with a library and a tune. It does nothing in an ordinary test run.
@Suite(.serialized, .enabled(if: capturesFolder != nil))
struct SiteCaptures {
    private struct Scene: Encodable {
        let columns: Int, every: Int, frames: [String]
    }

    /// Frames of a moving picture are a tenth of a second apart. The disc has as many as
    /// one turn takes, so it goes round without a jump.
    @Test(arguments: [
        ("standard", "tracks, cover / spectrogram / player", 120, 34, 1),
        ("cover", "cover / spectrogram, now playing / progress, volume", 100, 36, 1),
        ("everything", "library, tracks, cover / spectrum, spectrum, disc / player", 120, 36, 1),
        ("spectrogram", "spectrogram", 48, 12, 1),
        ("spectrum", "spectrum", 48, 12, 50),
        ("scope", "scope", 48, 12, 50),
        ("disc", "disc", 48, 12, 18),
    ])
    func draw(name: String, layout: String, columns: Int, rows: Int, count: Int) throws {
        let folder = URL(filePath: try #require(capturesFolder))
        let library = try #require(ProcessInfo.processInfo.environment["AUX_CAPTURES_LIBRARY"])
        let state = PlayerState(
            albums: LibraryIndex.scan(directory: URL(filePath: library)), layout: try PanelLayout(layout))
        // Playing has to start for there to be something playing, but not be heard.
        state.player.volume = 0
        for _ in 0..<4 { state.moveDown() }
        state.focusRight()
        for _ in 0..<2 { state.moveDown() }
        state.playSelected()
        state.player.pause()
        state.player.volume = 0.8
        state.artwork.want(state.selectedAlbum)
        for _ in 0..<100 where state.artwork.cover(for: state.playingAlbum) == nil { Thread.sleep(forTimeInterval: 0.05) }
        #expect(state.artwork.cover(for: state.playingAlbum) != nil)

        let samples = try Data(contentsOf: folder.appending(path: "tune.f32"))
            .withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        let start = 13 * 30
        var sent = 0
        var frames: [String] = []
        for tick in 0..<(start + count * 3) {
            let now = Double(tick) / 30
            while Double(sent) / 44_100 < now {
                state.sampleBuffer.write(Array(samples[sent..<sent + 4_410]))
                sent += 4_410
            }
            state.visualizer.advance(to: now, volume: 1, isPlaying: true)
            guard tick >= start, (tick - start) % 3 == 0 else { continue }
            state.player.seek(to: now)
            let area = Rect(x: 0, y: 0, width: columns, height: rows)
            var buffer = Buffer(area: area)
            AppRenderer.render(state: state, area: area, theme: state.theme, buffer: &buffer)
            frames.append(text(buffer))
        }
        try JSONEncoder().encode(Scene(columns: columns, every: 100, frames: frames))
            .write(to: folder.appending(path: "\(name).scene.json"))
    }

    private func text(_ buffer: Buffer) -> String {
        (0..<buffer.area.height).map { y in
            var line: [UInt8] = []
            var last: Tint.Style?
            for x in 0..<buffer.area.width {
                let cell = buffer[x, y]
                if cell.style != last {
                    cell.style.appendSequence(to: &line, depth: .trueColor)
                    last = cell.style
                }
                line += cell.character.utf8
            }
            return String(decoding: line, as: UTF8.self) + "\u{1B}[0m"
        }.joined(separator: "\n")
    }
}
