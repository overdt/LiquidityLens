//
//  CashFlowInputView.swift
//

import Charts
import Foundation
import SwiftUI

private enum CashFlowField: Hashable {
    case cash, income, expenses
}

private struct CashMonthSlice: Identifiable, Equatable {
    let id: String
    let label: String
    let value: Double
    let color: Color
}

private struct CashMonthChartPack {
    let slices: [CashMonthSlice]
    let caption: String
}

struct CashFlowInputView: View {
    @Bindable var state: LiquidityLensState
    @FocusState private var focusedField: CashFlowField?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Update cash, income, and expenses—runway refreshes on the Dashboard. Values save on this device when you edit or leave the app.")
                            .font(.footnote)
                            .foregroundStyle(LLTheme.muted)
                        Text(LLCopy.figuresNotFromBank)
                            .font(.caption)
                            .foregroundStyle(LLTheme.muted.opacity(0.9))
                    }
                    .padding(.horizontal, 4)

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 18) {
                            amountRow(
                                title: "Cash on hand",
                                value: $state.cashOnHand,
                                globalRange: LLCashFlowEntryBounds.cash,
                                field: .cash
                            )
                            Divider().overlay(LLTheme.cardStroke)
                            amountRow(
                                title: "Monthly income",
                                value: $state.monthlyIncome,
                                globalRange: LLCashFlowEntryBounds.income,
                                field: .income
                            )
                            Divider().overlay(LLTheme.cardStroke)
                            amountRow(
                                title: "Monthly expenses",
                                value: $state.monthlyExpenses,
                                globalRange: LLCashFlowEntryBounds.expenses,
                                field: .expenses
                            )
                        }
                    }

                    LLGlassCard {
                        monthlyFlowDonut
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Summary")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                            HStack {
                                Text("Burn / mo")
                                Spacer()
                                Text(state.monthlyBurn.llCurrency())
                                    .foregroundStyle(state.monthlyBurn > 0 ? LLTheme.runwayYellow : LLTheme.runwayGreen)
                            }
                            .font(.footnote.weight(.medium))
                            HStack {
                                Text("Runway")
                                Spacer()
                                Text(state.runwayMonths >= 90 ? "Comfortable" : String(format: "%.1f mo", state.runwayMonths))
                                    .foregroundStyle(.white)
                            }
                            .font(.footnote.weight(.medium))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .background(LLTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Income & Expenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        clampFocusedFieldIfNeeded()
                        focusedField = nil
                    }
                }
            }
        }
    }

    private var monthlyFlowDonut: some View {
        let pack = Self.monthlyFlowChartPack(income: state.monthlyIncome, expenses: state.monthlyExpenses)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Monthly flow")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(LLTheme.label)

            if pack.slices.isEmpty {
                Text(pack.caption)
                    .font(.footnote)
                    .foregroundStyle(LLTheme.muted)
            } else {
                ZStack {
                    Chart(pack.slices) { slice in
                        SectorMark(
                            angle: .value("Amount", slice.value),
                            innerRadius: .ratio(0.56),
                            angularInset: 1.2
                        )
                        .foregroundStyle(slice.color)
                        .opacity(0.95)
                    }
                    .chartLegend(.hidden)
                    .frame(height: 210)

                    VStack(spacing: 4) {
                        Text("Cash on hand")
                            .font(.caption)
                            .foregroundStyle(LLTheme.muted)
                        Text(state.cashOnHand.llCurrency())
                            .font(.title2.weight(.bold))
                            .foregroundStyle(LLTheme.label)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        Text("\(state.netMonthlyCash.llCurrency()) / mo net")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(state.netMonthlyCash >= 0 ? LLTheme.runwayGreen : LLTheme.runwayRed)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 140)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(pack.slices) { s in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(s.color)
                                .frame(width: 9, height: 9)
                            Text(s.label)
                                .font(.caption)
                                .foregroundStyle(LLTheme.label)
                            Spacer()
                            Text(s.value.llCurrency())
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(LLTheme.muted)
                        }
                    }
                }

                Text(pack.caption)
                    .font(.caption2)
                    .foregroundStyle(LLTheme.muted.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// When income covers expenses, the pie is **income** split into expenses vs net. When expenses exceed income, the pie is **expenses** split into the part covered by income vs burn.
    private static func monthlyFlowChartPack(income: Double, expenses: Double) -> CashMonthChartPack {
        let inc = max(0, income)
        let exp = max(0, expenses)

        if inc < 1, exp < 1 {
            return CashMonthChartPack(slices: [], caption: "Enter monthly income and expenses to see how income splits against spend.")
        }

        if inc < 1, exp >= 1 {
            let s = CashMonthSlice(id: "exp", label: "Monthly expenses", value: exp, color: LLTheme.runwayYellow)
            return CashMonthChartPack(
                slices: [s],
                caption: "Income is about zero on these inputs—chart shows expenses only."
            )
        }

        if inc >= 1, exp <= inc {
            var slices: [CashMonthSlice] = []
            if exp >= 1 {
                slices.append(CashMonthSlice(id: "exp", label: "Expenses", value: exp, color: LLTheme.runwayYellow))
            }
            let net = inc - exp
            if net >= 1 {
                slices.append(CashMonthSlice(id: "net", label: "Net after expenses", value: net, color: LLTheme.runwayGreen))
            }
            if slices.isEmpty {
                slices.append(CashMonthSlice(id: "net", label: "Net after expenses", value: max(inc, 1), color: LLTheme.runwayGreen))
            }
            return CashMonthChartPack(
                slices: slices,
                caption: "Whole pie equals monthly income: what you spend this month vs what is left."
            )
        }

        let burn = exp - inc
        let slices: [CashMonthSlice] = [
            CashMonthSlice(id: "inc", label: "Income (covers part)", value: inc, color: LLTheme.accent),
            CashMonthSlice(id: "burn", label: "Spend beyond income", value: burn, color: LLTheme.runwayRed)
        ]
        return CashMonthChartPack(
            slices: slices,
            caption: "Whole pie equals monthly expenses: how much is covered by income vs cash burn beyond it."
        )
    }

    private func clampFocusedFieldIfNeeded() {
        state.cashOnHand = clamped(state.cashOnHand, range: LLCashFlowEntryBounds.cash)
        state.monthlyIncome = clamped(state.monthlyIncome, range: LLCashFlowEntryBounds.income)
        state.monthlyExpenses = clamped(state.monthlyExpenses, range: LLCashFlowEntryBounds.expenses)
    }

    private func amountRow(
        title: String,
        value: Binding<Double>,
        globalRange: ClosedRange<Double>,
        field: CashFlowField
    ) -> some View {
        let clampedBinding = clampBinding(value, to: globalRange)

        return VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(LLTheme.label)

            TextField("Amount", value: clampedBinding, format: LLNumberFormats.currencyWholeUSD)
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(LLTheme.label)
                .multilineTextAlignment(.leading)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: field)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityLabel("\(title), amount in dollars")
                .accessibilityHint("Maximum \(globalRange.upperBound.llCurrency())")
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.1))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(LLTheme.accent.opacity(0.35), lineWidth: 1)
                        }
                }
        }
    }

    private func clampBinding(_ value: Binding<Double>, to range: ClosedRange<Double>) -> Binding<Double> {
        Binding(
            get: { value.wrappedValue },
            set: { value.wrappedValue = clamped($0, range: range) }
        )
    }

    private func clamped(_ v: Double, range: ClosedRange<Double>) -> Double {
        min(max(v, range.lowerBound), range.upperBound)
    }
}
