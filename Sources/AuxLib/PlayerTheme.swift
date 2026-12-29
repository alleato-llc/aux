import Dotterel
import Foundation
import Tint

/// aux's colors: purple, or the same shades in the hue of the album that is playing.
public struct PlayerTheme: Theme {
    private let hue: Double?

    public init(tint: RGB? = nil) {
        hue = tint.map { HSV($0).hue }
    }

    public var primary: Tint.Style { Tint.Style(fg: shade(220, 210, 240)) }
    public var secondary: Tint.Style { Tint.Style(fg: shade(150, 130, 180)) }
    public var highlight: Tint.Style { Tint.Style(fg: .white, bg: shade(90, 40, 150), bold: true) }
    public var accent: Tint.Style { Tint.Style(fg: shade(180, 120, 255), bold: true) }
    public var muted: Tint.Style { Tint.Style(fg: shade(120, 100, 150)) }
    public var border: Tint.Style { Tint.Style(fg: shade(120, 90, 170)) }
    public var title: Tint.Style { Tint.Style(fg: shade(200, 170, 255), bold: true) }
    public var error: Tint.Style { Tint.Style(fg: .rgb(255, 100, 100), bold: true) }
    public var statusBar: Tint.Style { Tint.Style(fg: shade(220, 210, 240), bg: shade(40, 20, 60)) }
    public var visualizer: Tint.Style { Tint.Style(fg: .rgb(230, 180, 60)) }
    /// Under a selection in the list that keys do not move in just now.
    public var selectedElsewhere: Tint.Style { Tint.Style(bg: shade(52, 30, 78)) }
    /// Behind something that covers what is under it.
    public var overlay: Tint.Style { Tint.Style(bg: shade(30, 15, 50)) }
    /// The unfilled part of a bar on the status bar.
    public var track: Tint.Style { Tint.Style(bg: shade(75, 50, 105)) }

    /// Quiet to loud, for bars: from the theme's own color to gold.
    public var levels: Gradient {
        Gradient([rgb(110, 60, 200), rgb(190, 110, 250), RGB(230, 180, 60), RGB(255, 225, 140)])
    }

    private func shade(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Tint.Color {
        Tint.Color(rgb(r, g, b))
    }

    /// One of the purples with its hue replaced. Yellow is far brighter than purple at
    /// the same setting, so it is brought down to match: text stays readable.
    private func rgb(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> RGB {
        let purple = RGB(r, g, b)
        guard let hue else { return purple }
        var color = HSV(purple)
        color.hue = hue
        let excess = color.rgb.luminance / max(purple.luminance, 0.001)
        // Channels are roughly the square root of the light they give.
        if excess > 1 { color.value /= excess.squareRoot() }
        return color.rgb
    }
}

struct HSV: Equatable {
    /// All 0...1.
    var hue: Double
    var saturation: Double
    var value: Double

    init(_ color: RGB) {
        let (r, g, b) = (Double(color.r) / 255, Double(color.g) / 255, Double(color.b) / 255)
        let top = max(r, g, b), spread = top - min(r, g, b)
        value = top
        saturation = top > 0 ? spread / top : 0
        var sixths = 0.0
        if spread > 0 {
            if top == r { sixths = (g - b) / spread } else
            if top == g { sixths = (b - r) / spread + 2 } else { sixths = (r - g) / spread + 4 }
        }
        hue = (sixths < 0 ? sixths + 6 : sixths) / 6
    }

    var rgb: RGB {
        func channel(_ offset: Double) -> UInt8 {
            let k = (offset + hue * 6).truncatingRemainder(dividingBy: 6)
            let c = value * (1 - saturation * max(0, min(k, 4 - k, 1)))
            return UInt8((min(max(c, 0), 1) * 255).rounded())
        }
        return RGB(channel(5), channel(3), channel(1))
    }
}

extension RGB {
    /// Roughly how much light it gives, 0...1.
    var luminance: Double {
        func light(_ v: UInt8) -> Double { pow(Double(v) / 255, 2.2) }
        return 0.2126 * light(r) + 0.7152 * light(g) + 0.0722 * light(b)
    }
}

extension Tint.Color {
    init(_ c: RGB) { self = .rgb(c.r, c.g, c.b) }
}

/// Colors for values from 0 to 1.
public struct Gradient: Sendable {
    private let colors: [RGB]

    public init(_ stops: [RGB]) {
        colors = (0...63).map { i in
            let position = Double(i) / 63 * Double(stops.count - 1)
            let low = min(Int(position), stops.count - 2), share = position - Double(low)
            func mix(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8(Double(a) * (1 - share) + Double(b) * share) }
            let (a, b) = (stops[low], stops[low + 1])
            return RGB(mix(a.r, b.r), mix(a.g, b.g), mix(a.b, b.b))
        }
    }

    public subscript(_ value: Float) -> Tint.Color {
        Tint.Color(colors[Int(min(max(value, 0), 1) * 63)])
    }

    /// Silence to loud, always lighter as it gets louder.
    public static let heat = Gradient([
        RGB(10, 6, 18), RGB(48, 20, 92), RGB(140, 40, 130), RGB(226, 92, 82), RGB(250, 176, 74), RGB(255, 246, 196),
    ])
}
