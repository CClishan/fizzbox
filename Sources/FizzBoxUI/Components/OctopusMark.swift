import CoreGraphics

public enum OctopusMark {
    private static let outline: [CGPoint] = OctopusMotionData.pointData
        .split(separator: " ")
        .compactMap { pair in
            let coordinates = pair.split(separator: ",")
            guard coordinates.count == 2,
                  let x = Double(coordinates[0]),
                  let y = Double(coordinates[1]) else {
                return nil
            }
            return CGPoint(x: x, y: y)
        }

    public static func draw(in context: CGContext, bounds: CGRect, color: CGColor) {
        guard bounds.width > 0, bounds.height > 0, outline.count >= 3 else { return }
        let width = OctopusMotionData.viewWidth
        let height = OctopusMotionData.viewHeight
        let scale = min(bounds.width / width, bounds.height / height)
        guard scale.isFinite, scale > 0 else { return }
        context.saveGState()
        context.translateBy(x: bounds.midX - width * scale / 2, y: bounds.midY + height * scale / 2)
        context.scaleBy(x: scale, y: -scale)
        context.beginPath()
        context.addLines(between: outline)
        context.closePath()
        let pupilDiameter = 11.0
        for centerX in [31.94, 52.53] {
            context.addEllipse(in: CGRect(
                x: centerX - pupilDiameter / 2, y: 37.28 - pupilDiameter / 2,
                width: pupilDiameter, height: pupilDiameter
            ))
        }
        context.setFillColor(color)
        context.fillPath(using: .evenOdd)
        context.restoreGState()
    }
}
