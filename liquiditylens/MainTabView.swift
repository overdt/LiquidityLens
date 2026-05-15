//
//  MainTabView.swift
//  liquiditylens
//

import SwiftUI

struct MainTabView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var state = LiquidityLensState()

    var body: some View {
        TabView {
            DashboardView(state: state)
                .tabItem {
                    Label("Runway", systemImage: "gauge.with.dots.needle.67percent")
                }

            CashFlowInputView(state: state)
                .tabItem {
                    Label("Cash flow", systemImage: "dollarsign.arrow.circlepath")
                }

            CashTimelineView(state: state)
                .tabItem {
                    Label("Cash weeks", systemImage: "calendar")
                }

            ScenarioSimulationView(state: state)
                .tabItem {
                    Label("Scenarios", systemImage: "wand.and.stars")
                }

            InsightsTrendsTabView(state: state)
                .tabItem {
                    Label("Insights", systemImage: "sparkles.rectangle.stack")
                }
        }
        .tint(LLTheme.accent)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
        .onChange(of: state.cashOnHand) { _, _ in state.persistRunwayInputs() }
        .onChange(of: state.monthlyIncome) { _, _ in state.persistRunwayInputs() }
        .onChange(of: state.monthlyExpenses) { _, _ in state.persistRunwayInputs() }
        .onChange(of: state.payrollLikeShareOfExpenses) { _, _ in state.persistScenarioAssumptions() }
        .onChange(of: state.staffCostReductionPercent) { _, _ in state.persistScenarioAssumptions() }
        .onChange(of: state.scenarioRevenueIncomeKeptMultiplier) { _, _ in state.persistScenarioAssumptions() }
        .onChange(of: state.scenarioNewContractMonthlyBump) { _, _ in state.persistScenarioAssumptions() }
        .onChange(of: state.scenarioDeferExpenseAmount) { _, _ in state.persistScenarioAssumptions() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                state.persistScenarioAssumptions()
                state.persistRunwayInputs()
                state.persistCashTimelineEvents()
                state.persistRunwayHistorySnapshots()
            }
        }
    }
}
