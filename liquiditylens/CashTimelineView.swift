//
//  CashTimelineView.swift
//

import Foundation
import SwiftUI

struct CashTimelineView: View {
    @Bindable var state: LiquidityLensState
    @State private var editorEvent: CashTimelineEvent?
    @State private var isNewEvent = false

    private var projections: [CashWeekProjectionRow] {
        state.cashWeekProjections(weeks: 12)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Twelve rolling weeks from today. Each week applies your monthly net from the Cash flow tab, spread as about seven-thirtieths of that net (rough 30-day month), plus any dated items you add below on or after today.")
                        .font(.footnote)
                        .foregroundStyle(LLTheme.muted)
                        .padding(.horizontal, 4)

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Week-by-week projected cash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(LLTheme.label)

                            ForEach(projections) { row in
                                weekRow(row)
                                if row.weekIndex < projections.count - 1 {
                                    Divider().overlay(LLTheme.cardStroke.opacity(0.7))
                                }
                            }
                        }
                    }

                    LLGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Dated items")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(LLTheme.label)
                                Spacer()
                                Button {
                                    isNewEvent = true
                                    editorEvent = CashTimelineEvent(
                                        occurrenceDate: Calendar.current.startOfDay(for: Date()),
                                        amountSigned: 0,
                                        title: ""
                                    )
                                } label: {
                                    Label("Add", systemImage: "plus.circle.fill")
                                        .font(.subheadline.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                .tint(LLTheme.accent)
                            }

                            if state.cashTimelineEvents.isEmpty {
                                Text("No items yet. Add receivables, big payables, or other dated cash you already know about.")
                                    .font(.footnote)
                                    .foregroundStyle(LLTheme.muted)
                            } else {
                                ForEach(state.cashTimelineEvents) { ev in
                                    eventRow(ev)
                                }
                            }
                        }
                    }

                    Text(LLCopy.figuresNotFromBank)
                        .font(.caption2)
                        .foregroundStyle(LLTheme.muted.opacity(0.85))
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .background(LLTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Cash weeks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(item: $editorEvent) { ev in
                CashTimelineEventEditorSheet(
                    event: ev,
                    isNew: isNewEvent,
                    onSave: { saved in
                        if isNewEvent {
                            state.addCashTimelineEvent(saved)
                        } else {
                            state.updateCashTimelineEvent(saved)
                        }
                        editorEvent = nil
                    },
                    onDelete: {
                        state.removeCashTimelineEvent(id: ev.id)
                        editorEvent = nil
                    },
                    onCancel: {
                        editorEvent = nil
                    }
                )
            }
        }
    }

    private func weekRow(_ row: CashWeekProjectionRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Week \(row.weekIndex + 1)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(LLTheme.muted)
                Spacer()
                Text(row.endCash.llCurrency())
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(row.endCash < 0 ? LLTheme.runwayRed : LLTheme.label)
            }
            Text(row.label)
                .font(.caption)
                .foregroundStyle(LLTheme.muted)
            HStack(spacing: 12) {
                Text("Base \(row.recurringNet.llCurrency())")
                Text("Items \(row.eventsNet.llCurrency())")
                Text("Net \(row.totalNet.llCurrency())")
            }
            .font(.caption2)
            .foregroundStyle(LLTheme.muted.opacity(0.85))
        }
    }

    private func eventRow(_ ev: CashTimelineEvent) -> some View {
        Button {
            isNewEvent = false
            editorEvent = ev
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ev.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(LLTheme.label)
                    Text(ev.occurrenceDate, format: .dateTime.month().day().year())
                        .font(.caption)
                        .foregroundStyle(LLTheme.muted)
                }
                Spacer()
                Text(ev.amountSigned.llCurrency())
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(ev.amountSigned >= 0 ? LLTheme.runwayGreen : LLTheme.runwayRed)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Editor sheet

private struct CashTimelineEventEditorSheet: View {
    let event: CashTimelineEvent
    let isNew: Bool
    let onSave: (CashTimelineEvent) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    @State private var title: String
    @State private var date: Date
    @State private var isInflow: Bool
    @State private var amount: Double

    init(
        event: CashTimelineEvent,
        isNew: Bool,
        onSave: @escaping (CashTimelineEvent) -> Void,
        onDelete: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.event = event
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
        self.onCancel = onCancel
        _title = State(initialValue: event.title)
        _date = State(initialValue: event.occurrenceDate)
        _isInflow = State(initialValue: event.amountSigned >= 0)
        _amount = State(initialValue: abs(event.amountSigned))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Title", text: $title)
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section("Amount") {
                    Picker("Direction", selection: $isInflow) {
                        Text("Cash in").tag(true)
                        Text("Cash out").tag(false)
                    }
                    .pickerStyle(.segmented)
                    TextField("Amount", value: $amount, format: LLNumberFormats.currencyWholeUSD)
                        .keyboardType(.numberPad)
                }
                if !isNew {
                    Section {
                        Button("Delete item", role: .destructive, action: onDelete)
                    }
                }
            }
            .navigationTitle(isNew ? "New item" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let mag = max(0, amount)
                        let signed = isInflow ? mag : -mag
                        var e = event
                        e.title = title
                        e.occurrenceDate = date
                        e.amountSigned = signed
                        onSave(e)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
