import SwiftUI
import UIKit

/// Transparent Greek-key linework over the system-provided keyboard surface.
struct GreekKeyboardBackground: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast

  private var isDark: Bool { self.colorScheme == .dark }

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      ZStack {
        // Broadly spaced frets suggest engraved stone; the center stays quiet for the mic halo.
        Canvas { context, canvasSize in
          let unit: CGFloat = 4
          var field = Path()
          let rowSpacing: CGFloat = 53
          for row in 0...Int(canvasSize.height / rowSpacing) {
            Self.appendMeander(to: &field, width: canvasSize.width + 40,
              origin: CGPoint(x: row.isMultiple(of: 2) ? -16 : -32,
                y: CGFloat(row) * rowSpacing + 20), unit: unit)
          }
          context.stroke(field, with: .color(self.engraving.opacity(self.isDark ? 0.08 : 0.055)),
            style: StrokeStyle(lineWidth: 0.7, lineCap: .square, lineJoin: .miter))
        }
        .mask {
          RadialGradient(colors: [.black.opacity(0.15), .black], center: .init(x: 0.5, y: 0.39),
            startRadius: 30, endRadius: max(100, min(size.width * 0.55, 240)))
        }

        // The crisp, smaller border is readable on a phone without becoming a second focal point.
        Canvas { context, canvasSize in
          let unit: CGFloat = 1.65
          let height = unit * 8
          var border = Path()
          Self.appendMeander(to: &border, width: canvasSize.width,
            origin: CGPoint(x: 0, y: 5), unit: unit)
          Self.appendMeander(to: &border, width: canvasSize.width,
            origin: CGPoint(x: 0, y: max(5, canvasSize.height - height - 4)), unit: unit)
          context.stroke(border, with: .color(self.engraving.opacity(self.borderOpacity)),
            style: StrokeStyle(lineWidth: 0.85, lineCap: .square, lineJoin: .miter))

        }
      }
    }
    .clipped()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private var engraving: Color {
    self.isDark
      ? Color(red: 0.82, green: 0.69, blue: 0.43)
      : Color(red: 0.49, green: 0.36, blue: 0.20)
  }

  private var borderOpacity: Double {
    self.contrast == .increased ? 0.12 : (self.isDark ? 0.16 : 0.14)
  }

  /// Alternating square hooks form a continuous horizontal meander, with no text or symbols.
  private static func appendMeander(to path: inout Path, width: CGFloat, origin: CGPoint, unit: CGFloat) {
    let hook: [CGPoint] = [
      .init(x: 0, y: 0), .init(x: 6, y: 0), .init(x: 6, y: 6),
      .init(x: 2, y: 6), .init(x: 2, y: 2), .init(x: 4, y: 2),
      .init(x: 4, y: 4), .init(x: 0, y: 4), .init(x: 0, y: 8),
      .init(x: 8, y: 8),
    ]
    let count = Int(ceil(width / (unit * 8))) + 1
    for index in 0..<count {
      for (pointIndex, point) in hook.enumerated() {
        let y = index.isMultiple(of: 2) ? point.y : 8 - point.y
        let position = CGPoint(x: origin.x + (CGFloat(index) * 8 + point.x) * unit,
          y: origin.y + y * unit)
        if index == 0 && pointIndex == 0 {
          path.move(to: position)
        } else {
          path.addLine(to: position)
        }
      }
    }
  }
}

extension UIColor {
  /// Neutral key surfaces blend with the system keyboard around the transparent ornament.
  static var logosKeyBackground: UIColor {
    UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? .systemGray4
        : .white
    }
  }

  static var logosKeyPressedBackground: UIColor {
    UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? .systemGray2
        : .systemGray4
    }
  }
}
