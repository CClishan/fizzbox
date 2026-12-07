import CoreGraphics

public enum OctopusMark {
    private static let outline = OctopusMotionData.pointData.split(separator: " ").map { pair in
        let coordinates = pair.split(separator: ",")
        return CGPoint(x: Double(coordinates[0])!, y: Double(coordinates[1])!)
    }

    public static func draw(in context: CGContext, bounds: CGRect, color: CGColor) {
        let width = OctopusMotionData.viewWidth
        let height = OctopusMotionData.viewHeight
        let scale = min(bounds.width / width, bounds.height / height)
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
