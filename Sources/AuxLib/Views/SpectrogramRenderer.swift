import Tint

/// The spectrum over time: now on the right, low notes at the bottom, brighter where
/// it is louder. Two pitches to a character, one above the other.
public struct SpectrogramRenderer {
    private static let gutter = 4

    public static func render(
        feed: VisualizerFeed,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        guard !area.isEmpty else { return }
        Block(title: "Spectrogram", titleStyle: theme.title, borderStyle: .rounded, style: theme.border)
            .render(area: area, buffer: &buffer)

        var inner = area.inner
        guard !inner.isEmpty else { return }
        if inner.width >= 60, inner.height >= 12 {
            for (frequency, label) in FrequencyScale.labels {
                let row = Int(SpectrumAnalyzer.position(of: frequency) * Double(inner.height))
                buffer.write(label, x: inner.x + gutter - 1 - label.count, y: inner.bottom - 1 - row, style: theme.muted)
            }
            inner = inner.inset(left: gutter)
        }

        let columns = feed.spectrogram.suffix(inner.width)
        let heat = Gradient.heat
        // Where nothing was recorded yet is as dark as silence.
        buffer.fill(inner, cell: Cell(character: " ", style: Style(bg: heat[0])))
        for (i, column) in columns.enumerated() {
            let x = inner.right - columns.count + i
            let pixels = SpectrumAnalyzer.resample(column, to: inner.height * 2)
            for row in 0..<inner.height {
                let (low, high) = (heat[pixels[row * 2]], heat[pixels[row * 2 + 1]])
                buffer[x, inner.bottom - 1 - row] = low == high
                    ? Cell(character: " ", style: Style(bg: low))
                    : Cell(character: "▀", style: Style(fg: high, bg: low))
            }
        }
    }
}
