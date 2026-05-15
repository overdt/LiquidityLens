//
//  DesignSystem.swift
//  liquiditylens
//

import SwiftUI
import Foundation

enum LLTheme {
    static let bgTop = Color(red: 0.04, green: 0.07, blue: 0.15)
    static let bgMid = Color(red: 0.11, green: 0.15, blue: 0.35)
    static let bgBottom = Color(red: 0.06, green: 0.22, blue: 0.28)

    static let cardFill = Color.white.opacity(0.08)
    static let cardStroke = Color.white.opacity(0.14)
    static let muted = Color.white.opacity(0.65)
    static let label = Color.white.opacity(0.88)

    static let runwayGreen = Color(red: 0.2, green: 0.85, blue: 0.55)
    static let runwayYellow = Color(red: 1.0, green: 0.82, blue: 0.35)
    static let runwayRed = Color(red: 1.0, green: 0.38, blue: 0.42)
    static let accent = Color(red: 0.45, green: 0.78, blue: 0.95)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: bgTop, location: 0),
                .init(color: bgMid, location: 0.45),
                .init(color: bgBottom, location: 1)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Short strings reused on multiple screens so trust messaging stays consistent.
enum LLCopy {
    static let figuresNotFromBank = "Figures are only what you enter here—they are not read from your bank or accounting software."
}

/// Shared numeric formats for `TextField` and labels. Uses `en_US` so whole-dollar currency shows **comma grouping** (e.g. $1,234,567) and still parses user-typed separators.
enum LLNumberFormats {
    static let currencyWholeUSD: FloatingPointFormatStyle<Double>.Currency = {
        FloatingPointFormatStyle<Double>.Currency(code: "USD", locale: Locale(identifier: "en_US"))
            .precision(.fractionLength(0))
    }()
}

struct LLGlassCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(18)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(LLTheme.cardFill.opacity(0.85))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(LLTheme.cardStroke, lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 18, x: 0, y: 10)
            }
    }
}

extension Double {
    func llCurrency(prefix: String = "$") -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencySymbol = prefix
        f.locale = Locale(identifier: "en_US")
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        f.usesGroupingSeparator = true
        f.groupingSize = 3
        return f.string(from: NSNumber(value: self)) ?? "\(prefix)0"
    }
}
