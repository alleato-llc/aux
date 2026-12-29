@testable import AuxLib
import Dotterel
import Foundation
import Testing
import Tint

/// What the whole screen looks like, at sizes from tiny to huge.
@Suite struct ScreenTests {
    private func draw(_ state: PlayerState, _ width: Int, _ height: Int) -> [String] {
        let area = Rect(x: 0, y: 0, width: width, height: height)
        var buffer = Buffer(area: area)
        state.prepareFrame(at: 0)
        AppRenderer.render(state: state, area: area, theme: state.theme, buffer: &buffer)
        return buffer.allText()
    }

    private func library() -> PlayerState {
        PlayerState(albums: [
            TestData.makeAlbum(name: "First", artist: "Ann", trackCount: 4),
            TestData.makeAlbum(name: "Second", artist: "Ann", trackCount: 3),
            TestData.makeAlbum(name: "A Rather Long Name For An Album", artist: "Bob", trackCount: 40),
        ])
    }

    @Test func everySizeAndVisualizerDraws() {
        let state = library()
        state.playSelected()
        for _ in 0..<4 {
            for expanded in [false, true] {
                if expanded != state.isVisualizerExpanded { state.toggleExpandedVisualizer() }
                for width in [0, 1, 5, 13, 40, 71, 72, 90, 200] {
                    for height in [0, 1, 2, 3, 4, 6, 10, 16, 24, 60] { _ = draw(state, width, height) }
                }
            }
            state.cycleVisualizerMode()
        }
    }

    @Test func everyStepOfTheVolumeMovesItsBar() {
        let state = library()
        var bars: Set<String> = []
        for step in 0...20 {
            let line = draw(state, 120, 34).first { $0.contains("Vol ") } ?? ""
            #expect(line.contains(" \(100 - step * 5)%"))
            bars.insert(String(line.suffix(from: line.range(of: "Vol ")!.upperBound).prefix(10)))
            state.volumeDown()
        }
        #expect(bars.count == 21)
    }

    @Test func anArtistIsNamedOnceAboveTheirAlbums() {
        let rows = SidebarRenderer.rows(albums: library().albums, showing: [0, 1, 2])
        #expect(rows == [.artist("Ann"), .album(0), .album(1), .artist("Bob"), .album(2)])
    }

    @Test func showsTheAlbumWithItsCoverAndWhatIsNext() {
        let state = library()
        state.focusRight()
        state.playSelected()
        let text = draw(state, 120, 34).joined(separator: "\n")
        for expected in ["Tracks", "First", "▶", "Cover", "Spectrogram", "Next: Track 2"] {
            #expect(text.contains(expected), "\(expected)")
        }
    }

    @Test func theLibraryAndTheTracksTakeTurns() {
        let state = library()
        let library = draw(state, 120, 34).joined()
        #expect(library.contains("Library") && !library.contains("Tracks"))
        state.focusRight()
        let tracks = draw(state, 120, 34).joined()
        #expect(tracks.contains("Tracks") && !tracks.contains("Library"))
    }

    @Test func aNarrowWindowGivesTheListTheWholeWidth() {
        #expect(!draw(library(), 45, 30).joined().contains("Cover"))
    }

    @Test func theSelectedTrackStaysInView() {
        let state = library()
        state.moveDown()
        state.moveDown()
        state.focusRight()
        for _ in 0..<39 {
            state.moveDown()
            let track = state.selectedAlbum!.tracks[state.selectedTrackIndex].title
            #expect(draw(state, 100, 24).contains { $0.contains(track + " ") })
        }
    }

    @Test func searchingLeavesWhatIsPlayingInView() {
        let state = library()
        state.playSelected()
        state.startSearch()
        state.appendSearchChar("s")
        let text = draw(state, 100, 24).joined()
        #expect(text.contains("/ s█") && text.contains("Next: Track 2"))
    }

    @Test func longTextIsMarkedWhereItIsCut() {
        #expect("abcdef".fitted(6) == "abcdef")
        #expect("abcdef".fitted(4) == "abc…")
        #expect("abcdef".fitted(4, scrolledBy: 1) == "bcd…")
        #expect("abcdef".fitted(4, scrolledBy: 99) == "cdef")
        #expect("abcdef".fitted(0) == "")
    }

    @Test func progressMovesInEighths() {
        var buffer = Buffer(area: Rect(x: 0, y: 0, width: 4, height: 1))
        func bar(_ progress: Double) -> String {
            NowPlayingRenderer.renderProgress(progress, area: buffer.area, theme: PlayerTheme(), buffer: &buffer)
            return buffer.textAt(row: 0)
        }
        #expect(bar(0) == "    ")
        #expect(bar(0.5) == "██  ")
        #expect(bar(0.4) == "█▌  ")
        #expect(bar(1) == "████")
    }

    /// The label turns with the disc: after half a turn the cover is upside down.
    @Test func theLabelTurnsWithTheDisc() throws {
        let (red, blue) = (RGB(255, 0, 0), RGB(0, 0, 255))
        let cover = try Cover(Picture(width: 48, height: 48, rgba: (0..<48 * 48).flatMap { i in
            let color = i < 24 * 48 ? red : blue
            return [color.r, color.g, color.b, 255]
        }))
        let halfTurn = Double.pi / DiscRenderer.angularVelocity
        func top(at time: Double) -> RGB {
            DiscRenderer.labelColor(cover, dx: 0, dy: -5, labelRadius: 10, currentTime: time)
        }
        #expect(top(at: 0) == red)
        #expect(top(at: halfTurn) == blue)
        #expect(top(at: 2 * halfTurn) == red)
    }
}
