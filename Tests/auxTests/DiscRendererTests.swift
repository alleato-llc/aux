@testable import AuxLib
import Testing

@Suite struct DiscRendererTests {
    @Test func discDotsEmptyArea() {
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 0, innerHeight: 0, currentTime: 0
        )
        #expect(result.isEmpty)
    }

    @Test func discDotsTinyArea() {
        // 1×1 cell = 2×4 dots — too small for a meaningful disc (radius < 1)
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 1, innerHeight: 1, currentTime: 0
        )
        // May or may not produce dots depending on radius math, but shouldn't crash
        #expect(result.count >= 0)
    }

    @Test func discDotsProducesDots() {
        // Reasonable area: 10×3 cells = 20×12 dots
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        #expect(!result.isEmpty, "Should produce dots for a 10×3 area")
    }

    @Test func discDotsCenterIsLabel() {
        // With a larger area, the center cell should be in the label zone
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        let centerX = 10 / 2
        let centerY = 3 / 2
        let centerDots = result.filter { $0.cellX == centerX && $0.cellY == centerY }
        #expect(!centerDots.isEmpty, "Center cell should have dots")
        // Center cell should be label or highlight (if highlight passes through center)
        let hasLabelOrHighlight = centerDots.contains {
            $0.zone == .label || $0.zone == .highlight
        }
        #expect(hasLabelOrHighlight, "Center cell should be label or highlight zone")
    }

    @Test func discDotsHasVinylZone() {
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        let vinylDots = result.filter { $0.zone == .vinyl }
        #expect(!vinylDots.isEmpty, "Should have vinyl zone dots")
    }

    @Test func discDotsHasHighlightZone() {
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        let highlightDots = result.filter { $0.zone == .highlight }
        #expect(!highlightDots.isEmpty, "Should have highlight zone dots")
    }

    @Test func discDotsHighlightRotates() {
        // Different currentTime values should produce different highlight positions
        let result1 = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        let result2 = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 1.0
        )
        let highlight1 = Set(result1.filter { $0.zone == .highlight }.map { "\($0.cellX),\($0.cellY)" })
        let highlight2 = Set(result2.filter { $0.zone == .highlight }.map { "\($0.cellX),\($0.cellY)" })
        #expect(highlight1 != highlight2, "Highlight should move with different currentTime")
    }

    @Test func discDotsCellsWithinBounds() {
        let width = 10
        let height = 3
        let result = DiscRenderer.computeDiscDots(
            innerWidth: width, innerHeight: height, currentTime: 0.5
        )
        for dot in result {
            #expect(dot.cellX >= 0 && dot.cellX < width, "cellX \(dot.cellX) out of bounds")
            #expect(dot.cellY >= 0 && dot.cellY < height, "cellY \(dot.cellY) out of bounds")
        }
    }

    @Test func discDotsNonZeroBits() {
        let result = DiscRenderer.computeDiscDots(
            innerWidth: 10, innerHeight: 3, currentTime: 0
        )
        for dot in result {
            #expect(dot.bits > 0, "Each dot entry should have non-zero braille bits")
        }
    }

    @Test func discDotsAngularVelocity() {
        // 33⅓ RPM = ~3.49 rad/s
        let expected = 33.333 / 60.0 * 2.0 * .pi
        #expect(abs(DiscRenderer.angularVelocity - expected) < 0.01)
    }
}
