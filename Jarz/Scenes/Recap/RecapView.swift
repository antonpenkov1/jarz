import Charts
import SwiftUI

@MainActor
protocol RecapDisplayLogic: AnyObject {
    func displayRecap(viewModel: Recap.Load.ViewModel)
}

@MainActor
final class RecapViewStore: ObservableObject, RecapDisplayLogic {
    @Published var viewModel: Recap.Load.ViewModel = .empty
    @Published var from = Date()
    @Published var to = Date()
    var interactor: RecapBusinessLogic?

    func displayRecap(viewModel: Recap.Load.ViewModel) {
        self.viewModel = viewModel
        // Mirror the resolved range into the pickers; equal values don't
        // re-trigger onChange, so this doesn't loop.
        if from != viewModel.from { from = viewModel.from }
        if to != viewModel.to { to = viewModel.to }
    }

    func reload() {
        interactor?.load(request: .init(from: from, to: to))
    }

    enum Preset { case sincePayday, thisMonth, lastMonth }

    func apply(_ preset: Preset) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        switch preset {
        case .sincePayday:
            interactor?.load(request: .init())
        case .thisMonth:
            interactor?.load(request: .init(from: monthStart, to: today))
        case .lastMonth:
            let start = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart
            let end = calendar.date(byAdding: .day, value: -1, to: monthStart) ?? monthStart
            interactor?.load(request: .init(from: start, to: end))
        }
    }
}

@MainActor
enum RecapConfigurator {
    static func makeView() -> RecapView {
        let store = RecapViewStore()
        let presenter = RecapPresenter()
        presenter.view = store
        store.interactor = RecapInteractor(presenter: presenter, worker: .shared)
        return RecapView(store: store)
    }
}

/// Spending (and optionally income) per jar over a chosen date range,
/// plus the archive of past payday-to-payday periods.
struct RecapView: View {
    @StateObject private var store: RecapViewStore
    @AppStorage("recapShowIncome") private var showIncome = false

    init(store: RecapViewStore) {
        _store = StateObject(wrappedValue: store)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                SectionLabel("Period recap")
                    .padding(.top, 20)

                rangeControls
                    .padding(.top, 16)

                if store.viewModel.isEmpty {
                    Text("Nothing was spent or added in this period.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.secondary)
                        .padding(.top, 24)
                } else {
                    totals
                    chart
                    jarRows
                    tagSection
                }

                pastPeriods
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 40)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.interactor?.load(request: .init()) }
        .onChange(of: store.from) { store.reload() }
        .onChange(of: store.to) { store.reload() }
    }

    private var rangeControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                presetChip("Since payday", .sincePayday)
                presetChip("This month", .thisMonth)
                presetChip("Last month", .lastMonth)
            }
            HStack {
                DatePicker("From", selection: $store.from, displayedComponents: .date)
                    .labelsHidden()
                Text("–").foregroundStyle(Theme.secondary)
                DatePicker("To", selection: $store.to, in: store.from..., displayedComponents: .date)
                    .labelsHidden()
                Spacer()
            }
            .tint(Theme.accent)
        }
    }

    private func presetChip(_ title: String, _ preset: RecapViewStore.Preset) -> some View {
        Button {
            store.apply(preset)
            Haptics.tap()
        } label: {
            Text(LocalizedStringKey(title))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var totals: some View {
        Text(store.viewModel.totalSpentText)
            .font(Theme.serif(56, .regular))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.top, 20)
        (Text("spent ") + Text(store.viewModel.rangeText))
            .font(.system(size: 15))
            .foregroundStyle(Theme.secondary)
            .padding(.top, 4)

        Toggle(isOn: $showIncome.animation(.easeOut(duration: 0.2))) {
            Text("Show income")
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        .padding(.top, 18)

        if showIncome {
            VStack(spacing: 10) {
                summaryRow("Added", store.viewModel.totalAddedText, color: Theme.accent)
                summaryRow("Difference", store.viewModel.differenceText,
                           color: store.viewModel.differenceIsNegative ? Theme.negative : Theme.accent)
            }
            .padding(.top, 12)
        }

        if let foodLine = store.viewModel.foodLine {
            Text(foodLine)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.accent)
                .padding(.top, 20)
        }
        if let topLine = store.viewModel.topSpendingLine {
            Text(topLine)
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondary)
                .padding(.top, 6)
        }
    }

    @ViewBuilder
    private var chart: some View {
        if store.viewModel.bars.count > 1 {
            let isWeek = store.viewModel.bars.first?.isWeek ?? false
            HStack {
                SectionLabel(isWeek ? "By week" : "By day")
                Spacer()
            }
            .padding(.top, 36)
            .padding(.bottom, 10)

            Chart(store.viewModel.bars) { bar in
                BarMark(x: .value("Day", bar.date, unit: isWeek ? .weekOfYear : .day),
                        y: .value("Spent", bar.value))
                    .foregroundStyle(Theme.accent)
                    .cornerRadius(2)
            }
            .chartYAxis {
                AxisMarks(position: .trailing) { _ in
                    AxisGridLine().foregroundStyle(Theme.hairline)
                    AxisValueLabel().foregroundStyle(Theme.secondary)
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .frame(height: 160)

            if let peak = store.viewModel.peakLine {
                Text(peak)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 10)
            }
        }
    }

    @ViewBuilder
    private var tagSection: some View {
        if !store.viewModel.tagRows.isEmpty {
            HStack {
                SectionLabel("Tags")
                Spacer()
                Text("spent")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.top, 36)
            .padding(.bottom, 4)

            ForEach(store.viewModel.tagRows) { row in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.tag)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Theme.accent)
                        Text(row.countText)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondary)
                        Spacer()
                        AmountText(text: row.spentText, size: 15)
                    }
                    ProgressLine(progress: row.share)
                }
                .padding(.vertical, 12)
                Hairline()
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringKey(label))
                .font(.system(size: 15))
                .foregroundStyle(Theme.secondary)
            Spacer()
            AmountText(text: value, size: 17, color: color)
        }
    }

    @ViewBuilder
    private var jarRows: some View {
        HStack {
            SectionLabel("Jars")
            Spacer()
            (showIncome ? Text("spent / added") : Text("spent"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.secondary)
        }
        .padding(.top, 36)
        .padding(.bottom, 4)

        ForEach(store.viewModel.rows.filter { showIncome || $0.hasSpending }) { row in
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.name)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    AmountText(text: row.spentText, size: 15)
                    if showIncome {
                        Text("/").foregroundStyle(Theme.secondary)
                        AmountText(text: row.addedText, size: 15, color: Theme.accent)
                    }
                }
                ProgressLine(progress: row.spentShare)
            }
            .padding(.vertical, 12)
            Hairline()
        }
    }

    @ViewBuilder
    private var pastPeriods: some View {
        if !store.viewModel.pastRows.isEmpty {
            SectionLabel("Past periods")
                .padding(.top, 40)
                .padding(.bottom, 4)

            ForEach(store.viewModel.pastRows) { period in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(period.rangeText)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        AmountText(text: period.amountsText, size: 14,
                                   color: Theme.secondary)
                    }
                    ProgressLine(progress: period.barValue)
                }
                .padding(.vertical, 12)
                Hairline()
            }
        }
    }
}
