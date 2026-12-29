import Tint

/// Turns a layout into places on a screen of a certain size.
struct PanelPlacer {
    static func place(_ layout: PanelLayout, in area: Rect) -> [(panel: Panel, area: Rect)] {
        guard !area.isEmpty else { return [] }
        let rows = fitting(layout.rows, in: area.height)
        let heights = heights(of: rows, in: area.height)
        var places: [(panel: Panel, area: Rect)] = []
        var y = area.y
        for (row, height) in zip(rows, heights) {
            for (index, panel) in row.enumerated() {
                let left = area.x + area.width * index / row.count
                let right = area.x + area.width * (index + 1) / row.count
                let cell = Rect(x: left, y: y, width: right - left, height: height)
                if let known = places.firstIndex(where: { $0.panel == panel }) {
                    places[known].area = union(places[known].area, cell)
                } else {
                    places.append((panel, cell))
                }
            }
            y += height
        }
        for panel in [Panel.cover, .volume] { giveSpareWidth(of: panel, in: &places) }
        return places.filter { !$0.area.isEmpty }
    }

    private static func union(_ a: Rect, _ b: Rect) -> Rect {
        let (x, y) = (min(a.x, b.x), min(a.y, b.y))
        return Rect(x: x, y: y, width: max(a.right, b.right) - x, height: max(a.bottom, b.bottom) - y)
    }

    // MARK: - Heights

    /// Rows of text for panels that need no more, however tall the window.
    private static func fixedHeight(_ panel: Panel, in height: Int) -> Int? {
        switch panel {
        case .player: height >= 16 ? 5 : 3
        case .nowPlaying: 3
        case .progress, .volume: 1
        default: nil
        }
    }

    private static func fixedHeight(_ row: [Panel], in height: Int) -> Int? {
        let fixed = row.compactMap { fixedHeight($0, in: height) }
        return fixed.count == row.count ? fixed.max() : nil
    }

    /// The rows there is room for. In a short window the visualizers go first, then the
    /// covers. A list never goes.
    private static func fitting(_ rows: [[Panel]], in height: Int) -> [[Panel]] {
        func least(_ row: [Panel]) -> Int {
            fixedHeight(row, in: height) ?? (row.contains(where: \.isList) ? 10 : 5)
        }
        var rows = rows
        while rows.reduce(0, { $0 + least($1) }) > height {
            let index = rows.lastIndex { $0.allSatisfy(\.isVisualizer) }
                ?? rows.lastIndex { $0.allSatisfy { $0 == .cover } }
            // Something other than what is playing has to stay.
            guard let index, rows.filter({ fixedHeight($0, in: height) == nil }).count > 1 else { break }
            rows.remove(at: index)
        }
        return rows
    }

    private static func heights(of rows: [[Panel]], in height: Int) -> [Int] {
        let fixed = rows.map { fixedHeight($0, in: height) }
        // Lists and covers need the height more than visualizers do.
        let shares = zip(rows, fixed).map { row, fixed in
            fixed != nil ? 0 : row.contains { $0.isList || $0 == .cover } ? 2 : 1
        }
        let total = shares.reduce(0, +)
        var left = max(height - fixed.reduce(0) { $0 + ($1 ?? 0) }, 0)
        var sharesLeft = total
        var used = 0
        return zip(fixed, shares).map { fixed, share in
            var mine = fixed ?? 0
            if share > 0 {
                mine = left * share / sharesLeft
                left -= mine
                sharesLeft -= share
            }
            mine = min(mine, height - used)
            used += mine
            return mine
        }
    }

    // MARK: - Widths

    /// A cover is square and the volume is short. What they do not use goes to a panel
    /// beside them, if there is one as tall. In too little space they go altogether.
    private static func giveSpareWidth(of panel: Panel, in places: inout [(panel: Panel, area: Rect)]) {
        guard let index = places.firstIndex(where: { $0.panel == panel }) else { return }
        let mine = places[index].area
        guard let other = places.firstIndex(where: {
            $0.area.y == mine.y && $0.area.height == mine.height
                && ($0.area.right == mine.x || $0.area.x == mine.right)
        }) else { return }
        let theirs = places[other].area
        // A character is about twice as tall as it is wide.
        var width = min(mine.width, panel == .cover ? (mine.height - 2) * 2 + 2 : 22)
        if panel == .cover, width < 14 || theirs.width + mine.width - width < 34 { width = 0 }
        let isLeft = mine.x < theirs.x
        let both = union(mine, theirs)
        places[index].area = Rect(
            x: isLeft ? both.x : both.right - width, y: both.y, width: width, height: both.height)
        places[other].area = isLeft ? both.inset(left: width) : both.inset(right: width)
    }
}
