import Foundation
import Tint

/// Bars of loudness by pitch, low on the left, each with a mark where it has been.
public struct SpectrumRenderer {
    private static let bars: [Character] = ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]

    public static func render(
        feed: VisualizerFeed,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        guard !area.isEmpty else { return }
        Block(title: "Spectrum", titleStyle: theme.title, borderStyle: .rounded, style: theme.border)
            .render(area: area, buffer: &buffer)

        var inner = area.inner
        guard !inner.isEmpty, inner.width >= 2 else { return }
        // With room to spare, bars two wide with a gap, over a scale.
        let isRoomy = inner.width >= 60 && inner.height >= 8
        let pitch = isRoomy ? 3 : 1
        let count = (inner.width + pitch - 1) / pitch
        if isRoomy {
            renderScale(area: inner, theme: theme, buffer: &buffer)
            inner = inner.inset(bottom: 1)
        }

        let levels = SpectrumAnalyzer.resample(feed.levels, to: count)
        let peaks = SpectrumAnalyzer.resample(feed.peaks, to: count)
        let gradient = theme.levels
        let total = inner.height * bars.count
        for bar in 0..<count {
            let level = Int(levels[bar] * Float(total))
            for row in 0..<inner.height {
                let filled = min(level - row * bars.count, bars.count)
                guard filled > 0 else { break }
                let style = Style(fg: gradient[(Float(row) + 0.5) / Float(inner.height)])
                fill(bar, row: row, character: bars[filled - 1], style: style)
            }
            // Only over a gap: on the bar's own top row it would hide the top.
            let peakRow = Int(peaks[bar] * Float(total)) / bars.count
            if peakRow < inner.height, peakRow * bars.count >= level, peaks[bar] > 0 {
                fill(bar, row: peakRow, character: "▁", style: theme.secondary)
            }
        }

        func fill(_ bar: Int, row: Int, character: Character, style: Style) {
            let left = inner.x + bar * pitch
            for x in left..<min(left + max(pitch - 1, 1), inner.right) {
                buffer[x, inner.bottom - 1 - row] = Cell(character: character, style: style)
            }
        }
    }

    private static func renderScale(area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        for (frequency, label) in FrequencyScale.labels {
            let x = area.x + Int(SpectrumAnalyzer.position(of: frequency) * Double(area.width))
            buffer.write(label, x: min(x, area.right - label.count), y: area.bottom - 1, style: theme.muted)
        }
    }
}

enum FrequencyScale {
    static let labels: [(frequency: Double, label: String)] = [
        (50, "50"), (100, "100"), (200, "200"), (500, "500"), (1_000, "1k"), (2_000, "2k"),
        (5_000, "5k"), (10_000, "10k"),
    ]
}
