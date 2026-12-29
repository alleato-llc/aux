import Tint

/// The library: each artist, with their albums beneath.
public struct SidebarRenderer {
    enum Row: Equatable {
        case artist(String)
        case album(Int)
    }

    /// The library arrives sorted by artist, so an artist's albums are together.
    static func rows(albums: [Album], showing indices: [Int]) -> [Row] {
        var rows: [Row] = []
        var artist: String?
        for index in indices {
            if albums[index].artist != artist {
                artist = albums[index].artist
                rows.append(.artist(albums[index].artist))
            }
            rows.append(.album(index))
        }
        return rows
    }

    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        let isFocused = state.focus == .sidebar
        let indices = state.filteredAlbumIndices
        let title = state.searchQuery.isEmpty ? "Library" : "/\(state.searchQuery)"
        Block(
            title: title.fitted(area.width - 6),
            titleStyle: isFocused ? theme.accent : theme.title,
            borderStyle: .rounded,
            style: isFocused ? theme.accent : theme.border
        ).render(area: area, buffer: &buffer)

        let inner = area.inner
        guard !inner.isEmpty else { return }
        if indices.isEmpty {
            buffer.write("No matches".fitted(inner.width - 1), x: inner.x + 1, y: inner.y, style: theme.muted)
            return
        }

        let rows = rows(albums: state.albums, showing: indices)
        let selected = rows.firstIndex(of: .album(state.selectedAlbumIndex)) ?? 0
        let first = firstVisibleRow(selected: selected, total: rows.count, visible: inner.height)
        for (line, row) in rows[first..<min(first + inner.height, rows.count)].enumerated() {
            let y = inner.y + line
            switch row {
            case .artist(let name):
                buffer.write(name.fitted(inner.width - 2), x: inner.x + 1, y: y, style: theme.secondary)
            case .album(let index):
                let isPlaying = index == state.playingAlbumIndex
                var style = isPlaying ? theme.accent : theme.primary
                if index == state.selectedAlbumIndex {
                    style = isFocused ? theme.highlight : style.merging(theme.selectedElsewhere)
                    buffer.fill(Rect(x: inner.x, y: y, width: inner.width, height: 1), cell: Cell(style: style))
                }
                if isPlaying { buffer.write("♪", x: inner.x + 1, y: y, style: style) }
                let name = state.albums[index].name.fitted(inner.width - 4, scrolledBy: state.sidebarHScroll)
                buffer.write(name, x: inner.x + 3, y: y, style: style)
            }
        }
    }
}
