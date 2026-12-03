import SwiftUI

/// Home screen backdrop: a soft blue field with a winding road and a dashed
/// centre line. Calm enough that the cards on top stay easy to read.
struct HomeBackground: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let rect = CGRect(origin: .zero, size: size)
            ctx.fill(Path(rect), with: .linearGradient(
                Gradient(stops: [.init(color: Self.top, location: 0), .init(color: Self.base, location: 0.45)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))

            var road = Path()
            road.move(to: CGPoint(x: 0.88 * w, y: -0.05 * h))
            road.addCurve(to: CGPoint(x: 0.16 * w, y: 0.52 * h),
                          control1: CGPoint(x: 0.98 * w, y: 0.18 * h),
                          control2: CGPoint(x: 0.02 * w, y: 0.30 * h))
            road.addCurve(to: CGPoint(x: 0.78 * w, y: 1.06 * h),
                          control1: CGPoint(x: 0.30 * w, y: 0.74 * h),
                          control2: CGPoint(x: 0.95 * w, y: 0.80 * h))
            let width = min(w * 0.31, 140)
            ctx.stroke(road, with: .color(Self.edge), style: StrokeStyle(lineWidth: width + 10, lineCap: .round))
            ctx.stroke(road, with: .color(Self.asphalt), style: StrokeStyle(lineWidth: width, lineCap: .round))
            ctx.stroke(road, with: .color(Self.dash), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [18, 16]))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private static let top = Color(light: 0xDCE7FF, dark: 0x12204A)
    private static let base = Color(light: 0xEDF2FD, dark: 0x0A1020)
    private static let asphalt = Color(light: 0xDFE7F8, dark: 0x131C33)
    private static let edge = Color(light: 0xCFDAF3, dark: 0x1C2847)
    private static let dash = Color(light: 0xFFFFFF, dark: 0x2C3B63)
}
