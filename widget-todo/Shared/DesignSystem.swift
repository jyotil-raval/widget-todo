import SwiftUI
import SwiftData
import UIKit

// MARK: - Palette
//
// "Temperature of urgency": each bucket's color reads hot-to-cool as the task's
// time horizon recedes — Today is warmer than Someday. Brass is the ledger's
// one warm neutral, used for anything interactive or settled/done.

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }

    static let ledger = Color(light: Color(hex: 0xF6F1E7), dark: Color(hex: 0x1B1712))
    static let ink = Color(light: Color(hex: 0x211D17), dark: Color(hex: 0xF3ECDF))
    static let ember = Color(light: Color(hex: 0xD8452A), dark: Color(hex: 0xF2775A))
    static let dusk = Color(light: Color(hex: 0x3E4C86), dark: Color(hex: 0x8791C4))
    static let moss = Color(light: Color(hex: 0x4B6357), dark: Color(hex: 0x7E9686))
    static let brass = Color(light: Color(hex: 0x9C6B14), dark: Color(hex: 0xD9A94C))
}

extension TaskCategory {
    /// Bucket color for the leading "spine" bar — the app's signature device.
    var spineColor: Color {
        switch self {
        case .today: .ember
        case .tomorrow: .dusk
        case .someday: .moss
        case .completed: .brass
        }
    }
}

// MARK: - Type

extension Font {
    static func ledgerHeader(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func ledgerMono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// MARK: - Signature components

/// A colored bar on the leading edge of a row, denoting its bucket. Echoes the
/// tabbed dividers of a physical day-ledger; used identically in-app and in the widget.
struct SpineRow<Content: View>: View {
    let color: Color
    @ViewBuilder var content: () -> Content

    var body: some View {
        // The bar is an overlay, not an HStack sibling: a Shape has no intrinsic
        // height, so as a sibling it stretches to fill whatever height the parent
        // hands it. As an overlay it's proposed the content's own height instead.
        content()
            .padding(.leading, 13)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 3)
            }
    }
}

/// Serif eyebrow label + monospaced tally, used atop every bucket list and widget section.
struct LedgerEyebrow: View {
    let title: String
    let count: Int
    var tint: Color = .brass

    var body: some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.ledgerHeader(12, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Color.ink.opacity(0.65))
            Spacer(minLength: 0)
            if count > 0 {
                Text("\(count)")
                    .font(.ledgerMono(12, weight: .medium))
                    .foregroundStyle(tint)
            }
        }
    }
}
