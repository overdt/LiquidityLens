//
//  HistoryTrendsView.swift
//

import Charts
import SwiftUI

/// Scroll content only (no `NavigationStack` / toolbar) for embedding in `InsightsTrendsTabView`.
struct HistoryTrendsScrollContent: View {
    @Bindable var state: LiquidityLensState

    private var snapshots: [RunwayHistorySnapshot] {
        state.runwayHistorySnapshots
    }

    private var chartYUpper: Double {
        let m = snapshots.map(\.runwayMonths).max() ?? 0
        return max(6, m + 2)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Log a snapshot whenever your books change. Each point stores this device’s cash, income, expenses, and baseline runway—nothing is read from your bank.")
                    .font(.footnote)
                    .foregroundStyle(LLTheme.muted)
                    .padding(.horizontal, 4)

                if snapshots.isEmpty {
                    LLGlassCard {
                        ContentUnavailableView(
                            "No snapshots yet",
                            systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("After you update Income & Expenses, tap Log snapshot in the toolbar to add your first point.")
                        )
                        .foregroundStyle(LLTheme.muted)
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    LLGlassCard {
                        Chart(snapshots) { snap in
                            LineMark(
                                x: .value("Date", snap.capturedAt),
                                y: .value("Months", snap.runwayMonths)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(LLTheme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                            AreaMark(
                                x: .value("Date", snap.capturedAt),
                                y: .value("Months", snap.runwayMonths)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [LLTheme.accent.opacity(0.35), LLTheme.accent.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            PointMark(
                                x: .value("Date", snap.capturedAt),
                                y: .value("Months", snap.runwayMonths)
                            )
                            .symbol(.circle)
                            .foregroundStyle(.white)
                            .annotation(position: .top) {
                                Text(snap.runwayMonths >= 90 ? "∞" : String(format: "%.1f", snap.runwayMonths))
                                    .font(.caption2.weight(.medium).monospacedDigit())
                                    .foregroundStyle(LLTheme.muted)
                            }
                        }
                        .chartYScale(domain: 0...chartYUpper)
                        .chartXAxis {
                            AxisMarks(values: .automatic) { _ in
                                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                    .foregroundStyle(Color.white.opacity(0.12))
                                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                                    .foregroundStyle(LLTheme.muted)
                            }
                        }
                        .chartYAxis {
                            AxisMarks(position: .leading) { value in
                                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                    .foregroundStyle(Color.white.opacity(0.12))
                                AxisValueLabel {
                                    if let d = value.as(Double.self) {
                                        Text(d >= 90 ? "∞" : String(format: "%.0f", d))
                                            .font(.caption2)
                                            .foregroundStyle(LLTheme.muted)
                                    }
                                }
                            }
                        }
                        .frame(height: 240)
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recent snapshots")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)
                            ForEach(Array(snapshots.reversed().prefix(25))) { snap in
                                HStack(alignment: .center, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(snap.capturedAt, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(LLTheme.label)
                                        Text("\(snap.cashOnHand.llCurrency()) cash · \(snap.monthlyIncome.llCurrency()) in · \(snap.monthlyExpenses.llCurrency()) out")
                                            .font(.caption2)
                                            .foregroundStyle(LLTheme.muted)
                                    }
                                    Spacer()
                                    Text(snap.runwayMonths >= 90 ? "∞ mo" : String(format: "%.1f mo", snap.runwayMonths))
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundStyle(LLTheme.accent)
                                    Button(role: .destructive) {
                                        state.removeRunwayHistorySnapshot(id: snap.id)
                                    } label: {
                                        Image(systemName: "trash.circle.fill")
                                            .font(.title3)
                                            .symbolRenderingMode(.hierarchical)
                                            .accessibilityLabel("Delete snapshot")
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                LLGlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Thresholds")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(LLTheme.label)
                        thresholdRow(color: LLTheme.runwayGreen, text: "6+ months — room to invest and hire cautiously")
                        thresholdRow(color: LLTheme.runwayYellow, text: "3–6 months — tighten AP and refresh forecasts weekly")
                        thresholdRow(color: LLTheme.runwayRed, text: "Under 3 months — prioritize cash preservation and financing options")
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .background(LLTheme.backgroundGradient.ignoresSafeArea())
    }

    private func thresholdRow(color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .padding(.top, 5)
            Text(text)
                .font(.footnote)
                .foregroundStyle(LLTheme.muted)
        }
    }
}

struct HistoryTrendsView: View {
    @Bindable var state: LiquidityLensState
    @State private var confirmClearHistory = false
    @State private var showDuplicateSnapshotNote = false

    private var snapshots: [RunwayHistorySnapshot] {
        state.runwayHistorySnapshots
    }

    var body: some View {
        NavigationStack {
            HistoryTrendsScrollContent(state: state)
                .navigationTitle("History & Trends")
                .navigationBarTitleDisplayMode(.large)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            let added = state.appendRunwayHistorySnapshot()
                            if !added {
                                showDuplicateSnapshotNote = true
                            }
                        } label: {
                            Label("Log snapshot", systemImage: "calendar.badge.plus")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear", role: .destructive) {
                            confirmClearHistory = true
                        }
                        .disabled(snapshots.isEmpty)
                    }
                }
                .confirmationDialog("Clear all runway snapshots?", isPresented: $confirmClearHistory, titleVisibility: .visible) {
                    Button("Clear all", role: .destructive) {
                        state.clearRunwayHistorySnapshots()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes every logged point on this device. It does not change your current Income & Expenses.")
                }
                .alert("Snapshot not saved", isPresented: $showDuplicateSnapshotNote) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("The same cash, income, and expenses were logged within the last two minutes.")
                }
        }
    }
}
