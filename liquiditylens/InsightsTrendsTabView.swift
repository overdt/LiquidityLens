//
//  InsightsTrendsTabView.swift
//

import SwiftUI

/// Single root tab so the system tab bar stays at five items (no “More” overflow).
/// Switches between recommendations and runway history with a segmented control.
struct InsightsTrendsTabView: View {
    @Bindable var state: LiquidityLensState

    private enum Subpage: Int, CaseIterable, Hashable {
        case insights = 0
        case trends = 1
    }

    @State private var subpage: Subpage = .insights
    @State private var confirmClearHistory = false
    @State private var showDuplicateSnapshotNote = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $subpage) {
                    Text("Insights").tag(Subpage.insights)
                    Text("Trends").tag(Subpage.trends)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 6)

                Group {
                    switch subpage {
                    case .insights:
                        RecommendationsInsightsScrollContent(state: state)
                    case .trends:
                        HistoryTrendsScrollContent(state: state)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .navigationTitle(subpage == .insights ? "Recommendations" : "History & Trends")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                if subpage == .trends {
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
                        .disabled(state.runwayHistorySnapshots.isEmpty)
                    }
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
