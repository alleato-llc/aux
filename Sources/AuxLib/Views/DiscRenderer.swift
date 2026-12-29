import Dotterel
import Foundation
import Tint

public enum DotZone: Sendable {
    case vinyl
    case label
    case highlight
}

public struct DiscRenderer {
    // Braille dot bits: 2 columns × 4 rows per character cell
    // Column 0 (left):  [0x01, 0x02, 0x04, 0x40] top to bottom
    // Column 1 (right): [0x08, 0x10, 0x20, 0x80] top to bottom
    private static let brailleBitsLeft: [UInt32] = [0x01, 0x02, 0x04, 0x40]
    private static let brailleBitsRight: [UInt32] = [0x08, 0x10, 0x20, 0x80]
    private static let brailleBase: UInt32 = 0x2800

    // 33⅓ RPM = 33.333.../60 rev/s × 2π rad/rev ≈ 3.49 rad/s
    static let angularVelocity: Double = 33.333 / 60.0 * 2.0 * .pi

    /// How much of the disc's radius the label takes.
    private static let labelShare = 0.4

    /// Compute disc dots for the given area dimensions and rotation angle.
    /// Returns an array of (cellX, cellY, brailleBits, zone) tuples.
    static func computeDiscDots(
        innerWidth: Int, innerHeight: Int,
        currentTime: Double
    ) -> [(cellX: Int, cellY: Int, bits: UInt32, zone: DotZone)] {
        guard innerWidth > 0, innerHeight > 0 else { return [] }

        // Dot-space dimensions (braille: 2 dots wide × 4 dots tall per cell)
        let dotWidth = innerWidth * 2
        let dotHeight = innerHeight * 4

        let centerDotX = Double(dotWidth) / 2.0
        let centerDotY = Double(dotHeight) / 2.0

        // Fit disc within area, accounting for ~2:1 terminal aspect ratio
        // Braille dots are roughly square since 2 dots across ≈ 1 char width,
        // and 4 dots tall ≈ 2 char heights (which with ~2:1 aspect ≈ 1 char width)
        let outerRadius = Double(min(dotWidth, dotHeight)) / 2.0 - 1.0
        guard outerRadius > 1.0 else { return [] }

        let labelRadius = outerRadius * labelShare
        let highlightAngle = currentTime * angularVelocity
        let highlightCosine = cos(0.15) // this many radians either side
        let (highlightX, highlightY) = (cos(highlightAngle), sin(highlightAngle))

        // Accumulate braille bits per cell, tracking zone
        struct CellInfo {
            var bits: UInt32 = 0
            var vinylCount = 0
            var labelCount = 0
            var hasHighlight = false
        }
        // Indexed by cellY * innerWidth + cellX
        var cells = [CellInfo](repeating: CellInfo(), count: innerWidth * innerHeight)

        for dotY in 0..<dotHeight {
            for dotX in 0..<dotWidth {
                let dx = Double(dotX) - centerDotX + 0.5
                let dy = Double(dotY) - centerDotY + 0.5
                let dist = (dx * dx + dy * dy).squareRoot()

                // Skip if outside disc or at spindle center
                guard dist <= outerRadius, dist > 0.8 else { continue }

                let cellX = dotX / 2
                let cellY = dotY / 4
                let subCol = dotX % 2
                let subRow = dotY % 4

                let bit: UInt32 = subCol == 0
                    ? brailleBitsLeft[subRow]
                    : brailleBitsRight[subRow]

                let key = cellY * innerWidth + cellX
                cells[key].bits |= bit

                // Determine zone for this dot
                if dist <= labelRadius {
                    cells[key].labelCount += 1
                } else {
                    cells[key].vinylCount += 1
                }

                // Check highlight line: angle match within width, full radius
                if dx * highlightX + dy * highlightY > dist * highlightCosine {
                    cells[key].hasHighlight = true
                }
            }
        }

        // Convert to output tuples
        return cells.enumerated().compactMap { key, info in
            guard info.bits != 0 else { return nil }
            let cellX = key % innerWidth
            let cellY = key / innerWidth
            let zone: DotZone
            if info.hasHighlight {
                zone = .highlight
            } else if info.labelCount >= info.vinylCount {
                zone = .label
            } else {
                zone = .vinyl
            }
            return (cellX: cellX, cellY: cellY, bits: info.bits, zone: zone)
        }
    }

    /// The color of the cover at a point given in dots from the center, with the cover
    /// turned as far as the disc has.
    static func labelColor(
        _ cover: Cover, dx: Double, dy: Double, labelRadius: Double, currentTime: Double
    ) -> RGB {
        let angle = -currentTime * angularVelocity
        let side = Cover.labelSide
        func index(_ v: Double) -> Int {
            min(max(Int((v / labelRadius + 1) / 2 * Double(side)), 0), side - 1)
        }
        let column = index(dx * cos(angle) - dy * sin(angle))
        let row = index(dx * sin(angle) + dy * cos(angle))
        return cover.label[row * side + column]
    }

    /// A cell of the label with the cover on it, or nil where there is only vinyl.
    /// Dots would leave too little of a picture, so this is two blocks of color.
    private static func labelCell(
        _ cover: Cover, cellX: Int, cellY: Int, inner: Rect, currentTime: Double
    ) -> Tint.Cell? {
        let radius = (Double(min(inner.width * 2, inner.height * 4)) / 2 - 1) * labelShare
        let dx = Double(cellX * 2 + 1 - inner.width)
        let upper = Double(cellY * 4 + 1 - inner.height * 2)
        // Whole cells only: half a cell of cover beside dots looks like a fault.
        guard dx * dx + upper * upper <= radius * radius,
              dx * dx + (upper + 2) * (upper + 2) <= radius * radius else { return nil }
        func color(_ dy: Double) -> Tint.Color {
            Tint.Color(labelColor(cover, dx: dx, dy: dy, labelRadius: radius, currentTime: currentTime))
        }
        return Tint.Cell(character: "▀", style: Tint.Style(fg: color(upper), bg: color(upper + 2)))
    }

    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        guard !area.isEmpty else { return }

        let block = Block(
            title: "Disc",
            titleStyle: theme.title,
            borderStyle: .rounded,
            style: theme.border
        )
        block.render(area: area, buffer: &buffer)

        let inner = area.inner
        guard !inner.isEmpty, inner.height >= 1, inner.width >= 2 else { return }

        let currentTime: Double
        switch state.playbackStatus {
        case .playing, .paused:
            currentTime = state.player.currentTime
        case .idle:
            currentTime = 0
        }

        let dots = computeDiscDots(
            innerWidth: inner.width,
            innerHeight: inner.height,
            currentTime: currentTime
        )

        let cover = state.artwork.cover(for: state.playingAlbum)
        for dot in dots {
            let x = inner.x + dot.cellX
            let y = inner.y + dot.cellY
            guard x < inner.right, y < inner.bottom else { continue }

            if let cover, let cell = labelCell(
                cover, cellX: dot.cellX, cellY: dot.cellY, inner: inner, currentTime: currentTime) {
                buffer[x, y] = cell
                continue
            }

            let style: Tint.Style
            switch dot.zone {
            case .label: style = cover == nil ? theme.visualizer : theme.secondary
            case .vinyl: style = theme.secondary
            case .highlight: style = theme.accent
            }

            let value = brailleBase | dot.bits
            if let scalar = Unicode.Scalar(value) {
                buffer[x, y] = Tint.Cell(character: Character(scalar), style: style)
            }
        }
    }
}
