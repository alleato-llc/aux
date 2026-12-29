import Dotterel
import Tint

/// The selected album's cover.
struct CoverRenderer {
    static func render(state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        Block(title: "Cover", titleStyle: theme.title, borderStyle: .rounded, style: theme.border)
            .render(area: area, buffer: &buffer)
        let inner = area.inner
        guard !inner.isEmpty else { return }
        guard let canvas = state.artwork.cover(for: state.selectedAlbum)?
            .canvas(columns: inner.width, rows: inner.height) else {
            buffer.write("♪", x: inner.x + inner.width / 2, y: inner.y + inner.height / 2, style: theme.muted)
            return
        }
        render(
            canvas, x: inner.x + (inner.width - canvas.columns) / 2,
            y: inner.y + (inner.height - canvas.rows) / 2, buffer: &buffer)
    }

    private static func render(_ canvas: Canvas, x: Int, y: Int, buffer: inout Buffer) {
        for row in 0..<canvas.rows {
            for column in 0..<canvas.columns {
                let cell = canvas[column, row]
                buffer[x + column, y + row] = Tint.Cell(
                    character: cell.character,
                    style: Tint.Style(
                        fg: cell.fg.map(Tint.Color.init) ?? .default, bg: cell.bg.map(Tint.Color.init) ?? .default))
            }
        }
    }
}
