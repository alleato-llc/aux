@testable import AuxLib
import Dotterel
import Foundation
import LibAVKit
import Testing
import Tint

@Suite struct ArtworkTests {
    private func picture(_ colors: [RGB], side: Int = 40) throws -> Picture {
        try Picture(width: side, height: side, rgba: (0..<side * side).flatMap { i in
            let c = colors[i / side * colors.count / side]
            return [c.r, c.g, c.b, 255]
        })
    }

    @Test func theTintIsTheVividColor() throws {
        // Mostly gray, with a band of orange.
        let cover = try Cover(picture([RGB(90, 90, 90), RGB(90, 90, 90), RGB(230, 120, 20), RGB(20, 20, 20)]))
        let tint = try #require(cover.tint)
        #expect(tint.r > tint.g && tint.g > tint.b)
    }

    @Test func aGrayCoverHasNoTint() throws {
        #expect(try Cover(picture([RGB(0, 0, 0), RGB(128, 128, 128), RGB(250, 250, 250)])).tint == nil)
    }

    @Test func aCoverFitsItsBox() throws {
        let canvas = try #require(try Cover(picture([RGB(1, 2, 3)])).canvas(columns: 20, rows: 10))
        #expect(canvas.columns == 20 && canvas.rows == 10)
    }

    @Test func aCoverIsColoredDotsOnBlack() throws {
        let cover = try Cover(picture([RGB(250, 250, 250), RGB(200, 60, 40), RGB(0, 0, 0)]))
        let canvas = try #require(cover.canvas(columns: 24, rows: 12))
        #expect(canvas.cells.allSatisfy { $0.bg == RGB(0, 0, 0) })
        func dots(_ row: Int) -> Int {
            canvas.row(row).reduce(0) { $0 + ($1.scalar == " " ? 0 : ($1.scalar.value - 0x2800).nonzeroBitCount) }
        }
        // The brighter, the more dots.
        #expect(dots(1) > dots(6) && dots(6) > dots(10) && dots(10) == 0)
        let red = try #require(canvas.row(6).compactMap(\.fg).first)
        #expect(red.r > red.g && red.r > red.b)
    }

    @Test func aCoverCanBe200ColumnsWide() throws {
        let canvas = try #require(try Cover(picture([RGB(250, 250, 250)], side: 500)).canvas(columns: 200, rows: 100))
        #expect(canvas.columns == 200 && canvas.rows == 100)
    }

    /// Text and what is behind it, for every hue a cover can have.
    @Test func everyTintCanBeRead() {
        func contrast(_ a: Tint.Color, _ b: Tint.Color) -> Double {
            func light(_ c: Tint.Color) -> Double {
                guard case .rgb(let r, let g, let b) = c else { return 1 }
                return RGB(r, g, b).luminance
            }
            let (high, low) = (max(light(a), light(b)), min(light(a), light(b)))
            return (high + 0.05) / (low + 0.05)
        }
        for hue in stride(from: 0.0, to: 1, by: 1.0 / 24) {
            var color = HSV(RGB(255, 0, 0))
            color.hue = hue
            let theme = PlayerTheme(tint: color.rgb)
            #expect(contrast(theme.highlight.fg, theme.highlight.bg) > 4.5, "hue \(hue)")
            #expect(contrast(theme.statusBar.fg, theme.statusBar.bg) > 4.5, "hue \(hue)")
            #expect(contrast(theme.secondary.fg, .rgb(20, 20, 20)) > 3, "hue \(hue)")
        }
    }

    @Test func hueSurvivesARoundTrip() {
        for color in [RGB(200, 40, 90), RGB(12, 200, 199), RGB(255, 255, 0), RGB(7, 7, 7)] {
            #expect(HSV(color).rgb == color)
        }
    }

    @Test func aPictureBesideTheTrackIsUsed() throws {
        let directory = try TemporaryDirectory()
        let track = directory.url.appending(path: "a.flac")
        try FixtureGenerator.generateTrack(at: track, title: "a", artist: "b", album: "c", trackNumber: 1, duration: 0.2)
        #expect(Artwork.find(for: track) == nil)
        try Self.png.write(to: directory.url.appending(path: "Folder.PNG"))
        #expect(Artwork.find(for: track) != nil)
    }

    @Test func thePictureInsideTheTrackIsUsed() throws {
        let directory = try TemporaryDirectory()
        let track = directory.url.appending(path: "a.flac")
        try FixtureGenerator.generateTrack(at: track, title: "a", artist: "b", album: "c", trackNumber: 1, duration: 0.2)
        try CoverArtEmbedder().embed(in: track, imageData: Self.png, isOggContainer: false)
        #expect(Artwork.find(for: track) != nil)
    }

    /// One red pixel.
    static let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC")!
}
