import SwiftUI

/// The look of a green P1-phosphor monitor.
enum Phosphor {
    static let green = Color(red: 0.26, green: 1.0, blue: 0.38)
    static let bright = Color(red: 0.78, green: 1.0, blue: 0.80)
    static let background = Color(red: 0.012, green: 0.035, blue: 0.020)
    static let font = Font.system(size: 17, weight: .regular, design: .monospaced)
    static let small = Font.system(size: 12, weight: .medium, design: .monospaced)

    static func color(for kind: Terminal.Kind) -> Color {
        switch kind {
        case .user: bright
        case .reply: green
        case .system: green.opacity(0.72)
        }
    }
}

extension View {
    /// Text that glows like it's burned into the glass.
    func glow(_ color: Color = Phosphor.green) -> some View {
        self
            .foregroundStyle(color)
            .shadow(color: Phosphor.green.opacity(0.75), radius: 2.5)
            .shadow(color: Phosphor.green.opacity(0.35), radius: 10)
    }
}

/// Scanlines, a dark vignette and a slow refresh band rolling down the tube.
struct CRTOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rolled = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                Canvas { ctx, size in
                    var y: CGFloat = 0
                    while y < size.height {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                                 with: .color(.black.opacity(0.30)))
                        y += 3
                    }
                }
                RadialGradient(colors: [.clear, .black.opacity(0.6)], center: .center,
                               startRadius: geo.size.height * 0.30, endRadius: geo.size.height * 0.78)
                if !reduceMotion {
                    LinearGradient(colors: [.clear, Phosphor.green.opacity(0.06), .clear],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 160)
                        .offset(y: rolled ? geo.size.height : -160)
                }
                RoundedRectangle(cornerRadius: 44)
                    .stroke(.black, lineWidth: 18)
                    .blur(radius: 14)
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) { rolled = true }
        }
    }
}
