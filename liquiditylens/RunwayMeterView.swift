//
//  RunwayMeterView.swift
//  liquiditylens
//

import SwiftUI

struct RunwayMeterView: View {
    /// Display cap for gauge (months)
    var maxMonths: Double = 12
    var runwayMonths: Double
    var health: RunwayHealth

    private var fill: CGFloat {
        let capped = min(max(runwayMonths, 0), maxMonths)
        return CGFloat(capped / maxMonths)
    }

    private var meterGradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [
                LLTheme.runwayRed,
                LLTheme.runwayYellow,
                LLTheme.runwayGreen
            ]),
            center: .center,
            startAngle: .degrees(180),
            endAngle: .degrees(0)
        )
    }

    private var runwayValueLabel: String {
        if runwayMonths >= 90 { return "Comfortable buffer" }
        return String(format: "%.1f months of runway", runwayMonths)
    }

    var body: some View {
        VStack(spacing: 0) {
            arcGauge
                .frame(maxWidth: .infinity)
                // Do not clip or hard-cap height: trimmed circles still layout as a full square;
                // a small viewport would slice off the entire stroke.

            VStack(spacing: 6) {
                if runwayMonths >= 90 {
                    Text("∞")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.75)
                    Text("months")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(LLTheme.muted)
                } else {
                    Text(String(format: "%.1f", runwayMonths))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.75)
                        .monospacedDigit()
                    Text("months runway")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(LLTheme.muted)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.top, 10)

            HStack(alignment: .center, spacing: 10) {
                healthSymbolBadge
                Text(health.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(healthColor)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(health.label). \(runwayValueLabel)")
    }

    /// Semicircle track + fill only (no labels). Trims still layout as a full square — do not clip to a short viewport.
    private var arcGauge: some View {
        let line: CGFloat = 20
        let diameter: CGFloat = 168

        return ZStack {
            Circle()
                .trim(from: 0.5, to: 1.0)
                .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(180))
                .frame(width: diameter, height: diameter)

            Circle()
                .trim(from: 0.5, to: 0.5 + 0.5 * fill)
                .stroke(meterGradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(180))
                .frame(width: diameter, height: diameter)
                .shadow(color: healthGlow.opacity(0.5), radius: 14, y: 4)
        }
    }

    private var healthSymbolBadge: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(health == .strong ? 0.12 : 0.08))
                .frame(width: 48, height: 48)
                .overlay {
                    Circle()
                        .stroke(healthColor.opacity(0.35), lineWidth: 1)
                }

            Image(systemName: health.systemImage)
                .font(.system(size: 21, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(healthColor)
                .accessibilityHidden(true)
        }
        .accessibilityHidden(true)
    }

    private var healthColor: Color {
        switch health {
        case .strong: return LLTheme.runwayGreen
        case .watch: return LLTheme.runwayYellow
        case .critical: return LLTheme.runwayRed
        }
    }

    private var healthGlow: Color {
        healthColor
    }
}
