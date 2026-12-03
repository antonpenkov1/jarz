import SwiftUI
import UniformTypeIdentifiers

@MainActor
protocol SettingsDisplayLogic: AnyObject {
    func displaySettings(viewModel: Settings.Load.ViewModel)
}

@MainActor
final class SettingsViewStore: ObservableObject, SettingsDisplayLogic {
    @Published var currencySymbol = ""
    @Published var dailyFoodText = ""
    @Published var apartmentText = ""
    @Published var billsText = ""
    @Published var foodCategoryId: UUID?
    @Published var apartmentCategoryId: UUID?
    @Published var billsCategoryId: UUID?
    @Published var categories: [Settings.Load.ViewModel.CategoryForm] = []
    @Published var newCategoryName = ""
    @Published var pendingDeleteId: UUID?

    var interactor: SettingsBusinessLogic?
    private var isLoaded = false

    func displaySettings(viewModel: Settings.Load.ViewModel) {
        isLoaded = false
        currencySymbol = viewModel.currencySymbol
        dailyFoodText = viewModel.dailyFoodText
        apartmentText = viewModel.apartmentText
        billsText = viewModel.billsText
        foodCategoryId = viewModel.foodCategoryId
        apartmentCategoryId = viewModel.apartmentCategoryId
        billsCategoryId = viewModel.billsCategoryId
        categories = viewModel.categories
        // Arm persistence on the NEXT runloop tick: the onChange volley from
        // populating the fields above lands first and gets ignored, so merely
        // opening Settings never writes to the store.
        DispatchQueue.main.async { self.isLoaded = true }
    }

    func persistSettings() {
        guard isLoaded else { return }
        interactor?.saveSettings(request: .init(
            currencySymbol: currencySymbol,
            dailyFoodText: dailyFoodText,
            apartmentText: apartmentText,
            billsText: billsText,
            foodCategoryId: foodCategoryId,
            apartmentCategoryId: apartmentCategoryId,
            billsCategoryId: billsCategoryId
        ))
    }

    func nameBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { self.categories.first { $0.id == id }?.name ?? "" },
            set: { newValue in
                guard let index = self.categories.firstIndex(where: { $0.id == id }) else { return }
                self.categories[index].name = newValue
                self.interactor?.renameCategory(request: .init(id: id, name: newValue))
            }
        )
    }

    func addCategory() {
        interactor?.addCategory(request: .init(name: newCategoryName))
        newCategoryName = ""
    }

    var monthlyFoodHint: String? {
        guard let daily = MoneyFormat.parse(dailyFoodText), daily > 0 else { return nil }
        let monthly = daily * Decimal(AppSettings.foodHorizonDays)
        return String(localized: "On income day: \(MoneyFormat.amount(daily)) × \(AppSettings.foodHorizonDays) = \(MoneyFormat.money(monthly, symbol: currencySymbol))")
    }
}

@MainActor
enum SettingsConfigurator {
    static func makeView() -> SettingsView {
        let store = SettingsViewStore()
        let presenter = SettingsPresenter()
        presenter.view = store
        store.interactor = SettingsInteractor(presenter: presenter, worker: .shared)
        return SettingsView(store: store)
    }
}

struct SettingsView: View {
    @StateObject private var store: SettingsViewStore
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue
    @State private var showOnboarding = false

    init(store: SettingsViewStore) {
        _store = StateObject(wrappedValue: store)
    }

    var body: some View {
        NavigationStack {
            decoratedList
        }
        .tint(Theme.ink)
    }

    private var settingsList: some View {
        List {
                Section {
                    EmptyView()
                } header: {
                    SectionLabel("Settings")
                        .padding(.leading, -8)
                }
                .listRowBackground(Theme.bg)

                section("Food budget") {
                    categoryPicker("Food jar", selection: $store.foodCategoryId)
                    amountRow("Per day", text: $store.dailyFoodText)
                    if let hint = store.monthlyFoodHint {
                        Text(hint.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Theme.accent)
                    }
                }

                section("Apartment") {
                    categoryPicker("Apartment jar", selection: $store.apartmentCategoryId)
                    amountRow("Per month", text: $store.apartmentText)
                }

                section("Bills — subscriptions, utilities") {
                    categoryPicker("Bills jar", selection: $store.billsCategoryId)
                    amountRow("Per month", text: $store.billsText)
                }

                section("Currency") {
                    TextField("Symbol (e.g. RSD, €, $)", text: $store.currencySymbol)
                        .font(.system(size: 16))
                }

                section("Appearance") {
                    Picker("Appearance", selection: $appearanceRaw) {
                        ForEach(AppearanceMode.allCases, id: \.rawValue) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    appIconRow
                }

                section("Apple Pay") {
                    settingsButton("Log Apple Pay payments", icon: "creditcard") { showApplePay = true }
                }

                section("Reminders") { remindersRows }
                section("Privacy") { privacyRows }
                section("Sync & backup") { syncRows }
                section("About") { aboutRows }

                Section {
                    jarsRows
                        .listRowBackground(Theme.bg)
                        .listRowSeparatorTint(Theme.hairline)
                } header: {
                    HStack {
                        SectionLabel("Jars")
                        Spacer()
                        Button {
                            withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                        } label: {
                            editMode.isEditing ? Text("Done") : Text("Reorder")
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    }
                    .padding(.leading, -8)
                    .padding(.top, 8)
                }
            }
    }

    private var behavioralList: some View {
        settingsList
            .listStyle(.plain)
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .keyboardDoneButton()
            .environment(\.editMode, $editMode)
            .onAppear {
                store.interactor?.load(request: .init())
                #if DEBUG
                // Verification hooks: `-DemoSnapshot 1` deletes the food jar and
                // opens the restore list; `-RestoreLatestSnapshot 1` restores it.
                let worker = StorageWorker.shared
                if UserDefaults.standard.bool(forKey: "DemoSnapshot"),
                   let foodId = worker.settings().foodCategoryId {
                    store.interactor?.deleteCategory(request: .init(id: foodId))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showSnapshots = true }
                }
                if UserDefaults.standard.bool(forKey: "RestoreLatestSnapshot"),
                   let latest = worker.snapshots().first(where: { $0.kind == .deleteJar }) {
                    _ = worker.restoreSnapshot(id: latest.id)
                    store.interactor?.load(request: .init())
                }
                #endif
            }
            .onChange(of: store.currencySymbol) { store.persistSettings() }
            .onChange(of: store.dailyFoodText) { store.persistSettings() }
            .onChange(of: store.apartmentText) { store.persistSettings() }
            .onChange(of: store.billsText) { store.persistSettings() }
            .onChange(of: store.foodCategoryId) { store.persistSettings() }
            .onChange(of: store.apartmentCategoryId) { store.persistSettings() }
            .onChange(of: store.billsCategoryId) { store.persistSettings() }
            .onChange(of: remindMorning) { _, on in reminderToggleChanged(enabled: on) }
            .onChange(of: remindEvening) { _, on in reminderToggleChanged(enabled: on) }
            .onChange(of: remindRevision) { _, on in reminderToggleChanged(enabled: on) }
            .onChange(of: appLockEnabled) { _, on in
                // Confirm the user can actually pass the lock before enabling it.
                if on {
                    AppLock.authenticate { success in
                        if !success { appLockEnabled = false }
                    }
                }
            }
    }

    private var decoratedList: some View {
        behavioralList
            .alert(
                "Delete jar?",
                isPresented: Binding(
                    get: { store.pendingDeleteId != nil },
                    set: { if !$0 { store.pendingDeleteId = nil } }
                )
            ) {
                Button("Delete", role: .destructive) {
                    if let id = store.pendingDeleteId {
                        store.interactor?.deleteCategory(request: .init(id: id))
                        showUndoToast = true
                    }
                    store.pendingDeleteId = nil
                }
                Button("Cancel", role: .cancel) { store.pendingDeleteId = nil }
            } message: {
                Text("The jar and its whole history will be removed.")
            }
            .fullScreenCover(isPresented: $showOnboarding) {
                OnboardingView { showOnboarding = false }
            }
            .sheet(isPresented: $showRecurring) {
                RecurringSheet {
                    showRecurring = false
                    Reminders.reschedule(worker: .shared)
                }
            }
            .sheet(isPresented: $showApplePay) {
                ApplePaySheet { showApplePay = false }
            }
            .sheet(isPresented: $showSnapshots) {
                SnapshotsSheet(
                    onRestored: {
                        showSnapshots = false
                        store.interactor?.load(request: .init())
                    },
                    onDone: { showSnapshots = false }
                )
            }
            .sheet(item: $exportURL) { item in
                ShareSheet(items: [item.url])
            }
            .undoToast(isPresented: $showUndoToast) {
                store.interactor?.undoDeleteCategory()
            }
            .fileImporter(isPresented: $showImportPicker, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let secured = url.startAccessingSecurityScopedResource()
                defer { if secured { url.stopAccessingSecurityScopedResource() } }
                pendingImportData = try? Data(contentsOf: url)
                importSucceeded = pendingImportData != nil
                if pendingImportData == nil { showImportResult = true }
            }
            .alert("Replace all data?", isPresented: Binding(
                get: { pendingImportData != nil },
                set: { if !$0 { pendingImportData = nil } }
            )) {
                Button("Import", role: .destructive) {
                    if let data = pendingImportData {
                        importSucceeded = StorageWorker.shared.importJSON(data)
                        showImportResult = true
                        store.interactor?.load(request: .init())
                    }
                    pendingImportData = nil
                }
                Button("Cancel", role: .cancel) { pendingImportData = nil }
            } message: {
                Text("Everything in Jarz will be replaced with the backup contents.")
            }
            .alert(importSucceeded ? Text("Data imported") : Text("Import failed"),
                   isPresented: $showImportResult) {
                Button("OK", role: .cancel) {}
            } message: {
                if !importSucceeded {
                    Text("The file doesn't look like a Jarz backup.")
                }
            }
    }

    @AppStorage(Reminders.morningKey) private var remindMorning = false
    @AppStorage(Reminders.eveningKey) private var remindEvening = false
    @AppStorage(Reminders.revisionKey) private var remindRevision = false
    @AppStorage(AppLock.storageKey) private var appLockEnabled = false

    @State private var showExportDialog = false
    @State private var showRecurring = false
    @State private var showSnapshots = false
    @State private var showApplePay = false
    @State private var showImportPicker = false
    @State private var pendingImportData: Data?
    @State private var showImportResult = false
    @State private var importSucceeded = false

    @State private var showUndoToast = false

    // MARK: App icon

    private struct IconChoice: Identifiable {
        let id: String          // alternate icon name; empty = primary
        let preview: String
        var alternateName: String? { id.isEmpty ? nil : id }
    }

    private static let iconChoices: [IconChoice] = [
        IconChoice(id: "", preview: "IconPreviewInk"),
        IconChoice(id: "AppIconPaper", preview: "IconPreviewPaper"),
        IconChoice(id: "AppIconJar", preview: "IconPreviewJar"),
    ]

    private var appIconRow: some View {
        HStack(spacing: 0) {
            Text("App icon")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
            Spacer()
            HStack(spacing: 14) {
                ForEach(Self.iconChoices) { choice in
                    Button {
                        UIApplication.shared.setAlternateIconName(choice.alternateName)
                        selectedIcon = choice.id
                        Haptics.tap()
                    } label: {
                        Image(choice.preview)
                            .resizable()
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(selectedIcon == choice.id ? Theme.accent : Theme.hairline,
                                            lineWidth: selectedIcon == choice.id ? 2 : 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @State private var selectedIcon = UIApplication.shared.alternateIconName ?? ""

    @ViewBuilder
    private var remindersRows: some View {
        Toggle(isOn: $remindMorning) {
            Text("Morning food budget (9:00)")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        Toggle(isOn: $remindEvening) {
            Text("Evening carry-over (21:00)")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        Toggle(isOn: $remindRevision) {
            Text("Revision every two weeks")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
        settingsButton("Recurring payments", icon: "chevron.right") { showRecurring = true }
    }

    private var privacyRows: some View {
        Toggle(isOn: $appLockEnabled) {
            Text("Lock with Face ID")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
        }
        .tint(Theme.accent)
    }

    @ViewBuilder
    private var syncRows: some View {
        HStack {
            Text("iCloud sync")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
            Spacer()
            (StorageWorker.shared.iCloudSyncActive() ? Text("On") : Text("Off"))
                .font(.system(size: 16))
                .foregroundStyle(StorageWorker.shared.iCloudSyncActive()
                                 ? Theme.accent : Theme.secondary)
        }
        Text("Managed by iOS: Settings → your name → iCloud → Saved to iCloud → Jarz.")
            .font(.system(size: 12))
            .foregroundStyle(Theme.secondary)

        settingsButton("Export data", icon: "square.and.arrow.up") { showExportDialog = true }
            .confirmationDialog("Choose format", isPresented: $showExportDialog, titleVisibility: .visible) {
                Button("JSON (full backup)") { exportData(csv: false) }
                Button("CSV (spreadsheet)") { exportData(csv: true) }
            }
        settingsButton("Import data", icon: "square.and.arrow.down") { showImportPicker = true }
        settingsButton("Restore previous state", icon: "clock.arrow.circlepath") { showSnapshots = true }
    }

    private var aboutRows: some View {
        settingsButton("How Jarz works", icon: "chevron.right") { showOnboarding = true }
    }

    private func settingsButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reminderToggleChanged(enabled: Bool) {
        if enabled {
            Reminders.requestAuthorization { granted in
                if granted {
                    Task { @MainActor in Reminders.reschedule(worker: .shared) }
                } else {
                    remindMorning = false
                    remindEvening = false
                    remindRevision = false
                }
            }
        } else {
            Reminders.reschedule(worker: .shared)
        }
    }

    private func exportData(csv: Bool) {
        guard let data = csv ? StorageWorker.shared.exportCSV() : StorageWorker.shared.exportJSON()
        else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let name = "Jarz-\(csv ? "transactions" : "backup")-\(formatter.string(from: Date())).\(csv ? "csv" : "json")"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard (try? data.write(to: url)) != nil else { return }
        exportURL = ExportItem(url: url)
    }

    private struct ExportItem: Identifiable {
        let url: URL
        var id: String { url.absoluteString }
    }

    @State private var exportURL: ExportItem?

    @State private var editMode: EditMode = .inactive

    @ViewBuilder
    private var jarsRows: some View {
                    ForEach(store.categories) { category in
                        TextField("Name", text: store.nameBinding(for: category.id))
                            .font(.system(size: 16))
                    }
                    .onDelete { offsets in
                        if let index = offsets.first {
                            store.pendingDeleteId = store.categories[index].id
                        }
                    }
                    .onMove { from, to in
                        store.interactor?.moveCategory(request: .init(from: from, to: to))
                    }
                    HStack {
                        TextField("New jar", text: $store.newCategoryName)
                            .font(.system(size: 16))
                        Button {
                            store.addCategory()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        .disabled(store.newCategoryName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        Section {
            content()
                .listRowBackground(Theme.bg)
                .listRowSeparatorTint(Theme.hairline)
        } header: {
            SectionLabel(title)
                .padding(.leading, -8)
                .padding(.top, 8)
        }
    }

    private func amountRow(_ label: String, text: Binding<String>) -> some View {
        HStack {
            Text(LocalizedStringKey(label))
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
            Spacer()
            TextField("0", text: text)
                .font(Theme.serif(17))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 140)
        }
    }

    private func categoryPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(LocalizedStringKey(title), selection: selection) {
            Text("None").tag(UUID?.none)
            ForEach(store.categories) { category in
                Text(category.name).tag(UUID?.some(category.id))
            }
        }
        .font(.system(size: 16))
        .tint(Theme.secondary)
    }
}
