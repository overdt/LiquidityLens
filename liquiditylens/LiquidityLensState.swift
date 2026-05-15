//
//  LiquidityLensState.swift
//  liquiditylens
//

import Foundation

/// Bounds for cash-flow amount fields (whole dollars). Used to clamp persisted values too.
enum LLCashFlowEntryBounds {
    static let cash = 0.0...50_000_000.0
    static let income = 0.0...5_000_000.0
    static let expenses = 0.0...5_000_000.0
}

enum RunwayHealth: String {
    case strong
    case watch
    case critical

    var label: String {
        switch self {
        case .strong: return "Healthy runway"
        case .watch: return "Watch cash closely"
        case .critical: return "Critical — act now"
        }
    }

    /// SF Symbol aligned with semantic health (filled variants read clearly on dark UI).
    var systemImage: String {
        switch self {
        case .strong: return "checkmark.seal.fill"
        case .watch: return "exclamationmark.triangle.fill"
        case .critical: return "exclamationmark.octagon.fill"
        }
    }
}

/// One logged point for the Trends chart (device-only; not from bank or accounting feeds).
struct RunwayHistorySnapshot: Identifiable, Codable, Equatable {
    var id: UUID
    var capturedAt: Date
    var cashOnHand: Double
    var monthlyIncome: Double
    var monthlyExpenses: Double
    /// Baseline runway months at capture time (same formula as Dashboard).
    var runwayMonths: Double

    init(
        id: UUID = UUID(),
        capturedAt: Date = Date(),
        cashOnHand: Double,
        monthlyIncome: Double,
        monthlyExpenses: Double,
        runwayMonths: Double
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.cashOnHand = cashOnHand
        self.monthlyIncome = monthlyIncome
        self.monthlyExpenses = monthlyExpenses
        self.runwayMonths = runwayMonths
    }
}

/// Stable id for each scenario card (persists tuning and selection logic across launches).
enum ScenarioKind: String, CaseIterable, Codable, Equatable {
    case staffCut
    case revenueHit
    case newContract
    case deferExpense
}

struct ScenarioOption: Identifiable, Equatable {
    let kind: ScenarioKind
    var id: String { kind.rawValue }
    let title: String
    let systemImage: String
}

/// Clamps for user-tuned scenario assumptions (stored on device).
enum LLScenarioAssumptionBounds {
    /// Fraction of baseline **monthly income** kept in the revenue-hit scenario (the rest is modeled as lost).
    static let revenueIncomeKept = 0.35...1.0
    static let newContractBump = LLCashFlowEntryBounds.expenses
    static let deferExpenseAmount = LLCashFlowEntryBounds.expenses
}

/// Optional breakdown for the staff-cut scenario: each band is **aggregate** monthly people-cost (any mix of roles). `simulatedCutPercent` applies uniformly to **that band’s dollars** so you can cut ICs 10% and managers 25%, for example—not per-employee HR precision.
struct PayrollBand: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    /// Combined monthly cash cost for this group (however you define the band).
    var monthlyCost: Double
    /// 0…100: stress-test cut applied only to this band’s `monthlyCost`.
    var simulatedCutPercent: Double

    init(id: UUID = UUID(), name: String, monthlyCost: Double, simulatedCutPercent: Double = 0) {
        self.id = id
        self.name = name
        self.monthlyCost = monthlyCost
        self.simulatedCutPercent = simulatedCutPercent
    }
}

struct InsightItem: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let priority: Int
    let symbol: String
}

/// User-entered dated cash movement for the rolling week timeline (not bank-fed).
struct CashTimelineEvent: Identifiable, Codable, Equatable {
    var id: UUID
    /// Calendar day of the movement (normalized to start-of-day when saved).
    var occurrenceDate: Date
    /// Positive = cash in, negative = cash out.
    var amountSigned: Double
    var title: String

    init(id: UUID = UUID(), occurrenceDate: Date, amountSigned: Double, title: String) {
        self.id = id
        self.occurrenceDate = occurrenceDate
        self.amountSigned = amountSigned
        self.title = title
    }
}

/// One row of the forward-looking weekly cash ladder.
struct CashWeekProjectionRow: Identifiable, Equatable {
    let id: Int
    let weekIndex: Int
    let label: String
    let recurringNet: Double
    let eventsNet: Double
    let totalNet: Double
    let endCash: Double
}

@Observable
final class LiquidityLensState {
    private enum UDKey {
        static let hasSaved = "ll.v1.hasSavedRunwayInputs"
        static let cash = "ll.v1.cashOnHand"
        static let income = "ll.v1.monthlyIncome"
        static let expenses = "ll.v1.monthlyExpenses"
        static let savedAt = "ll.v1.lastRunwayInputsSavedAt"
        static let payrollShare = "ll.v1.scenarioPayrollLikeShare"
        static let staffCutPct = "ll.v1.scenarioStaffCostCutPercent"
        static let payrollBandsJSON = "ll.v1.payrollBandsJSON"
        static let revenueIncomeKept = "ll.v1.scenarioRevenueIncomeKeptMultiplier"
        static let newContractBump = "ll.v1.scenarioNewContractMonthlyBump"
        static let deferAmount = "ll.v1.scenarioDeferExpenseAmount"
        static let cashTimelineEventsJSON = "ll.v1.cashTimelineEventsJSON"
        static let runwayHistorySnapshotsJSON = "ll.v1.runwayHistorySnapshotsJSON"
    }

    private static let maxPayrollBands = 8
    private static let maxCashTimelineEvents = 80
    private static let maxRunwayHistorySnapshots = 240

    private static let ud = UserDefaults.standard

    var cashOnHand: Double
    var monthlyIncome: Double
    var monthlyExpenses: Double

    /// When cash / income / expense inputs were last written to this device’s storage.
    private(set) var lastRunwayInputsSavedAt: Date?

    /// Rough share of **total monthly expenses** you treat as payroll-like (salaries, benefits, contractors). The app does not import payroll—this is your assumption for the staff-cut scenario only.
    var payrollLikeShareOfExpenses: Double
    /// How much to cut that payroll-like bucket (e.g. 20 ≈ 20%). Combined effect on total expenses is roughly `staffCostReductionPercent/100 × payrollLikeShareOfExpenses`.
    var staffCostReductionPercent: Double

    /// When non-empty, the staff-cut scenario uses **per-band** costs and cut % instead of the two sliders above.
    var payrollBands: [PayrollBand]

    /// **Revenue hit** scenario: share of baseline monthly income you still receive (e.g. `0.75` ≈ lose a quarter of revenue).
    var scenarioRevenueIncomeKeptMultiplier: Double
    /// **New contract** scenario: added recurring monthly income before runway math.
    var scenarioNewContractMonthlyBump: Double
    /// **Defer expense** scenario: dollars treated as **not** in this month’s expense total (simplified one-month view).
    var scenarioDeferExpenseAmount: Double

    /// Dated inflows/outflows for the Cash weeks view (stored on device as JSON).
    var cashTimelineEvents: [CashTimelineEvent]

    /// User-logged runway points for the Trends tab (stored on device as JSON).
    var runwayHistorySnapshots: [RunwayHistorySnapshot]

    /// Preset scenario cards (stable for the lifetime of this state object).
    let scenarios: [ScenarioOption]

    init() {
        let d = Self.ud
        if d.bool(forKey: UDKey.hasSaved) {
            cashOnHand = d.double(forKey: UDKey.cash)
            monthlyIncome = d.double(forKey: UDKey.income)
            monthlyExpenses = d.double(forKey: UDKey.expenses)
            let t = d.double(forKey: UDKey.savedAt)
            lastRunwayInputsSavedAt = t > 0 ? Date(timeIntervalSince1970: t) : nil
        } else {
            cashOnHand = 185_000
            monthlyIncome = 42_000
            monthlyExpenses = 38_000
            lastRunwayInputsSavedAt = nil
        }

        var payrollShare = 0.55
        if d.object(forKey: UDKey.payrollShare) != nil {
            payrollShare = d.double(forKey: UDKey.payrollShare)
        }
        var staffCut = 20.0
        if d.object(forKey: UDKey.staffCutPct) != nil {
            staffCut = d.double(forKey: UDKey.staffCutPct)
        }
        payrollShare = Self.clamp(payrollShare, to: 0.2...0.9)
        staffCut = Self.clamp(staffCut, to: 0...60)

        payrollLikeShareOfExpenses = payrollShare
        staffCostReductionPercent = staffCut

        if let data = d.data(forKey: UDKey.payrollBandsJSON),
           let decoded = try? JSONDecoder().decode([PayrollBand].self, from: data) {
            payrollBands = Self.sanitizePayrollBands(decoded)
        } else {
            payrollBands = []
        }

        var revenueKept = 0.75
        if d.object(forKey: UDKey.revenueIncomeKept) != nil {
            revenueKept = d.double(forKey: UDKey.revenueIncomeKept)
        }
        scenarioRevenueIncomeKeptMultiplier = Self.clamp(revenueKept, to: LLScenarioAssumptionBounds.revenueIncomeKept)

        var contractBump = 8_000.0
        if d.object(forKey: UDKey.newContractBump) != nil {
            contractBump = d.double(forKey: UDKey.newContractBump)
        }
        scenarioNewContractMonthlyBump = Self.clamp(contractBump, to: LLScenarioAssumptionBounds.newContractBump)

        var deferAmt = 12_000.0
        if d.object(forKey: UDKey.deferAmount) != nil {
            deferAmt = d.double(forKey: UDKey.deferAmount)
        }
        scenarioDeferExpenseAmount = Self.clamp(deferAmt, to: LLScenarioAssumptionBounds.deferExpenseAmount)

        if let data = d.data(forKey: UDKey.cashTimelineEventsJSON),
           let decoded = try? JSONDecoder().decode([CashTimelineEvent].self, from: data) {
            cashTimelineEvents = Self.sanitizeCashTimelineEvents(decoded)
        } else {
            cashTimelineEvents = []
        }

        if let data = d.data(forKey: UDKey.runwayHistorySnapshotsJSON),
           let decoded = try? JSONDecoder().decode([RunwayHistorySnapshot].self, from: data) {
            runwayHistorySnapshots = decoded.sorted { $0.capturedAt < $1.capturedAt }
        } else {
            runwayHistorySnapshots = []
        }

        scenarios = [
            ScenarioOption(
                kind: .staffCut,
                title: "Staff / payroll-type cut",
                systemImage: "person.2.badge.minus"
            ),
            ScenarioOption(
                kind: .revenueHit,
                title: "Lose top client",
                systemImage: "chart.line.downtrend.xyaxis"
            ),
            ScenarioOption(
                kind: .newContract,
                title: "New contract",
                systemImage: "sparkles"
            ),
            ScenarioOption(
                kind: .deferExpense,
                title: "Defer big bill",
                systemImage: "calendar.badge.clock"
            )
        ]

        clampCashFlowInputsToEntryBounds()
    }

    private func clampCashFlowInputsToEntryBounds() {
        cashOnHand = Self.clamp(cashOnHand, to: LLCashFlowEntryBounds.cash)
        monthlyIncome = Self.clamp(monthlyIncome, to: LLCashFlowEntryBounds.income)
        monthlyExpenses = Self.clamp(monthlyExpenses, to: LLCashFlowEntryBounds.expenses)
    }

    private static func clamp(_ v: Double, to range: ClosedRange<Double>) -> Double {
        min(max(v, range.lowerBound), range.upperBound)
    }

    private static func sanitizePayrollBands(_ bands: [PayrollBand]) -> [PayrollBand] {
        Array(bands.prefix(Self.maxPayrollBands)).map { b in
            var x = b
            x.monthlyCost = max(0, x.monthlyCost)
            x.simulatedCutPercent = clamp(x.simulatedCutPercent, to: 0...100)
            if x.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                x.name = "Pay band"
            }
            return x
        }
    }

    /// True when staff-cut math uses per-band payroll instead of the lump two-slider model.
    var usesPayrollBandBreakdown: Bool { !payrollBands.isEmpty }

    /// Sum of band `monthlyCost` (for UI warnings vs total expenses).
    var payrollBandsTotalCost: Double {
        payrollBands.reduce(0) { $0 + max($1.monthlyCost, 0) }
    }

    func addPayrollBand() {
        guard payrollBands.count < Self.maxPayrollBands else { return }
        let n = payrollBands.count + 1
        payrollBands.append(PayrollBand(name: "Pay band \(n)", monthlyCost: 0, simulatedCutPercent: 0))
        persistScenarioAssumptions()
    }

    func removePayrollBand(id: UUID) {
        payrollBands.removeAll { $0.id == id }
        persistScenarioAssumptions()
    }

    /// One lump equal to `monthlyExpenses × payrollLikeShareOfExpenses` so you can split it into bands next.
    func seedSinglePayrollLumpFromShareEstimate() {
        let lump = max(0, monthlyExpenses * payrollLikeShareOfExpenses)
        payrollBands = [PayrollBand(name: "All payroll (estimate)", monthlyCost: lump, simulatedCutPercent: staffCostReductionPercent)]
        persistScenarioAssumptions()
    }

    func clearPayrollBandsUseSimpleModel() {
        payrollBands = []
        persistScenarioAssumptions()
    }

    func updatePayrollBand(id: UUID, mutate: (inout PayrollBand) -> Void) {
        guard let i = payrollBands.firstIndex(where: { $0.id == id }) else { return }
        mutate(&payrollBands[i])
        payrollBands[i].monthlyCost = max(0, payrollBands[i].monthlyCost)
        payrollBands[i].simulatedCutPercent = Self.clamp(payrollBands[i].simulatedCutPercent, to: 0...100)
        if payrollBands[i].name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            payrollBands[i].name = "Pay band"
        }
        persistScenarioAssumptions()
    }

    /// Expense multiplier from bands; `nil` if bands are empty or total band cost is too small (then lump sliders apply).
    func staffCutExpenseMultiplierFromBands() -> Double? {
        guard !payrollBands.isEmpty, monthlyExpenses > 1 else { return nil }
        guard payrollBandsTotalCost >= 1 else { return nil }
        let payrollSum = payrollBandsTotalCost
        let nonPayroll = max(monthlyExpenses - payrollSum, 0)
        var newPayroll = 0.0
        for b in payrollBands {
            let cost = max(b.monthlyCost, 0)
            let p = Self.clamp(b.simulatedCutPercent, to: 0...100)
            newPayroll += cost * (1 - p / 100)
        }
        let newTotal = nonPayroll + newPayroll
        return max(newTotal / monthlyExpenses, 0.2)
    }

    /// Persists the three runway inputs and stamps `lastRunwayInputsSavedAt`.
    func persistRunwayInputs() {
        clampCashFlowInputsToEntryBounds()
        let d = Self.ud
        d.set(cashOnHand, forKey: UDKey.cash)
        d.set(monthlyIncome, forKey: UDKey.income)
        d.set(monthlyExpenses, forKey: UDKey.expenses)
        let now = Date()
        d.set(now.timeIntervalSince1970, forKey: UDKey.savedAt)
        d.set(true, forKey: UDKey.hasSaved)
        lastRunwayInputsSavedAt = now
    }

    func persistScenarioAssumptions() {
        payrollLikeShareOfExpenses = Self.clamp(payrollLikeShareOfExpenses, to: 0.2...0.9)
        staffCostReductionPercent = Self.clamp(staffCostReductionPercent, to: 0...60)
        payrollBands = Self.sanitizePayrollBands(payrollBands)
        scenarioRevenueIncomeKeptMultiplier = Self.clamp(scenarioRevenueIncomeKeptMultiplier, to: LLScenarioAssumptionBounds.revenueIncomeKept)
        scenarioNewContractMonthlyBump = Self.clamp(scenarioNewContractMonthlyBump, to: LLScenarioAssumptionBounds.newContractBump)
        scenarioDeferExpenseAmount = Self.clamp(scenarioDeferExpenseAmount, to: LLScenarioAssumptionBounds.deferExpenseAmount)
        let d = Self.ud
        d.set(payrollLikeShareOfExpenses, forKey: UDKey.payrollShare)
        d.set(staffCostReductionPercent, forKey: UDKey.staffCutPct)
        d.set(scenarioRevenueIncomeKeptMultiplier, forKey: UDKey.revenueIncomeKept)
        d.set(scenarioNewContractMonthlyBump, forKey: UDKey.newContractBump)
        d.set(scenarioDeferExpenseAmount, forKey: UDKey.deferAmount)
        if let data = try? JSONEncoder().encode(payrollBands) {
            d.set(data, forKey: UDKey.payrollBandsJSON)
        }
    }

    /// Effective expense multiplier for the staff-cut archetype when **not** using pay bands: (cut% × payroll-like share).
    var layoffStyleExpenseMultiplier: Double {
        let cut = (staffCostReductionPercent / 100.0) * payrollLikeShareOfExpenses
        return max(1.0 - cut, 0.35)
    }

    /// Effective expense multiplier for staff-cut (bands if set, else lump sliders).
    var staffCutEffectiveExpenseMultiplier: Double {
        staffCutExpenseMultiplierFromBands() ?? layoffStyleExpenseMultiplier
    }

    /// Approximate % reduction in **total** monthly expenses implied by the staff-cut model (for UI copy).
    var approxTotalExpenseReductionPercent: Double {
        (1.0 - staffCutEffectiveExpenseMultiplier) * 100.0
    }

    func effectiveScenarioMultipliers(for s: ScenarioOption) -> (income: Double, expense: Double) {
        switch s.kind {
        case .staffCut:
            return (1.0, staffCutEffectiveExpenseMultiplier)
        case .revenueHit:
            return (scenarioRevenueIncomeKeptMultiplier, 1.0)
        case .newContract:
            guard monthlyIncome > 1 else { return (1, 1) }
            let inc = (monthlyIncome + scenarioNewContractMonthlyBump) / monthlyIncome
            return (max(inc, 0.01), 1.0)
        case .deferExpense:
            guard monthlyExpenses > 1 else { return (1, 1) }
            let exp = (monthlyExpenses - scenarioDeferExpenseAmount) / monthlyExpenses
            return (1.0, max(exp, 0.2))
        }
    }

    var selectedScenarioID: ScenarioOption.ID?

    /// Same baseline runway math as `runwayMonths`, for values at capture time.
    private static func runwayMonthsFor(cash: Double, income: Double, expenses: Double) -> Double {
        let net = income - expenses
        let burn = max(-net, 0)
        guard burn > 1 else { return 99 }
        return cash / burn
    }

    func persistRunwayHistorySnapshots() {
        if runwayHistorySnapshots.count > Self.maxRunwayHistorySnapshots {
            runwayHistorySnapshots = Array(runwayHistorySnapshots.suffix(Self.maxRunwayHistorySnapshots))
        }
        if let data = try? JSONEncoder().encode(runwayHistorySnapshots) {
            Self.ud.set(data, forKey: UDKey.runwayHistorySnapshotsJSON)
        }
    }

    /// Records current Cash flow inputs and baseline runway. Skips if an identical point was logged in the last two minutes.
    @discardableResult
    func appendRunwayHistorySnapshot() -> Bool {
        clampCashFlowInputsToEntryBounds()
        let c = cashOnHand
        let i = monthlyIncome
        let e = monthlyExpenses
        let r = Self.runwayMonthsFor(cash: c, income: i, expenses: e)
        if let last = runwayHistorySnapshots.last {
            let sameNumbers =
                abs(last.cashOnHand - c) < 0.5 &&
                abs(last.monthlyIncome - i) < 0.5 &&
                abs(last.monthlyExpenses - e) < 0.5
            if sameNumbers, Date().timeIntervalSince(last.capturedAt) < 120 {
                return false
            }
        }
        let snap = RunwayHistorySnapshot(
            capturedAt: Date(),
            cashOnHand: c,
            monthlyIncome: i,
            monthlyExpenses: e,
            runwayMonths: r
        )
        runwayHistorySnapshots.append(snap)
        runwayHistorySnapshots.sort { $0.capturedAt < $1.capturedAt }
        persistRunwayHistorySnapshots()
        return true
    }

    func removeRunwayHistorySnapshot(id: UUID) {
        runwayHistorySnapshots.removeAll { $0.id == id }
        persistRunwayHistorySnapshots()
    }

    func clearRunwayHistorySnapshots() {
        runwayHistorySnapshots = []
        persistRunwayHistorySnapshots()
    }

    var netMonthlyCash: Double {
        monthlyIncome - monthlyExpenses
    }

    var monthlyBurn: Double {
        max(-netMonthlyCash, 0)
    }

    /// Months of runway at baseline (no scenario)
    var runwayMonths: Double {
        guard monthlyBurn > 1 else { return 99 }
        return cashOnHand / monthlyBurn
    }

    var health: RunwayHealth {
        let m = runwayMonths
        if m >= 6 { return .strong }
        if m >= 3 { return .watch }
        return .critical
    }

    func runwayMonthsAfterScenario(_ s: ScenarioOption) -> Double {
        let m = effectiveScenarioMultipliers(for: s)
        let inc = monthlyIncome * m.income
        let exp = monthlyExpenses * m.expense
        let burn = max(exp - inc, 0)
        guard burn > 1 else { return 99 }
        return cashOnHand / burn
    }

    private static func sanitizeCashTimelineEvents(_ events: [CashTimelineEvent]) -> [CashTimelineEvent] {
        let cal = Calendar.current
        return Array(events.prefix(Self.maxCashTimelineEvents))
            .map { e in
                var x = e
                x.occurrenceDate = cal.startOfDay(for: e.occurrenceDate)
                x.amountSigned = clamp(x.amountSigned, to: -50_000_000...50_000_000)
                if x.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    x.title = "Cash item"
                }
                return x
            }
            .sorted { $0.occurrenceDate < $1.occurrenceDate }
    }

    private static func formatWeekRangeLabel(start: Date, endInclusive: Date, calendar: Calendar) -> String {
        let a = DateFormatter()
        a.dateFormat = "MMM d"
        if calendar.isDate(start, inSameDayAs: endInclusive) {
            return a.string(from: start)
        }
        return "\(a.string(from: start))–\(a.string(from: endInclusive))"
    }

    /// Rolling `weeks` periods of seven days from local **start of today**, using **cash on hand** as the starting balance. Each week applies (1) a prorated share of monthly net from the Cash flow tab (`net × 7/30`, rough 30-day month) plus (2) dated items on or after today that fall in that week.
    func cashWeekProjections(now: Date = Date(), weeks: Int = 12) -> [CashWeekProjectionRow] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        var running = cashOnHand
        let weeklyBaseline = netMonthlyCash * (7.0 / 30.0)
        var rows: [CashWeekProjectionRow] = []

        for i in 0 ..< weeks {
            guard let start = cal.date(byAdding: .day, value: 7 * i, to: today),
                  let endEx = cal.date(byAdding: .day, value: 7, to: start) else { continue }
            let endIncl = cal.date(byAdding: .day, value: -1, to: endEx) ?? start

            let eventsNet = cashTimelineEvents.reduce(0.0) { acc, ev in
                let d = cal.startOfDay(for: ev.occurrenceDate)
                guard d >= today, d >= start, d < endEx else { return acc }
                return acc + ev.amountSigned
            }
            let total = weeklyBaseline + eventsNet
            running += total
            let label = Self.formatWeekRangeLabel(start: start, endInclusive: endIncl, calendar: cal)
            rows.append(CashWeekProjectionRow(
                id: i,
                weekIndex: i,
                label: label,
                recurringNet: weeklyBaseline,
                eventsNet: eventsNet,
                totalNet: total,
                endCash: running
            ))
        }
        return rows
    }

    func persistCashTimelineEvents() {
        cashTimelineEvents = Self.sanitizeCashTimelineEvents(cashTimelineEvents)
        if let data = try? JSONEncoder().encode(cashTimelineEvents) {
            Self.ud.set(data, forKey: UDKey.cashTimelineEventsJSON)
        }
    }

    func addCashTimelineEvent(_ event: CashTimelineEvent) {
        guard cashTimelineEvents.count < Self.maxCashTimelineEvents else { return }
        var e = event
        let cal = Calendar.current
        e.occurrenceDate = cal.startOfDay(for: e.occurrenceDate)
        e.amountSigned = Self.clamp(e.amountSigned, to: -50_000_000...50_000_000)
        if e.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { e.title = "Cash item" }
        cashTimelineEvents.append(e)
        cashTimelineEvents.sort { $0.occurrenceDate < $1.occurrenceDate }
        persistCashTimelineEvents()
    }

    func updateCashTimelineEvent(_ event: CashTimelineEvent) {
        guard let i = cashTimelineEvents.firstIndex(where: { $0.id == event.id }) else { return }
        var e = event
        let cal = Calendar.current
        e.occurrenceDate = cal.startOfDay(for: e.occurrenceDate)
        e.amountSigned = Self.clamp(e.amountSigned, to: -50_000_000...50_000_000)
        if e.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { e.title = "Cash item" }
        cashTimelineEvents[i] = e
        cashTimelineEvents.sort { $0.occurrenceDate < $1.occurrenceDate }
        persistCashTimelineEvents()
    }

    func removeCashTimelineEvent(id: UUID) {
        cashTimelineEvents.removeAll { $0.id == id }
        persistCashTimelineEvents()
    }

    var insights: [InsightItem] {
        var items: [InsightItem] = []

        if monthlyBurn <= 1 {
            items.append(InsightItem(
                title: "Little or no monthly cash burn",
                detail: "Net cash flow is about \(netMonthlyCash.llCurrency()) per month on \(cashOnHand.llCurrency()) on hand, so classic runway months matter less—still update these figures after big inflows or bills, and keep a clear picture of what must stay liquid.",
                priority: 1,
                symbol: "checkmark.circle.fill"
            ))
            items.append(InsightItem(
                title: "Stress-test shocks anyway",
                detail: "Use Scenarios to see how a revenue dip or expense spike would change the story. Healthy months are the easiest time to agree what you would cut first.",
                priority: 2,
                symbol: "wand.and.stars"
            ))
            return items.sorted { $0.priority < $1.priority }
        }

        let runwayStr = String(format: "%.1f", runwayMonths)
        let bufferTarget = min(max(cashOnHand * 0.15, 5_000), 50_000)

        switch health {
        case .critical:
            items.append(InsightItem(
                title: "Treat this as a cash-urgency window",
                detail: "At \(monthlyBurn.llCurrency()) burn per month on \(cashOnHand.llCurrency()) cash, you are near roughly \(runwayStr) months at this burn rate. Pull forward collections, pause non-payroll spend you can defer, and decide your minimum operating cash (often around \(bufferTarget.llCurrency())) this week.",
                priority: 1,
                symbol: "exclamationmark.octagon.fill"
            ))
            items.append(InsightItem(
                title: "Shorten payment cycles where you can",
                detail: "Stagger large payables if vendors allow it; accelerate anything owed to you. Small timing wins matter when runway is under three months.",
                priority: 2,
                symbol: "calendar"
            ))
            items.append(InsightItem(
                title: "Line up options before you need them",
                detail: "Run Scenarios for a revenue hit, then sketch who you would call for short-term credit or bridge funding—easier before balances drop further.",
                priority: 3,
                symbol: "building.columns.fill"
            ))

        case .watch:
            items.append(InsightItem(
                title: "You are in the caution band",
                detail: "Roughly \(runwayStr) months of runway at \(monthlyBurn.llCurrency()) monthly burn on \(cashOnHand.llCurrency()) cash. That is workable but not comfortable—refresh these numbers weekly and flag any week net cash might dip.",
                priority: 1,
                symbol: "exclamationmark.triangle.fill"
            ))
            items.append(InsightItem(
                title: "Protect the next 60 days of cash",
                detail: "Map your three largest upcoming outflows against inflows. If net cash is only \(netMonthlyCash.llCurrency())/mo after this burn, trimming discretionary spend first often buys the most runway per dollar.",
                priority: 2,
                symbol: "scissors"
            ))
            items.append(InsightItem(
                title: "Model a downside before it arrives",
                detail: "In Scenarios, try a 15–25% revenue dip or a one-month expense spike. If projected runway slips under three months, decide now what you would pull forward or postpone.",
                priority: 3,
                symbol: "chart.line.downtrend.xyaxis"
            ))

        case .strong:
            items.append(InsightItem(
                title: "Runway looks solid on these inputs",
                detail: "About \(runwayStr) months at \(monthlyBurn.llCurrency()) burn with \(cashOnHand.llCurrency()) on hand. Refresh Income & Expenses when payroll, contractors, and vendor spend drift so this headline stays honest.",
                priority: 1,
                symbol: "checkmark.seal.fill"
            ))
            items.append(InsightItem(
                title: "Use Cash weeks for dated hits",
                detail: "Taxes, insurance renewals, and bonuses rarely surprise you on paper—add them on the Cash weeks tab so timing shows up beside your rolling projection.",
                priority: 2,
                symbol: "calendar"
            ))
            items.append(InsightItem(
                title: "Keep a pre-agreed playbook",
                detail: "Skim Scenarios occasionally. If revenue dipped tomorrow, you will move faster with a short list of deferrable costs than by debating from scratch.",
                priority: 3,
                symbol: "wand.and.stars"
            ))
        }

        if monthlyBurn > 1 && netMonthlyCash < 5_000 && health == .strong {
            items.append(InsightItem(
                title: "Monthly float is still thin",
                detail: "Runway is long mainly because cash on hand is high, while net is only \(netMonthlyCash.llCurrency())/mo. Watch large one-off bills so monthly slack does not quietly shrink.",
                priority: 4,
                symbol: "waveform.path.ecg"
            ))
        }

        return items.sorted { $0.priority < $1.priority }
    }

    var selectedScenario: ScenarioOption? {
        guard let id = selectedScenarioID else { return nil }
        return scenarios.first { $0.id == id }
    }
}
