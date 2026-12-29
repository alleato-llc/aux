import Foundation
import LibAVKit
import Tint

public struct NowPlayingRenderer {
    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        guard !area.isEmpty else { return }
        let bar = theme.statusBar
        buffer.fill(area, cell: Cell(character: " ", style: bar))
        let inner = area.inset(right: 1, left: 1)
        guard inner.width > 4 else { return }
        let quiet = bar.merging(theme.secondary)

        guard let track = state.currentTrack else {
            let y = area.y + max(0, (area.height - 2) / 2)
            buffer.write("No track playing".fitted(inner.width), x: inner.x, y: y, style: bar)
            if y + 1 < area.bottom {
                buffer.write("Enter plays, ? shows the keys".fitted(inner.width), x: inner.x, y: y + 1, style: quiet)
            }
            renderVolume(state.volume, after: 18, y: y, area: inner, style: quiet, buffer: &buffer)
            return
        }

        // Five rows with everything; the first four or three without it.
        let rows = min(area.height, 5)
        var y = area.y + (area.height - rows) / 2
        let icon = switch state.playbackStatus {
        case .playing: "▶"
        case .paused: "⏸"
        case .idle: "⏹"
        }
        let title = rows > 3 ? track.title : "\(track.title) - \(track.artist)"
        buffer.write(icon, x: inner.x, y: y, style: bar.merging(theme.accent))
        buffer.write(title.fitted(inner.width - 2), x: inner.x + 2, y: y, style: bar.merging(Style(bold: true)))
        y += 1
        if rows > 3 {
            let from = ([track.artist, track.album] + (state.playingAlbum?.tags ?? [])).joined(separator: " · ")
            buffer.write(from.fitted(inner.width - 2), x: inner.x + 2, y: y, style: quiet)
            y += 1
        }
        guard y < area.bottom else { return }
        renderProgress(
            state.playbackProgress, area: Rect(x: inner.x, y: y, width: inner.width, height: 1),
            theme: theme, buffer: &buffer)
        y += 1
        guard y < area.bottom else { return }
        let time = "\(formatTime(state.player.currentTime)) / \(formatTime(state.player.duration))"
        buffer.write(time.fitted(inner.width), x: inner.x, y: y, style: bar)
        renderVolume(state.volume, after: time.count, y: y, area: inner, style: quiet, buffer: &buffer)
        y += 1
        guard rows == 5 else { return }
        let next = state.upNext.map { "Next: \($0.title)" } ?? "Last track"
        buffer.write(next.fitted(inner.width), x: inner.x, y: y, style: quiet)
    }

    /// Filled to an eighth of a character, so that it creeps rather than jumps.
    static func renderProgress(_ progress: Double, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        let parts: [Character] = [" ", "▏", "▎", "▍", "▌", "▋", "▊", "▉", "█"]
        let style = theme.track.merging(theme.visualizer)
        let eighths = Int(min(max(progress, 0), 1) * Double(area.width * 8))
        for i in 0..<area.width {
            buffer[area.x + i, area.y] = Cell(character: parts[min(max(eighths - i * 8, 0), 8)], style: style)
        }
    }

    private static func renderVolume(
        _ volume: Float, after used: Int, y: Int, area: Rect, style: Style, buffer: inout Buffer
    ) {
        let percent = Int((volume * 100).rounded())
        let filled = percent / 10
        let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: 10 - filled)
        for text in ["Vol \(bar) \(String(format: "%3d", percent))%", "Vol \(percent)%"]
        where area.width >= used + 2 + text.count {
            buffer.write(text, x: area.right - text.count, y: y, style: style)
            return
        }
    }
}
