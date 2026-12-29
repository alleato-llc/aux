import Dotterel
import Tint

/// Copies text art onto the screen.
struct CoverRenderer {
    static func render(_ canvas: Canvas, x: Int, y: Int, buffer: inout Buffer) {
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
