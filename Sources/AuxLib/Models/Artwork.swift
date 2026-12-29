import Dotterel
import Foundation
import LibAVKit

/// An album's cover, ready to be drawn at any size.
public final class Cover: @unchecked Sendable {
    /// The cover's most characteristic color, if it has one.
    public let tint: RGB?
    /// The cover as `labelSide` by `labelSide` colors, for the disc's label.
    let label: [RGB]
    static let labelSide = 48

    private let picture: Picture
    private let lock = NSLock()
    private var drawn: (columns: Int, rows: Int, canvas: Canvas)?

    init(_ picture: Picture) throws {
        // Enough for a cover 200 columns wide, and quick to draw again when it is resized.
        let picture = picture.shrunk(to: 400)
        self.picture = picture
        func colors(_ side: Int) throws -> [RGB] {
            var options = RenderOptions(style: .ramp, size: .exact(columns: side, rows: side))
            options.target = .bg
            return try picture.render(options).cells.map { $0.bg ?? RGB(0, 0, 0) }
        }
        label = try colors(Self.labelSide)
        tint = Self.characteristicColor(try colors(16))
    }

    /// The cover in braille that fits a box, two by four dots to a character. The dots are
    /// light on black, whatever the terminal's own background.
    public func canvas(columns: Int, rows: Int) -> Canvas? {
        lock.withLock {
            if let drawn, drawn.columns == columns, drawn.rows == rows { return drawn.canvas }
            let options = RenderOptions(style: .braille, size: .fit(columns: columns, rows: rows))
            guard let dots = try? picture.render(options) else { return nil }
            let canvas = Canvas(columns: dots.columns, rows: dots.rows, cells: dots.cells.map {
                Cell($0.scalar, fg: $0.fg, bg: RGB(0, 0, 0))
            })
            drawn = (columns, rows, canvas)
            return canvas
        }
    }

    /// The average of the hue there is most of, counting vivid colors for more. None
    /// for a cover that is black and white, or nearly.
    static func characteristicColor(_ colors: [RGB]) -> RGB? {
        var hues = [(weight: Double, r: Double, g: Double, b: Double)](repeating: (0, 0, 0, 0), count: 12)
        for color in colors {
            let hsv = HSV(color)
            let weight = hsv.saturation * hsv.saturation * hsv.value
            guard weight > 0.04 else { continue }
            let i = Int(hsv.hue * 12) % 12
            hues[i].weight += weight
            hues[i].r += Double(color.r) * weight
            hues[i].g += Double(color.g) * weight
            hues[i].b += Double(color.b) * weight
        }
        guard let best = hues.max(by: { $0.weight < $1.weight }),
              best.weight > Double(colors.count) * 0.01 else { return nil }
        return RGB(UInt8(best.r / best.weight), UInt8(best.g / best.weight), UInt8(best.b / best.weight))
    }
}

/// Finds covers in the background and keeps the recent ones.
public final class Artwork: @unchecked Sendable {
    private let queue = DispatchQueue(label: "aux.artwork", qos: .utility)
    private let lock = NSLock()
    private static let kept = 32
    /// By an album's first track. `nil` for one that has no cover, or is being looked for.
    private var covers: [URL: Cover?] = [:]
    private var order: [URL] = []

    public init() {}

    /// The album's cover, if it has been found.
    public func cover(for album: Album?) -> Cover? {
        guard let key = album?.tracks.first?.url else { return nil }
        return lock.withLock { covers[key] ?? nil }
    }

    /// Starts looking for an album's cover, unless that was done already.
    public func want(_ album: Album?) {
        guard let key = album?.tracks.first?.url else { return }
        let isNew = lock.withLock {
            guard covers[key] == nil else { return false }
            covers[key] = .some(nil)
            order.append(key)
            if order.count > Self.kept { covers[order.removeFirst()] = nil }
            return true
        }
        guard isNew else { return }
        queue.async { [weak self] in
            guard let cover = Self.find(for: key), let self else { return }
            self.lock.withLock {
                if self.covers[key] != nil { self.covers[key] = cover }
            }
        }
    }

    /// The cover inside a track, or else a picture beside it with a usual name.
    static func find(for track: URL) -> Cover? {
        if let data = (try? MetadataReader().read(url: track))?.coverArt, let cover = cover(from: data) {
            return cover
        }
        let folder = track.deletingLastPathComponent()
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for name in ["cover", "folder", "front", "album"] {
            for file in files where file.deletingPathExtension().lastPathComponent.lowercased() == name
                && ["jpg", "jpeg", "png", "webp"].contains(file.pathExtension.lowercased()) {
                if let data = try? Data(contentsOf: file), let cover = cover(from: data) { return cover }
            }
        }
        return nil
    }

    private static func cover(from data: Data) -> Cover? {
        try? Cover(Picture.decode(data))
    }
}
