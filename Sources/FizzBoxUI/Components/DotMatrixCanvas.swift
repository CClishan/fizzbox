import SwiftUI

public struct DotMatrixSample: Sendable {
    public var color: Color
    public var intensity: Double
    public var glow: Double

    public init(color: Color, intensity: Double = 1.0, glow: Double = 0.7) {
        self.color = color
        self.intensity = intensity
        self.glow = glow
    }
}

/// Hardware LED dot-matrix grid renderer with dim unlit matrix wells and glowing phosphor cores.
public struct DotMatrixCanvas: View {
    public enum DotShape: Sendable {
        case circle
        case roundedSquare
    }

    public let columns: Int
    public let rows: Int
    public var dotShape: DotShape
    public var dotFillRatio: CGFloat
    public var unlitColor: Color
    public var sampler: (Int, Int) -> DotMatrixSample?

    public init(
        columns: Int,
        rows: Int,
        dotShape: DotShape = .circle,
        dotFillRatio: CGFloat = 0.64,
        unlitColor: Color = GlancePalette.matrixWell,
        sampler: @escaping (Int, Int) -> DotMatrixSample?
    ) {
        self.columns = max(1, columns)
        self.rows = max(1, rows)
        self.dotShape = dotShape
        self.dotFillRatio = dotFillRatio
        self.unlitColor = unlitColor
        self.sampler = sampler
    }

    public var body: some View {
        Canvas { context, size in
            let cellW = size.width / CGFloat(columns)
            let cellH = size.height / CGFloat(rows)
            let cellSide = min(cellW, cellH)
            let dotSize = max(1.5, cellSide * dotFillRatio)
            let gridW = cellW * CGFloat(columns)
            let gridH = cellH * CGFloat(rows)
            let originX = (size.width - gridW) * 0.5
            let originY = (size.height - gridH) * 0.5

            // Pass 1: dim physical LED wells + active phosphor outer glow
            for r in 0..<rows {
                for c in 0..<columns {
                    let cx = originX + (CGFloat(c) + 0.5) * cellW
                    let cy = originY + (CGFloat(r) + 0.5) * cellH
                    let wellRect = CGRect(
                        x: cx - dotSize * 0.5,
                        y: cy - dotSize * 0.5,
                        width: dotSize,
                        height: dotSize
                    )
                    context.fill(dotPath(in: wellRect), with: .color(unlitColor))

                    if let sample = sampler(c, r), sample.intensity > 0.02 {
                        let clamped = min(1.0, max(0.0, sample.intensity))
                        if sample.glow > 0.05 {
                            let glowDiameter = dotSize * (1.85 + 0.85 * sample.glow)
                            let glowRect = CGRect(
                                x: cx - glowDiameter * 0.5,
                                y: cy - glowDiameter * 0.5,
                                width: glowDiameter,
                                height: glowDiameter
                            )
                            context.fill(
                                Path(ellipseIn: glowRect),
                                with: .radialGradient(
                                    Gradient(colors: [
                                        sample.color.opacity(0.45 * clamped * sample.glow),
                                        sample.color.opacity(0.14 * clamped * sample.glow),
                                        .clear
                                    ]),
                                    center: CGPoint(x: cx, y: cy),
                                    startRadius: 0,
                                    endRadius: glowDiameter * 0.5
                                )
                            )
                        }
                    }
                }
            }

            // Pass 2: crisp inner phosphor cores
            for r in 0..<rows {
                for c in 0..<columns {
                    guard let sample = sampler(c, r), sample.intensity > 0.02 else { continue }
                    let clamped = min(1.0, max(0.0, sample.intensity))
                    let cx = originX + (CGFloat(c) + 0.5) * cellW
                    let cy = originY + (CGFloat(r) + 0.5) * cellH
                    let activeSize = dotSize * (0.86 + 0.16 * clamped)
                    let activeRect = CGRect(
                        x: cx - activeSize * 0.5,
                        y: cy - activeSize * 0.5,
                        width: activeSize,
                        height: activeSize
                    )
                    context.fill(
                        dotPath(in: activeRect),
                        with: .color(sample.color.opacity(0.30 + 0.70 * clamped))
                    )

                    if clamped > 0.72 {
                        let coreSize = activeSize * 0.44
                        let coreRect = CGRect(
                            x: cx - coreSize * 0.5,
                            y: cy - coreSize * 0.5,
                            width: coreSize,
                            height: coreSize
                        )
                        context.fill(
                            dotPath(in: coreRect),
                            with: .color(Color.white.opacity(0.32 * (clamped - 0.5)))
                        )
                    }
                }
            }
        }
    }

    private func dotPath(in rect: CGRect) -> Path {
        switch dotShape {
        case .circle:
            return Path(ellipseIn: rect)
        case .roundedSquare:
            return Path(roundedRect: rect, cornerRadius: rect.width * 0.28)
        }
    }
}
