import SwiftUI

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: 1)
    }
}

enum AccentChoice: String, CaseIterable, Identifiable {
    case cyan = "#00E5FF", green = "#39FF14", magenta = "#FF2BD6", amber = "#FFB000", red = "#FF3B5C"
    var id: String { rawValue }
    var color: Color { Color(hex: rawValue) }
}

/// Фон: чистый #000000 на OLED iPhone X или тёмно-серый.
struct NovaBackground: View {
    @EnvironmentObject private var app: AppState
    var body: some View {
        (app.oledBlack ? Color.black : Color(white: 0.09)).ignoresSafeArea()
    }
}

/// Полупрозрачная «стеклянная» карточка.
struct NovaCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
            )
    }
}

extension View {
    func novaCard() -> some View { modifier(NovaCard()) }
}

/// Общий вид списков на тёмном фоне.
struct NovaListStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(NovaBackground())
    }
}

extension View {
    func novaList() -> some View { modifier(NovaListStyle()) }
}

/// Системный share sheet.
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}
