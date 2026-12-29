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
            renderVolume(state.volume, after: 18, y: y, area: inner, theme: theme, buffer: &buffer)
            return
        }

        // Five rows with everything; the first four or three without it.
        let rows = min(area.height, 5)
        var y = area.y + (area.height - rows) / 2
        let title = rows > 3 ? track.title : "\(track.title) - \(track.artist)"
        buffer.write(icon(for: state.playbackStatus), x: inner.x, y: y, style: bar.merging(theme.accent))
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
        renderVolume(state.volume, after: time.count, y: y, area: inner, theme: theme, buffer: &buffer)
        y += 1
        guard rows == 5 else { return }
        let next = state.upNext.map { "Next: \($0.title)" } ?? "Last track"
        buffer.write(next.fitted(inner.width), x: inner.x, y: y, style: quiet)
    }

    // MARK: - The same in parts, for layouts that place them

    static func renderDetails(state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        let bar = theme.statusBar
        buffer.fill(area, cell: Cell(character: " ", style: bar))
        let inner = area.inset(right: 1, left: 1)
        guard inner.width > 4, inner.height > 0 else { return }
        let quiet = bar.merging(theme.secondary)

        var lines: [(String, Style)]
        if let track = state.currentTrack {
            let tags = state.playingAlbum?.tags ?? []
            let next = state.upNext.map { "Next: \($0.title)" } ?? "Last track"
            lines = [("\(icon(for: state.playbackStatus)) \(track.title)", bar.merging(Style(bold: true)))]
            if inner.height >= 6 {
                lines += [(track.artist, bar), (track.album, bar)] + tags.map { ($0, quiet) }
                if inner.height > lines.count + 1 { lines.append(("", quiet)) }
            } else {
                lines.append((([track.artist, track.album] + tags).joined(separator: " · "), quiet))
            }
            lines = lines.prefix(max(inner.height - 1, 1)) + [(next, quiet)]
        } else {
            lines = [("No track playing", bar), ("Enter plays, ? shows the keys", quiet)]
        }
        let top = inner.y + max(0, (inner.height - lines.count) / 2)
        for (line, (text, style)) in lines.prefix(inner.height).enumerated() {
            buffer.write(text.fitted(inner.width), x: inner.x, y: top + line, style: style)
        }
    }

    static func renderProgress(state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        let bar = theme.statusBar
        buffer.fill(area, cell: Cell(character: " ", style: bar))
        let y = area.y + area.height / 2
        let isPlaying = state.currentTrack != nil
        let elapsed = formatTime(isPlaying ? state.player.currentTime : 0)
        let total = formatTime(isPlaying ? state.player.duration : 0)
        let width = area.width - elapsed.count - total.count - 4
        // Too narrow for the times as well.
        guard width >= 4 else {
            renderProgress(
                state.playbackProgress, area: Rect(x: area.x, y: y, width: area.width, height: 1),
                theme: theme, buffer: &buffer)
            return
        }
        buffer.write(elapsed, x: area.x + 1, y: y, style: bar)
        renderProgress(
            isPlaying ? state.playbackProgress : 0,
            area: Rect(x: area.x + elapsed.count + 2, y: y, width: width, height: 1),
            theme: theme, buffer: &buffer)
        buffer.write(total, x: area.right - 1 - total.count, y: y, style: bar)
    }

    static func renderVolume(state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        buffer.fill(area, cell: Cell(character: " ", style: theme.statusBar))
        renderVolume(
            state.volume, after: 0, y: area.y + area.height / 2, area: area.inset(right: 1),
            theme: theme, buffer: &buffer)
    }

    private static func icon(for status: PlaybackStatus) -> String {
        switch status {
        case .playing: "▶"
        case .paused: "⏸"
        case .idle: "⏹"
        }
    }

    static func renderProgress(_ progress: Double, area: Rect, theme: PlayerTheme, buffer: inout Buffer) {
        renderBar(progress, area: area, style: theme.track.merging(theme.visualizer), buffer: &buffer)
    }

    /// Filled to an eighth of a character, so that it creeps rather than jumps.
    private static func renderBar(_ share: Double, area: Rect, style: Style, buffer: inout Buffer) {
        let parts: [Character] = [" ", "▏", "▎", "▍", "▌", "▋", "▊", "▉", "█"]
        let eighths = Int((min(max(share, 0), 1) * Double(area.width * 8)).rounded(.down))
        for i in 0..<area.width {
            buffer[area.x + i, area.y] = Cell(character: parts[min(max(eighths - i * 8, 0), 8)], style: style)
        }
    }

    private static func renderVolume(
        _ volume: Float, after used: Int, y: Int, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        let style = theme.statusBar.merging(theme.secondary)
        let percent = Int((volume * 100).rounded())
        let number = String(format: "%3d", percent) + "%"
        let barWidth = 10
        let width = 4 + barWidth + 1 + number.count
        if area.width >= used + 2 + width {
            let x = area.right - width
            buffer.write("Vol", x: x, y: y, style: style)
            renderBar(
                Double(percent) / 100, area: Rect(x: x + 4, y: y, width: barWidth, height: 1),
                style: theme.track.merging(theme.secondary), buffer: &buffer)
            buffer.write(number, x: area.right - number.count, y: y, style: style)
        } else if area.width >= used + 2 + 5 + String(percent).count {
            let text = "Vol \(percent)%"
            buffer.write(text, x: area.right - text.count, y: y, style: style)
        }
    }
}
