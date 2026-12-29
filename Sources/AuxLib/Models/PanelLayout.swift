import Foundation

public enum Panel: Hashable, Sendable {
    case library, tracks, cover
    case visualizer(VisualizerMode)
    /// Everything about what is playing, in five rows.
    case player
    case nowPlaying, progress, volume

    /// What a layout may call it, the first being the name to suggest.
    static let names: [(names: [String], panel: Panel)] = [
        (["tracks", "track list"], .tracks),
        (["library", "albums"], .library),
        (["cover", "album art", "art"], .cover),
        (["spectrogram", "visualizer"], .visualizer(.spectrogram)),
        (["spectrum"], .visualizer(.spectrum)),
        (["disc"], .visualizer(.disc)),
        (["scope", "oscilloscope"], .visualizer(.oscilloscope)),
        (["player"], .player),
        (["now playing", "metadata", "now playing metadata"], .nowPlaying),
        (["progress", "progress bar"], .progress),
        (["volume"], .volume),
    ]

    init?(name: Substring) {
        func plain(_ s: some StringProtocol) -> String { s.lowercased().filter(\.isLetter) }
        guard let found = Self.names.first(where: { $0.names.contains { plain($0) == plain(name) } })
        else { return nil }
        self = found.panel
    }

    var isVisualizer: Bool { if case .visualizer = self { true } else { false } }
    var isList: Bool { self == .library || self == .tracks }
}

/// Which panels are on the screen and where, as rows of panels written out in text:
///
///     cover
///     spectrogram, now playing
///     progress, volume
///
/// A row is a line, or ends in a slash. A panel named again beside or below itself is
/// one larger panel, so `spectrogram, spectrogram, now playing` is two thirds and one.
public struct PanelLayout: Equatable, Sendable {
    public struct Problem: Error, Equatable, CustomStringConvertible {
        public let description: String
    }

    let rows: [[Panel]]

    public static let standard = PanelLayout(rows: [[.tracks, .cover], [.visualizer(.spectrogram)], [.player]])
    /// To find something to play where the layout itself has no list.
    static let browsing = PanelLayout(rows: [[.tracks, .cover], [.player]])

    private init(rows: [[Panel]]) { self.rows = rows }

    public init(_ text: String) throws {
        var rows: [[Panel]] = []
        for line in text.split(whereSeparator: \.isNewline) {
            for row in line.prefix(while: { $0 != "#" }).split(separator: "/")
            where !row.allSatisfy(\.isWhitespace) {
                rows.append(try row.split(separator: ",", omittingEmptySubsequences: false).map { name in
                    guard let panel = Panel(name: name) else {
                        let known = Panel.names.map { $0.names[0] }.joined(separator: ", ")
                        throw Problem(description:
                            "There is no panel called \"\(name.trimmingCharacters(in: .whitespaces))\". "
                                + "There are: \(known).")
                    }
                    return panel
                })
            }
        }
        guard !rows.isEmpty else { throw Problem(description: "The layout has no panels.") }
        self.rows = rows
        for panel in panels where !isRectangle(panel) {
            let name = Panel.names.first { $0.panel == panel }!.names[0]
            throw Problem(description:
                "\"\(name)\" is in places that do not make one rectangle. Name it again only beside or below itself.")
        }
    }

    /// The layout in a file, or the standard one if there is no such file.
    public static func load(from file: URL = configFile) throws -> PanelLayout {
        guard FileManager.default.fileExists(atPath: file.path) else { return .standard }
        do {
            return try PanelLayout(String(contentsOf: file, encoding: .utf8))
        } catch let problem as Problem {
            throw Problem(description: "\(file.path): \(problem)")
        }
    }

    public static var configFile: URL {
        let home = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 }
        return home.map { URL(filePath: $0) }.map { $0.appending(path: "aux/layout") }
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/aux/layout")
    }

    /// Each panel once, in reading order.
    var panels: [Panel] {
        var seen: Set<Panel> = []
        return rows.joined().filter { seen.insert($0).inserted }
    }

    public var hasList: Bool { panels.contains(where: \.isList) }

    /// The one that keys change.
    var firstVisualizer: VisualizerMode? {
        for case .visualizer(let mode) in panels { return mode }
        return nil
    }

    /// The part of a row's width a panel has there, as a pair of fractions kept whole.
    private func columns(of panel: Panel, in row: [Panel]) -> Range<Int>? {
        guard let first = row.firstIndex(of: panel), let last = row.lastIndex(of: panel) else { return nil }
        return first..<last + 1
    }

    private func isRectangle(_ panel: Panel) -> Bool {
        let held = rows.indices.filter { rows[$0].contains(panel) }
        guard held.last! - held.first! + 1 == held.count else { return false }
        let (firstRow, first) = (rows[held[0]], columns(of: panel, in: rows[held[0]])!)
        return held.allSatisfy { index in
            let row = rows[index], here = columns(of: panel, in: row)!
            return row[here].allSatisfy { $0 == panel }
                && here.lowerBound * firstRow.count == first.lowerBound * row.count
                && here.upperBound * firstRow.count == first.upperBound * row.count
        }
    }
}
