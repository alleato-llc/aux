@testable import AuxLib
import Foundation
import Testing
import Tint

@Suite struct PanelLayoutTests {
    private let example = """
    # what I like
    album art
    spectrogram, now playing metadata
    progress bar, volume   # at the bottom
    """

    private func places(_ text: String, _ width: Int = 120, _ height: Int = 34) throws -> [Panel: Rect] {
        let placed = PanelPlacer.place(try PanelLayout(text), in: Rect(x: 0, y: 0, width: width, height: height))
        return Dictionary(uniqueKeysWithValues: placed.map { ($0.panel, $0.area) })
    }

    @Test func rowsOfPanels() throws {
        let layout = try PanelLayout(example)
        #expect(layout.rows == [[.cover], [.visualizer(.spectrogram), .nowPlaying], [.progress, .volume]])
        #expect(try PanelLayout("Cover/ Spectrogram ,NOW-PLAYING / progress,volume") == layout)
    }

    @Test(arguments: ["cover, volumn", "", "# nothing", "cover, , volume", "cover, tracks, cover",
                      "tracks, cover / cover, tracks", "cover / tracks / cover",
                      "tracks, cover / tracks, volume, volume"])
    func whatMakesNoSenseIsRefused(text: String) {
        #expect(throws: PanelLayout.Problem.self) { try PanelLayout(text) }
    }

    @Test func aMistakeIsNamed() {
        let problem = #expect(throws: PanelLayout.Problem.self) { try PanelLayout("cover, volumn") }
        #expect(problem?.description.contains("\"volumn\"") == true)
        #expect(problem?.description.contains("volume") == true)
    }

    @Test func namingAPanelAgainMakesItLarger() throws {
        let wide = try places("spectrogram, spectrogram, now playing / player")
        #expect(wide[.visualizer(.spectrogram)]?.width == 80)
        let tall = try places("tracks, library / tracks, cover")
        #expect(tall[.tracks]?.height == 34)
        #expect(tall[.library]?.height == 17)
    }

    /// No two panels on one another, and none outside the window, whatever its size.
    @Test(arguments: [
        "tracks, cover / spectrogram / player", "cover / spectrogram, now playing / progress, volume",
        "tracks, library / tracks, cover / spectrogram / player", "volume, progress / cover, tracks",
        "spectrum, disc, scope / library, tracks, cover / player", "progress", "cover", "volume",
    ])
    func panelsNeverOverlap(text: String) throws {
        for width in [1, 13, 45, 80, 121, 200] {
            for height in [1, 3, 7, 12, 19, 24, 50] {
                let window = Rect(x: 0, y: 0, width: width, height: height)
                var taken = Set<Int>()
                for (panel, area) in PanelPlacer.place(try PanelLayout(text), in: window) {
                    #expect(area.x >= 0 && area.y >= 0 && area.right <= width && area.bottom <= height)
                    for y in area.y..<area.bottom {
                        for x in area.x..<area.right {
                            #expect(taken.insert(y * width + x).inserted, "\(panel) at \(width)x\(height)")
                        }
                    }
                }
                if text.contains("player"), height >= 3 { #expect(taken.count == width * height) }
            }
        }
    }

    @Test func aCoverIsSquareAndTheListGetsTheRest() throws {
        let placed = try places("tracks, cover / player")
        let cover = try #require(placed[.cover])
        #expect(cover.width - 2 == (cover.height - 2) * 2)
        #expect(placed[.tracks]!.right == cover.x && cover.right == 120)
    }

    @Test func aFileIsUsedAndAMissingOneIsNot() throws {
        let directory = try TemporaryDirectory()
        let file = directory.url.appending(path: "layout")
        #expect(try PanelLayout.load(from: file) == .standard)
        try example.write(to: file, atomically: true, encoding: .utf8)
        #expect(try PanelLayout.load(from: file) == PanelLayout(example))
        try "cover, nonsense".write(to: file, atomically: true, encoding: .utf8)
        let problem = #expect(throws: PanelLayout.Problem.self) { try PanelLayout.load(from: file) }
        #expect(problem?.description.contains(file.path) == true)
    }

    @Test func thePartsOfThePlayerAreShown() throws {
        let state = PlayerState(albums: [TestData.makeAlbum(name: "First", artist: "Ann", trackCount: 3)],
                                layout: try PanelLayout(example))
        state.playSelected()
        let area = Rect(x: 0, y: 0, width: 100, height: 30)
        var buffer = Buffer(area: area)
        AppRenderer.render(state: state, area: area, theme: state.theme, buffer: &buffer)
        let text = buffer.allText()
        for expected in ["Cover", "Spectrogram", "Next: Track 2"] {
            #expect(text.contains { $0.contains(expected) }, "\(expected)")
        }
        #expect(text.last!.contains("0:00") && text.last!.contains("Vol") && text.last!.contains("100%"))
    }
}
