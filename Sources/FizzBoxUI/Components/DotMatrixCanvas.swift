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
    public var isGlassBackdrop: Bool = false
    public var sampler: (Int, Int) -> DotMatrixSample?

    public init(
        columns: Int,
        rows: Int,
        dotShape: DotShape = .circle,
        dotFillRatio: CGFloat = 0.64,
        unlitColor: Color = GlancePalette.matrixWell,
        isGlassBackdrop: Bool = false,
        sampler: @escaping (Int, Int) -> DotMatrixSample?
    ) {
        self.columns = max(1, columns)
        self.rows = max(1, rows)
        self.dotShape = dotShape
        self.dotFillRatio = dotFillRatio
        self.unlitColor = unlitColor
        self.isGlassBackdrop = isGlassBackdrop
        self.sampler = sampler
    }

    private struct BucketKey: Hashable {
        let color: Color
        let bucket: Int
    }

    private static let bloomOpacities: [Double] = [0.16, 0.28, 0.42]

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

            let samples = Self.sampleGrid(columns: columns, rows: rows, sampler: sampler)

            var wellPath = Path()
            var bloomPaths: [BucketKey: Path] = [:]
            var corePaths: [BucketKey: Path] = [:]
            var hotCorePath = Path()

            for r in 0..<rows {
                for c in 0..<columns {
                    let sample = samples[r * columns + c]
                    let cx = originX + (CGFloat(c) + 0.5) * cellW
                    let cy = originY + (CGFloat(r) + 0.5) * cellH
                    let wellRect = CGRect(
                        x: cx - dotSize * 0.5,
                        y: cy - dotSize * 0.5,
                        width: dotSize,
                        height: dotSize
                    )
                    addDot(to: &wellPath, in: wellRect)

                    guard let sample, sample.intensity > 0.02 else { continue }
                    let clamped = min(1.0, max(0.0, sample.intensity))

                    if sample.glow > 0.05 {
                        let glowStrength = clamped * min(1.0, max(0.0, sample.glow))
                        let glowBucket = min(2, max(0, Int(glowStrength * 3.0)))
                        let glowDiameter = dotSize * (1.85 + 0.85 * sample.glow)
                        let glowRect = CGRect(
                            x: cx - glowDiameter * 0.5,
                            y: cy - glowDiameter * 0.5,
                            width: glowDiameter,
                            height: glowDiameter
                        )
                        let key = BucketKey(color: sample.color, bucket: glowBucket)
                        var bloomPath = bloomPaths[key] ?? Path()
                        bloomPath.addEllipse(in: glowRect)
                        bloomPaths[key] = bloomPath
                    }

                    let intensityBucket = min(4, max(0, Int(clamped * 5.0)))
                    let activeSize = dotSize * (0.86 + 0.16 * clamped)
                    let activeRect = CGRect(
                        x: cx - activeSize * 0.5,
                        y: cy - activeSize * 0.5,
                        width: activeSize,
                        height: activeSize
                    )
                    let coreKey = BucketKey(color: sample.color, bucket: intensityBucket)
                    var corePath = corePaths[coreKey] ?? Path()
                    addDot(to: &corePath, in: activeRect)
                    corePaths[coreKey] = corePath

                    if clamped > 0.72 {
                        let coreSize = activeSize * 0.44
                        let coreRect = CGRect(
                            x: cx - coreSize * 0.5,
                            y: cy - coreSize * 0.5,
                            width: coreSize,
                            height: coreSize
                        )
                        addDot(to: &hotCorePath, in: coreRect)
                    }
                }
            }

            context.fill(wellPath, with: .color(isGlassBackdrop ? Color.white.opacity(0.08) : unlitColor))

            if !bloomPaths.isEmpty {
                context.drawLayer { layer in
                    layer.addFilter(.blur(radius: max(1.0, dotSize * 0.9)))
                    for (key, path) in bloomPaths {
                        layer.fill(path, with: .color(key.color.opacity(Self.bloomOpacities[key.bucket])))
                    }
                }
            }

            for (key, path) in corePaths {
                let tier = (Double(key.bucket) + 0.5) / 5.0
                context.fill(path, with: .color(key.color.opacity(0.30 + 0.70 * tier)))
            }

            context.fill(hotCorePath, with: .color(Color.white.opacity(0.22)))
        }
    }

    private func addDot(to path: inout Path, in rect: CGRect) {
        switch dotShape {
        case .circle:
            path.addEllipse(in: rect)
        case .roundedSquare:
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: rect.width * 0.28, height: rect.width * 0.28))
        }
    }

    static func sampleGrid(
        columns: Int,
        rows: Int,
        sampler: (Int, Int) -> DotMatrixSample?
    ) -> [DotMatrixSample?] {
        var samples: [DotMatrixSample?] = []
        samples.reserveCapacity(columns * rows)
        for row in 0..<rows {
            for column in 0..<columns {
                samples.append(sampler(column, row))
            }
        }
        return samples
    }
}
