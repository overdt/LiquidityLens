//
//  ScenarioSimulationView.swift
//

import SwiftUI
import Foundation

private extension View {
    /// Rounded, bordered region so numeric fields read as a single control (HIG: clear control boundaries).
    func llScenarioValueFieldChrome() -> some View {
        self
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

struct ScenarioSimulationView: View {
    @Bindable var state: LiquidityLensState
    @State private var showFiguresDisclaimer = false
    @State private var showCalculationDetails = false
    @State private var showPayrollModelHelp = false

    private var contractBumpBinding: Binding<Double> {
        Binding(
            get: { state.scenarioNewContractMonthlyBump },
            set: { v in
                state.scenarioNewContractMonthlyBump = min(
                    max(v, LLScenarioAssumptionBounds.newContractBump.lowerBound),
                    LLScenarioAssumptionBounds.newContractBump.upperBound
                )
            }
        )
    }

    private var deferAmountBinding: Binding<Double> {
        Binding(
            get: { state.scenarioDeferExpenseAmount },
            set: { v in
                state.scenarioDeferExpenseAmount = min(
                    max(v, LLScenarioAssumptionBounds.deferExpenseAmount.lowerBound),
                    LLScenarioAssumptionBounds.deferExpenseAmount.upperBound
                )
            }
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Tap a scenario to open its detail panel directly under that row. Choosing another scenario moves the panel.")
                        .font(.subheadline)
                        .foregroundStyle(LLTheme.label)

                    DisclosureGroup(isExpanded: $showFiguresDisclaimer) {
                        Text(LLCopy.figuresNotFromBank)
                            .font(.footnote)
                            .foregroundStyle(LLTheme.muted)
                            .padding(.top, 4)
                    } label: {
                        Text("About these figures")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(LLTheme.accent)
                    }
                    .tint(LLTheme.accent)

                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader("Scenarios")
                        VStack(spacing: 10) {
                            ForEach(state.scenarios) { scenario in
                                VStack(alignment: .leading, spacing: 0) {
                                    scenarioPickerRow(scenario)
                                    if state.selectedScenarioID == scenario.id {
                                        scenarioProjection(for: scenario)
                                            .padding(.top, 10)
                                            .transition(.opacity.combined(with: .move(edge: .top)))
                                    }
                                }
                            }
                        }
                    }

                    if state.selectedScenarioID == nil {
                        Text("Select a scenario to show runway, assumptions, and results.")
                            .font(.footnote)
                            .foregroundStyle(LLTheme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .background(LLTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Scenarios")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .onChange(of: state.selectedScenarioID) { _, _ in
                showCalculationDetails = false
                showPayrollModelHelp = false
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(LLTheme.muted)
            .textCase(.uppercase)
            .tracking(0.4)
    }

    private func scenarioFootnote(for kind: ScenarioKind) -> String {
        switch kind {
        case .staffCut:
            return "Models a payroll-like expense cut while holding other monthly categories flat; adjust below."
        case .revenueHit:
            return "Scales monthly income from the Cash flow tab; expenses stay the same here."
        case .newContract:
            return "Adds recurring monthly income on top of your Cash flow income."
        case .deferExpense:
            return "Removes a one-time amount from this month’s expenses (simplified test)."
        }
    }

    private func scenarioPickerRow(_ scenario: ScenarioOption) -> some View {
        let selected = state.selectedScenarioID == scenario.id
        return Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                state.selectedScenarioID = scenario.id
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: scenario.systemImage)
                    .font(.title3)
                    .foregroundStyle(selected ? LLTheme.accent : LLTheme.label)
                    .frame(width: 40, height: 40)
                    .background {
                        Circle()
                            .fill(selected ? LLTheme.accent.opacity(0.18) : Color.white.opacity(0.08))
                    }

                Text(scenario.title)
                    .font(.body.weight(selected ? .semibold : .regular))
                    .foregroundStyle(LLTheme.label)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(LLTheme.runwayGreen)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(LLTheme.muted.opacity(0.5))
                }
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(LLTheme.cardFill.opacity(selected ? 1.0 : 0.75))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(
                                selected ? LLTheme.accent.opacity(0.65) : LLTheme.cardStroke,
                                lineWidth: selected ? 1.5 : 1
                            )
                    }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(scenario.title)\(selected ? ", selected" : "")")
    }

    private func scenarioProjection(for s: ScenarioOption) -> some View {
        let projected = state.runwayMonthsAfterScenario(s)
        let delta = projected - state.runwayMonths
        let maxBar = max(state.runwayMonths, projected, 0.1)

        return LLGlassCard {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(scenarioFootnote(for: s.kind))
                        .font(.footnote)
                        .foregroundStyle(LLTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("Adjust")
                    scenarioAssumptionTuning(for: s)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(LLTheme.cardStroke.opacity(0.9), lineWidth: 1)
                        }
                }

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("Result")
                    HStack(alignment: .bottom, spacing: 16) {
                        barColumn(label: "Now", months: state.runwayMonths, maxMonths: maxBar, color: LLTheme.runwayYellow.opacity(0.85))
                        barColumn(label: "After", months: projected, maxMonths: maxBar, color: delta >= 0 ? LLTheme.runwayGreen : LLTheme.runwayRed)
                    }
                    .frame(height: 140)

                    HStack {
                        Text("Runway change")
                            .font(.subheadline)
                            .foregroundStyle(LLTheme.muted)
                        Spacer()
                        Text(String(format: "%+.1f months", delta))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(delta >= 0 ? LLTheme.runwayGreen : LLTheme.runwayRed)
                    }
                }

                DisclosureGroup(isExpanded: $showCalculationDetails) {
                    VStack(alignment: .leading, spacing: 10) {
                        let m = state.effectiveScenarioMultipliers(for: s)
                        Text("Income multiplier \(String(format: "%.3f", m.income)); expense multiplier \(String(format: "%.3f", m.expense)). Based on your Cash flow tab totals.")
                            .font(.footnote)
                            .foregroundStyle(LLTheme.muted)
                        Text(naturalLanguageSummary(for: s, projected: projected, delta: delta))
                            .font(.footnote)
                            .foregroundStyle(LLTheme.muted.opacity(0.95))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 6)
                } label: {
                    Text("Calculation details")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(LLTheme.accent)
                }
                .tint(LLTheme.accent)
            }
        }
    }

    @ViewBuilder
    private func scenarioAssumptionTuning(for s: ScenarioOption) -> some View {
        switch s.kind {
        case .staffCut:
            payrollCutTuning
        case .revenueHit:
            revenueHitTuning
        case .newContract:
            newContractTuning
        case .deferExpense:
            deferExpenseTuning
        }
    }

    private var revenueHitTuning: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Income you keep")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(LLTheme.label)
                Spacer()
                Text("\(Int((state.scenarioRevenueIncomeKeptMultiplier * 100).rounded()))%")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(LLTheme.accent)
            }
            Slider(value: $state.scenarioRevenueIncomeKeptMultiplier, in: LLScenarioAssumptionBounds.revenueIncomeKept, step: 0.05)
                .tint(LLTheme.accent)
            Text("≈ \(Int(((1 - state.scenarioRevenueIncomeKeptMultiplier) * 100).rounded()))% less revenue than your baseline month.")
                .font(.caption)
                .foregroundStyle(LLTheme.muted)
        }
    }

    private var newContractTuning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Extra income per month")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(LLTheme.label)
            TextField("Amount", value: contractBumpBinding, format: LLNumberFormats.currencyWholeUSD)
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(LLTheme.label)
                .multilineTextAlignment(.leading)
                .keyboardType(.numberPad)
                .llScenarioValueFieldChrome()
                .accessibilityLabel("Extra monthly income, dollars")
        }
    }

    private var deferExpenseTuning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bill to defer this month")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(LLTheme.label)
            TextField("Amount", value: deferAmountBinding, format: LLNumberFormats.currencyWholeUSD)
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(LLTheme.label)
                .multilineTextAlignment(.leading)
                .keyboardType(.numberPad)
                .llScenarioValueFieldChrome()
                .accessibilityLabel("Deferred expense amount, dollars")
        }
    }

    private var payrollCutTuning: some View {
        VStack(alignment: .leading, spacing: 16) {
            DisclosureGroup(isExpanded: $showPayrollModelHelp) {
                Group {
                    if state.usesPayrollBandBreakdown {
                        Text("Each row is aggregate monthly payroll-like cash cost for a band you define (for example engineering vs. G&A)—not a single employee. The cut percentage applies only to that row’s dollars so you can stress-test uneven reductions across bands.")
                    } else {
                        Text("The first slider is the portion of total monthly expenses you treat as payroll-like (cash compensation, payroll taxes, benefits, and labor-style contractors). The second slider is the percentage reduction applied only to that payroll-like bucket; rent, software, and other non-payroll categories stay flat in this scenario.")
                    }
                }
                .font(.footnote)
                .foregroundStyle(LLTheme.muted)
                .padding(.top, 4)
            } label: {
                Text("How this model works")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(LLTheme.accent)
            }
            .tint(LLTheme.accent)

            if state.usesPayrollBandBreakdown {
                if state.payrollBandsTotalCost > state.monthlyExpenses * 1.01 {
                    Label("Band costs sum to more than monthly expenses on the Cash flow tab. Non-payroll spend is modeled as the remainder—verify your inputs.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(LLTheme.runwayYellow)
                        .symbolRenderingMode(.hierarchical)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if state.payrollBandsTotalCost < 1 {
                    Label("Enter at least about $1 across rows, or we fall back to the two sliders below.", systemImage: "info.circle.fill")
                        .font(.caption)
                        .foregroundStyle(LLTheme.runwayYellow.opacity(0.95))
                        .symbolRenderingMode(.hierarchical)
                }

                ForEach(state.payrollBands) { band in
                    PayrollBandEditorRow(state: state, bandId: band.id)
                }

                HStack(spacing: 10) {
                    Button {
                        state.addPayrollBand()
                    } label: {
                        Label("Add band", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(LLTheme.accent)

                    Button("Two sliders") {
                        state.clearPayrollBandsUseSimpleModel()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(LLTheme.muted)
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Payroll-like share of expenses")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(percentWhole(state.payrollLikeShareOfExpenses))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(LLTheme.accent)
                    }
                    Slider(value: $state.payrollLikeShareOfExpenses, in: 0.2...0.9, step: 0.05)
                        .tint(LLTheme.accent)

                    HStack {
                        Text("Reduction on payroll-like bucket")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(Int(state.staffCostReductionPercent))%")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(LLTheme.accent)
                    }
                    Slider(value: $state.staffCostReductionPercent, in: 0...60, step: 5)
                        .tint(LLTheme.accent)
                }

                HStack(spacing: 10) {
                    Button {
                        state.seedSinglePayrollLumpFromShareEstimate()
                    } label: {
                        Label("Seed band from share", systemImage: "square.split.1x2")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(LLTheme.accent)

                    Button {
                        state.addPayrollBand()
                    } label: {
                        Label("Split into bands", systemImage: "person.3")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(LLTheme.accent)
                }
            }

            Text("Expenses in this scenario: × \(String(format: "%.2f", state.staffCutEffectiveExpenseMultiplier)) (~\(String(format: "%.0f", state.approxTotalExpenseReductionPercent))% vs Cash flow total)")
                .font(.caption)
                .foregroundStyle(LLTheme.muted)
        }
    }

    private func percentWhole(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    private func barColumn(label: String, months: Double, maxMonths: Double, color: Color) -> some View {
        let h = max(8, CGFloat(months / maxMonths) * 120)
        return VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color)
                .frame(width: 56, height: h)
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                }
            Text(months >= 90 ? "∞" : String(format: "%.1f", months))
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(LLTheme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func naturalLanguageSummary(for s: ScenarioOption, projected: Double, delta: Double) -> String {
        let base = String(format: "%.1f", state.runwayMonths)
        let after = projected >= 99 ? "a much longer horizon (you are near or above break-even on burn)" : String(format: "%.1f", projected)
        let direction = delta >= 0 ? "extends" : "shortens"
        var extra = ""
        switch s.kind {
        case .staffCut:
            if state.usesPayrollBandBreakdown {
                extra = " Reductions use per-band monthly totals—directional, not per-employee payroll."
            } else {
                extra = " Outcome depends on your payroll-like share assumption—directional only."
            }
        case .revenueHit:
            extra = ""
        case .newContract:
            extra = ""
        case .deferExpense:
            extra = ""
        }
        return "Baseline runway is \(base) months. \(s.title) \(direction) runway to roughly \(after) months under these assumptions.\(extra) See Insights for next steps."
    }
}

// MARK: - Pay band row

private struct PayrollBandEditorRow: View {
    @Bindable var state: LiquidityLensState
    let bandId: UUID

    private var band: PayrollBand? {
        state.payrollBands.first { $0.id == bandId }
    }

    var body: some View {
        Group {
            if let b = band {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        TextField("Group name", text: nameBinding)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(LLTheme.label)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .background {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(LLTheme.cardStroke, lineWidth: 1)
                                    }
                            }
                        Button(role: .destructive) {
                            state.removePayrollBand(id: bandId)
                        } label: {
                            Image(systemName: "trash.circle.fill")
                                .font(.title2)
                                .symbolRenderingMode(.hierarchical)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove band")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Monthly payroll-like cost (band)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(LLTheme.muted)
                        TextField("Amount", value: costBinding, format: LLNumberFormats.currencyWholeUSD)
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(LLTheme.label)
                            .multilineTextAlignment(.leading)
                            .keyboardType(.numberPad)
                            .llScenarioValueFieldChrome()
                            .accessibilityLabel("Monthly payroll-like cost for band, dollars")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Simulated cut (this band)")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(Int(b.simulatedCutPercent))%")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(LLTheme.accent)
                        }
                        Slider(value: cutBinding, in: 0...100, step: 5)
                            .tint(LLTheme.accent)
                    }
                }
                .padding(14)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(LLTheme.cardStroke.opacity(0.85), lineWidth: 1)
                        }
                }
            }
        }
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { band?.name ?? "" },
            set: { v in state.updatePayrollBand(id: bandId) { $0.name = v } }
        )
    }

    private var costBinding: Binding<Double> {
        Binding(
            get: { band?.monthlyCost ?? 0 },
            set: { v in
                let c = min(max(v, LLCashFlowEntryBounds.expenses.lowerBound), LLCashFlowEntryBounds.expenses.upperBound)
                state.updatePayrollBand(id: bandId) { $0.monthlyCost = c }
            }
        )
    }

    private var cutBinding: Binding<Double> {
        Binding(
            get: { band?.simulatedCutPercent ?? 0 },
            set: { v in state.updatePayrollBand(id: bandId) { $0.simulatedCutPercent = v } }
        )
    }
}
