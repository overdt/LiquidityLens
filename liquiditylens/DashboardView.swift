//
//  DashboardView.swift
//  liquiditylens
//

import SwiftUI

struct DashboardView: View {
    @Bindable var state: LiquidityLensState

    private static let savedAtFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private static let relativeSavedFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Label("Runway at a glance", systemImage: "gauge.with.dots.needle.67percent")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                                .labelStyle(.titleAndIcon)
                                .imageScale(.small)

                            RunwayMeterView(runwayMonths: state.runwayMonths, health: state.health)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Cash position", systemImage: "banknote")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                            HStack {
                                metric(title: "On hand", value: state.cashOnHand.llCurrency())
                                Spacer()
                                metric(title: "Net / mo", value: state.netMonthlyCash.llCurrency(), positive: state.netMonthlyCash >= 0)
                            }
                            HStack {
                                metric(title: "Income", value: state.monthlyIncome.llCurrency())
                                Spacer()
                                metric(title: "Expenses", value: state.monthlyExpenses.llCurrency())
                            }
                        }
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Quick read")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                            Text(quickReadText)
                                .font(.footnote)
                                .foregroundStyle(LLTheme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("About this runway", systemImage: "info.circle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                                .labelStyle(.titleAndIcon)
                                .imageScale(.small)

                            Text(runwayMethodologyText)
                                .font(.footnote)
                                .foregroundStyle(LLTheme.muted)
                                .fixedSize(horizontal: false, vertical: true)

                            Divider()
                                .overlay(LLTheme.cardStroke.opacity(0.6))

                            Text(lastSavedFootnote)
                                .font(.caption)
                                .foregroundStyle(LLTheme.muted.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .background(LLTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("LiquidityLens")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private func metric(title: String, value: String, positive: Bool? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(LLTheme.muted)
            Text(value)
                .font(.body.weight(.semibold))
                .foregroundStyle(color(for: positive))
        }
    }

    private func color(for positive: Bool?) -> Color {
        guard let positive else { return .white }
        return positive ? LLTheme.runwayGreen : LLTheme.runwayRed
    }

    private var quickReadText: String {
        if state.monthlyBurn <= 0 {
            return "You are cash-flow positive this month. Keep tracking inflows so unexpected delays do not erode your buffer."
        }
        return "At \(state.monthlyBurn.llCurrency()) monthly burn, you have about \(String(format: "%.1f", state.runwayMonths)) months before cash runs out if nothing changes. Update Income & Expenses when books move."
    }

    private var runwayMethodologyText: String {
        """
        Runway divides cash on hand by monthly burn. Burn is expenses minus income, but only when that amount is positive (you are losing cash each month). It assumes burn stays roughly flat and does not model debt, receivables, taxes, or exact payment timing. Scenarios on the Scenarios tab use simple rules you tune there: staff cut uses two sliders or optional group rows (each row is that group’s monthly people-cost with its own cut %); the revenue-hit, new-contract, and defer-expense cards use the income kept %, added monthly income, and deferred dollar amount you set—still directional, not bank feeds. The Cash weeks tab projects rolling seven-day buckets from today: each week applies about seven-thirtieths of your monthly net from the Cash flow tab (rough 30-day month) plus dated cash items you enter on that tab (on or after today); those items are stored only on this device like your other inputs.
        """
    }

    private var lastSavedFootnote: String {
        if let d = state.lastRunwayInputsSavedAt {
            let rel = Self.relativeSavedFormatter.localizedString(for: d, relativeTo: Date())
            let abs = Self.savedAtFormatter.string(from: d)
            return "Figures for cash, income, and expenses are stored only on this device. Last saved \(rel) (\(abs))."
        }
        return "Figures for cash, income, and expenses are stored only on this device. They save when you change them or when you leave the app."
    }
}
