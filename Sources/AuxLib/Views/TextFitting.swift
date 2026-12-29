extension String {
    /// The string scrolled sideways and cut to a width, with a mark where it was cut.
    func fitted(_ width: Int, scrolledBy offset: Int = 0) -> String {
        guard width > 0 else { return "" }
        // Never scrolled past the end: there would be nothing to see.
        let rest = dropFirst(min(offset, max(count - width, 0)))
        return rest.count <= width ? String(rest) : rest.prefix(width - 1) + "…"
    }
}

/// The first of `total` rows to show so that `selected` can be seen, in the middle
/// when there is more above and below.
func firstVisibleRow(selected: Int, total: Int, visible: Int) -> Int {
    min(max(selected - visible / 2, 0), max(total - visible, 0))
}
