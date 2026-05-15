//
//  RecommendationsInsightsView.swift
//  liquiditylens
//

import SwiftUI

/// Scroll content only (no `NavigationStack`) so it can live inside `InsightsTrendsTabView`.
struct RecommendationsInsightsScrollContent: View {
    @Bindable var state: LiquidityLensState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                LLGlassCard {
                    HStack(spacing: 12) {
                        Image(systemName: "lightbulb.max.fill")
                            .font(.title2)
                            .foregroundStyle(LLTheme.runwayYellow)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Practical next steps")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(LLCopy.figuresNotFromBank)
                                .font(.caption)
                                .foregroundStyle(LLTheme.muted)
                            Text("Suggestions follow your Runway tab math and update when cash, income, or expenses change.")
                                .font(.caption)
                                .foregroundStyle(LLTheme.muted.opacity(0.95))
                        }
                    }
                }

                ForEach(Array(state.insights.enumerated()), id: \.element.id) { index, item in
                    LLGlassCard {
                        HStack(alignment: .top, spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(Color.white.opacity(0.1))
                                    .frame(width: 40, height: 40)
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(LLTheme.accent)
                            }
                            Image(systemName: item.symbol)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(LLTheme.accent)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 8) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(LLTheme.label)
                                Text(item.detail)
                                    .font(.footnote)
                                    .foregroundStyle(LLTheme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .background(LLTheme.backgroundGradient.ignoresSafeArea())
    }
}

struct RecommendationsInsightsView: View {
    @Bindable var state: LiquidityLensState

    var body: some View {
        NavigationStack {
            RecommendationsInsightsScrollContent(state: state)
                .navigationTitle("Recommendations")
                .navigationBarTitleDisplayMode(.large)
                .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }
}
