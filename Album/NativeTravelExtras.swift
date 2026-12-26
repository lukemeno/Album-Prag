import SwiftUI
import PhotosUI
import UIKit
import AVFoundation

public struct NativeExpensesView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editorRoute: ExpenseEditorRoute?
    @State private var showingSettlement = false
    @State private var feedbackTick = 0
    @State private var expenseToDelete: TravelExpense?
    @State private var showingDeleteConfirmation = false
    @State private var deleteError: String?

    /// Aus dem ✦-Fächer: gleich die Eingabe öffnen statt der Liste.
    private let startAdding: Bool
    @State private var didStartAdding = false
    public init(startAdding: Bool = false) { self.startAdding = startAdding }

    private var expenses: [TravelExpense] { TravelLedger.visibleExpenses(store.data.trip.expenses ?? []) }
    private var settlements: [TravelSettlement] { store.data.trip.settlements ?? [] }
    private var confirmedSettlements: [TravelSettlement] {
        settlements.filter { $0.amountCents != 0 }.sorted { $0.createdAt > $1.createdAt }
    }
    private var balances: [String: Int] { TravelLedger.balances(expenses: expenses, settlements: settlements) }
    private var transfers: [TravelTransfer] { TravelLedger.transfers(expenses: expenses, settlements: settlements) }
    private var participants: [String] {
        TravelLedger.people(me: store.me, travelers: store.data.trip.travelers ?? [], expenses: expenses)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.xl) {
                    if let deleteError {
                        Text(deleteError)
                            .schrift(.klein)
                            .foregroundStyle(Stitch.action)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("expenses-delete-error")
                    }
                    balanceCard
                    if !expenses.isEmpty { expenseList }
                    if !confirmedSettlements.isEmpty { settlementList }
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.s)
                .padding(.bottom, Stitch.Space.xxl)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(PaperBackground())
            .onAppear {
                guard startAdding, !didStartAdding else { return }
                didStartAdding = true
                editorRoute = .add
            }
            .blattKopf("Ausgaben", closeLabel: "Ausgaben schließen", onClose: { dismiss() })
            .festeAktion {
                Button("Ausgabe hinzufügen", systemImage: "plus") { editorRoute = .add }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("expenses-add")
            }
            .sheet(item: $editorRoute) { route in
                NativeExpenseEditor(expense: route.expense, participants: participants) { changedExpense in
                    let saved = store.saveExpense(changedExpense)
                    if saved { feedbackTick += 1 }
                    return saved
                }
            }
            .confirmationDialog("Ausgabe löschen?", isPresented: $showingDeleteConfirmation, presenting: expenseToDelete) { expense in
                Button("Ausgabe löschen", role: .destructive) { delete(expense) }
                    .accessibilityIdentifier("expense-delete-confirm")
                Button("Abbrechen", role: .cancel) { expenseToDelete = nil }
            } message: { expense in
                Text("„\(expense.title)“ wird aus der gemeinsamen Abrechnung entfernt.")
            }
            .sheet(isPresented: $showingSettlement) {
                NativeSettlementView(transfers: transfers, me: store.me) { entries in
                    var trip = store.data.trip
                    trip.settlements = (trip.settlements ?? []) + entries
                    let saved = store.updateTrip(trip)
                    if saved { feedbackTick += 1 }
                    return saved
                }
            }
            .sensoryFeedback(.success, trigger: feedbackTick)
        }
    }

    private var balanceCard: some View {
        let mine = balances[store.me, default: 0]
        let own = transfers.filter { $0.from == store.me || $0.to == store.me }
        // Bin ich quitt, zeigt die Karte, was unter den anderen noch offen ist.
        let shown = own.isEmpty ? transfers : own
        return VStack(alignment: .leading, spacing: Stitch.Space.m) {
            if expenses.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    Text("Noch keine Ausgabe eingetragen")
                        .schrift(.abschnitt).foregroundStyle(Stitch.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Trag ein, wer bezahlt hat und wer sich beteiligt. Album berechnet, wer wem noch Geld schuldet.")
                        .schrift(.neben).foregroundStyle(Stitch.inkSoft)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else if mine == 0 {
                Text(transfers.isEmpty ? "Alles ausgeglichen" : "Du bist quitt")
                    .schrift(.titel).foregroundStyle(Stitch.ink)
                    .accessibilityAddTraits(.isHeader)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Text(mine > 0 ? "Du bekommst" : "Du schuldest")
                        .schrift(.neben).foregroundStyle(Stitch.inkSoft)
                    Text(euro(abs(mine)))
                        .font(saldoSchrift).tracking(-0.9).monospacedDigit().foregroundStyle(Stitch.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : Stitch.Motion.panel, value: mine)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            if !shown.isEmpty {
                VStack(spacing: Stitch.Space.xs) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, transfer in
                        transferRow(transfer, index: index)
                    }
                }
                Button { showingSettlement = true } label: {
                    Text("Ausgleichen").frame(maxWidth: .infinity)
                }
                .buttonStyle(LeiserKnopf())
                .accessibilityIdentifier("expenses-settle")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard(.pinned, padding: Stitch.Space.page)
    }

    private func transferRow(_ transfer: TravelTransfer, index: Int) -> some View {
        let other = transfer.from == store.me ? transfer.to : transfer.from
        let text = transfer.from == store.me ? "an \(transfer.to)"
            : transfer.to == store.me ? "von \(transfer.from)"
            : "\(transfer.from) an \(transfer.to)"
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return HStack(alignment: type.isAccessibilitySize ? .top : .center, spacing: Stitch.Space.s) {
            Text(String(other.prefix(1)).uppercased())
                .schrift(.klein.semibold).dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(Color(white: 0.09))
                .frame(width: 28, height: 28)
                .background(index.isMultiple(of: 2)
                            ? Color(red: 0.91, green: 0.855, blue: 0.784)
                            : Color(red: 0.827, green: 0.875, blue: 0.886), in: Circle())
                .accessibilityHidden(true)
            layout {
                Text(text).schrift(.neben).foregroundStyle(Stitch.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(euro(transfer.amountCents))
                    .schrift(.neben.semibold).monospacedDigit().foregroundStyle(Stitch.ink)
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var expenseList: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle(title: "Eingetragen") {
                Text("\(euro(expenses.reduce(0) { $0 + $1.amountCents })) zusammen")
                    .schrift(.neben).monospacedDigit().foregroundStyle(Stitch.inkSoft)
            }
            VStack(spacing: 0) {
                ForEach(expenses) { expense in
                    if expense.id != expenses.first?.id {
                        Rectangle().fill(Stitch.line).frame(height: 1).accessibilityHidden(true)
                    }
                    expenseRow(expense)
                }
            }
            .padding(.horizontal, Stitch.Space.m)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .stitchElevation(.pinned)
        }
    }

    /// Was schon bezahlt ist. Ein Irrtum lässt sich hier zurücknehmen.
    private var settlementList: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle("Ausgeglichen")
            VStack(spacing: 0) {
                ForEach(confirmedSettlements) { settlement in
                    if settlement.id != confirmedSettlements.first?.id {
                        Rectangle().fill(Stitch.line).frame(height: 1).accessibilityHidden(true)
                    }
                    settlementRow(settlement)
                }
            }
            .padding(.horizontal, Stitch.Space.m)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .stitchElevation(.pinned)
        }
    }

    private func settlementRow(_ settlement: TravelSettlement) -> some View {
        let who = "\(settlement.from == store.me ? "Du" : settlement.from) an \(settlement.to == store.me ? "dich" : settlement.to)"
        let layout = type >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return layout {
            VStack(alignment: .leading, spacing: 0) {
                Text(who).schrift(.text.semibold).foregroundStyle(Stitch.ink)
                Text("\(euro(settlement.amountCents)), \(settlement.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .schrift(.klein).monospacedDigit().foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button {
                if store.revokeSettlement(id: settlement.id) { feedbackTick += 1; deleteError = nil }
                else { deleteError = "Der Ausgleich konnte nicht zurückgenommen werden." }
            } label: {
                Text("Zurücknehmen").schrift(.neben.semibold).foregroundStyle(Stitch.ink)
                    .frame(minHeight: Stitch.Size.touch).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ausgleich \(who) zurücknehmen")
            .accessibilityIdentifier("settlement-revoke")
        }
        .padding(.vertical, Stitch.Space.xs)
    }

    /// Die ganze Zeile öffnet Bearbeiten und Löschen.
    private func expenseRow(_ expense: TravelExpense) -> some View {
        let payer = expense.payer == store.me ? "Du" : expense.payer
        let amount = euro(expense.amountCents)
        let stacked = type >= .xxLarge
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xxs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        return Menu {
            Button("Ausgabe bearbeiten", systemImage: "pencil") { editorRoute = .edit(expense) }
                .accessibilityLabel("Ausgabe \(expense.title) bearbeiten")
                .accessibilityIdentifier("expense-edit-\(expense.id)")
            Button("Ausgabe löschen", systemImage: "trash", role: .destructive) {
                expenseToDelete = expense
                showingDeleteConfirmation = true
            }
            .accessibilityLabel("Ausgabe \(expense.title) löschen")
            .accessibilityIdentifier("expense-delete-\(expense.id)")
        } label: {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: "receipt")
                    .font(.body).foregroundStyle(Stitch.ink)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 40, height: 40)
                    .background(Stitch.selection, in: Circle())
                layout {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(expense.title).schrift(.text.semibold).foregroundStyle(Stitch.ink)
                        Text("\(payer), für \(expense.participants.count)")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(amount)
                        .schrift(.text.semibold).monospacedDigit().foregroundStyle(Stitch.ink)
                        .fixedSize()
                }
                Image(systemName: "ellipsis")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Stitch.inkSoft)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Stitch.Space.s)
            .frame(minHeight: Stitch.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(ZeilenDruck())
        .accessibilityLabel("\(expense.title), \(payer == "Du" ? "du hast" : "\(payer) hat") bezahlt, für \(expense.participants.count), \(amount)")
        .accessibilityHint("Bearbeiten oder löschen")
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("expense-row-\(expense.id)")
    }

    private func delete(_ expense: TravelExpense) {
        if store.deleteExpense(id: expense.id) {
            deleteError = nil
            feedbackTick += 1
        } else {
            deleteError = "Die Ausgabe konnte nicht gelöscht werden."
        }
        expenseToDelete = nil
    }

}

@MainActor private let euroFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "de_DE")
    formatter.numberStyle = .currency
    formatter.currencyCode = "EUR"
    return formatter
}()

@MainActor private func euro(_ cents: Int) -> String {
    euroFormatter.string(from: NSNumber(value: Double(cents) / 100)) ?? "\(cents) ct"
}

/// Der eine große Betrag: Saldo und Betragsfeld.
private let saldoSchrift = Font.custom("Inter", size: 44, relativeTo: .largeTitle).weight(.bold)

private enum ExpenseEditorRoute: Identifiable {
    case add
    case edit(TravelExpense)
    var id: String {
        switch self { case .add: "add"; case .edit(let expense): "edit-\(expense.id)" }
    }
    var expense: TravelExpense? { if case .edit(let value) = self { value } else { nil } }
}

private struct NativeExpenseEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let initialParticipants: [String]
    let initialExpense: TravelExpense?
    let onSave: (TravelExpense) -> Bool
    @State private var title = ""
    @State private var amount = ""
    @State private var currency: TravelCurrency = .eur
    @State private var rate = "25"
    @State private var payer: String
    @State private var selected: Set<String>
    @State private var newParticipant = ""
    @State private var addedParticipants: [String] = []
    @State private var error: String?
    @State private var confirmDiscard = false
    private let initialTitle: String
    private let initialAmount: String
    private let initialCurrency: TravelCurrency
    private let initialRate: String
    private let initialPayer: String
    private let initialSelected: Set<String>
    @FocusState private var amountFocused: Bool
    @FocusState private var titleFocused: Bool

    private var hasChanges: Bool {
        if initialExpense == nil {
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !amount.isEmpty
                || !addedParticipants.isEmpty
                || currency != initialCurrency
                || rate != initialRate
                || payer != initialPayer
                || selected != initialSelected
        }
        return title != initialTitle
            || amount != initialAmount
            || currency != initialCurrency
            || rate != initialRate
            || payer != initialPayer
            || selected != initialSelected
            || !addedParticipants.isEmpty
    }

    init(expense: TravelExpense? = nil, participants: [String], onSave: @escaping (TravelExpense) -> Bool) {
        initialExpense = expense
        var names = participants
        if let expense {
            for name in [expense.payer] + expense.participants where !names.contains(name) { names.append(name) }
        }
        initialParticipants = names
        self.onSave = onSave
        let startTitle = expense?.title ?? ""
        let startAmount = Self.amountText(expense?.originalMinor)
        let startCurrency = expense?.currency ?? .eur
        let startRate = expense.map { String(format: "%.2f", Double($0.exchangeRateHundredths) / 100).replacingOccurrences(of: ".", with: ",") } ?? "25"
        let startPayer = expense?.payer ?? names.first ?? "Ich"
        let startSelected = Set(expense?.participants ?? names)
        initialTitle = startTitle
        initialAmount = startAmount
        initialCurrency = startCurrency
        initialRate = startRate
        initialPayer = startPayer
        initialSelected = startSelected
        _title = State(initialValue: startTitle)
        _amount = State(initialValue: startAmount)
        _currency = State(initialValue: startCurrency)
        _rate = State(initialValue: startRate)
        _payer = State(initialValue: startPayer)
        _selected = State(initialValue: startSelected)
    }

    private static func amountText(_ minor: Int?) -> String {
        guard let minor else { return "" }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: Double(minor) / 100)) ?? ""
    }

    private var participantList: [String] {
        var names = initialParticipants
        names.append(contentsOf: addedParticipants)
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Betrag") {
                    let fields = type >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s)) : AnyLayout(HStackLayout(spacing: Stitch.Space.m))
                    fields {
                        TextField("0,00", text: $amount, prompt: .platzhalter("0,00"))
                            .font(saldoSchrift).tracking(-0.9).monospacedDigit()
                            .keyboardType(.decimalPad)
                            .focused($amountFocused)
                            .accessibilityLabel("Betrag")
                            .accessibilityIdentifier("expense-amount")
                        Picker("Währung", selection: $currency) {
                            ForEach(TravelCurrency.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .accessibilityLabel("Währung")
                    }
                    if currency == .czk {
                        TextField("Manueller Kurs (CZK für 1 EUR)", text: $rate, prompt: .platzhalter("Manueller Kurs (CZK für 1 EUR)"))
                            .keyboardType(.decimalPad)
                        Text("Manueller Kurs · \(rate.isEmpty ? "25" : rate) CZK = 1,00 EUR (Näherung)")
                            .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                    }
                }
                Section("Wofür") {
                    TextField("Titel", text: $title, prompt: .platzhalter("Titel"))
                        .focused($titleFocused)
                        .accessibilityIdentifier("expense-title")
                }
                Section("Bezahlt von") {
                    Picker("Person", selection: $payer) {
                        ForEach(participantList, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("Aufteilen auf") {
                    ForEach(participantList, id: \.self) { person in
                        Toggle(person, isOn: Binding(get: { selected.contains(person) }, set: { on in
                            if on { selected.insert(person) } else { selected.remove(person) }
                        }))
                    }
                    HStack(spacing: Stitch.Space.xs) {
                        TextField("Name", text: $newParticipant, prompt: .platzhalter("Name"))
                            .accessibilityIdentifier("expense-person-name")
                        Button("Person hinzufügen", systemImage: "plus.circle.fill") {
                            let name = newParticipant.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !name.isEmpty else { return }
                            guard !participantList.contains(name) else { newParticipant = ""; return }
                            addedParticipants.append(name)
                            selected.insert(name)
                            if !participantList.contains(payer) { payer = initialParticipants.first ?? name }
                            newParticipant = ""
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                        .disabled(newParticipant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("expense-add-person")
                    }
                }
                if let error { Text(error).schrift(.klein).foregroundStyle(Stitch.action) }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(ReiseStil.papier.ignoresSafeArea())
            .blattKopf(initialExpense == nil ? "Neue Ausgabe" : "Ausgabe bearbeiten", closeLabel: "Abbrechen",
                       closeIdentifier: "expense-cancel",
                       onClose: { if hasChanges { confirmDiscard = true } else { dismiss() } })
            .festeAktion {
                Button("Ausgabe speichern") { save() }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || amount.isEmpty || selected.isEmpty)
                    .accessibilityIdentifier("expense-save")
            }
            .discardGuard(hasChanges: hasChanges, isPresented: $confirmDiscard) { dismiss() }
            .task {
                guard initialExpense == nil else { return }
                // Erst nach dem Aufgleiten des Blatts nimmt das Feld den Fokus an.
                try? await Task.sleep(for: .milliseconds(500))
                if !Task.isCancelled && !titleFocused { amountFocused = true }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        do {
            var expense = try TravelExpense.make(title: title, amountText: amount, currency: currency,
                                                  exchangeRateText: currency == .czk ? rate : nil,
                                                  payer: payer, participants: participantList.filter { selected.contains($0) },
                                                  id: initialExpense?.id ?? UUID().uuidString)
            if let initialExpense { expense.createdAt = initialExpense.createdAt }
            guard onSave(expense) else { error = "Die Ausgabe konnte nicht gespeichert werden."; return }
            dismiss()
        } catch let value as TravelExpenseError { error = value.localizedDescription }
        catch { self.error = error.localizedDescription }
    }
}

private struct NativeSettlementView: View {
    @Environment(\.dismiss) private var dismiss
    let transfers: [TravelTransfer]
    let me: String
    let onConfirm: ([TravelSettlement]) -> Bool
    /// Vorausgewählt ist, was mich betrifft. Bin ich quitt, sind es die offenen Beträge der anderen.
    @State private var chosen: Set<String>
    @State private var error: String?

    init(transfers: [TravelTransfer], me: String, onConfirm: @escaping ([TravelSettlement]) -> Bool) {
        self.transfers = transfers
        self.me = me
        self.onConfirm = onConfirm
        let own = transfers.filter { $0.from == me || $0.to == me }
        _chosen = State(initialValue: Set((own.isEmpty ? transfers : own).map(\.id)))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    Text(transfers.count == 1 ? "Der Ausgleich wird nur im Album vermerkt."
                         : "Wähle, was schon bezahlt ist. Es wird nur im Album vermerkt.")
                        .schrift(.neben).foregroundStyle(Stitch.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(transfers) { transfer in
                        let isChosen = chosen.contains(transfer.id)
                        Button {
                            if isChosen { chosen.remove(transfer.id) } else { chosen.insert(transfer.id) }
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.s) {
                                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isChosen ? Stitch.ink : Stitch.inkSoft)
                                    .accessibilityHidden(true)
                                Text("\(transfer.from == me ? "Du" : transfer.from) an \(transfer.to == me ? "dich" : transfer.to)")
                                    .schrift(.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(euro(transfer.amountCents)).schrift(.text.semibold).monospacedDigit()
                                    .fixedSize()
                            }
                            .frame(minHeight: Stitch.Size.touch)
                            .stitchCard(padding: Stitch.Space.s)
                        }
                        .buttonStyle(KartenDruck())
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                    if let error { Text(error).schrift(.klein).foregroundStyle(Stitch.action) }
                }
                .padding(Stitch.Space.page)
            }
            .background(PaperBackground())
            .blattKopf("Ausgleichen", closeLabel: "Abbrechen", onClose: { dismiss() })
            .festeAktion {
                Button("Als ausgeglichen markieren") {
                    let entries = transfers.filter { chosen.contains($0.id) }.map { TravelSettlement(from: $0.from, to: $0.to, amountCents: $0.amountCents) }
                    if onConfirm(entries) { dismiss() } else { error = "Der Ausgleich konnte nicht gespeichert werden." }
                }
                .buttonStyle(StitchButton(primary: true))
                .disabled(chosen.isEmpty)
                .accessibilityIdentifier("settlement-confirm")
            }
        }
        .presentationDetents([.medium, .large])
    }
}

public struct NativeMemoriesView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let startWithCamera: Bool
    @State private var cameraPresented = false
    @State private var cameraUnavailable = false
    @State private var photoPickerPresented = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var photoLoadTask: Task<Void, Never>?
    @State private var remainingPhotos = 0
    @State private var viewing: PhotoViewing?
    @State private var linkingPhoto: TripMemoryPhoto?
    @State private var error: String?
    @State private var didStartCamera = false
    @State private var photoToDelete: TripMemoryPhoto?

    public init(startWithCamera: Bool = false) { self.startWithCamera = startWithCamera }

    private var photoPlaces: [Place] { store.places.filter { $0.image != nil } }
    private var tripPhotos: [TripMemoryPhoto] {
        store.data.tripMemories.filter { !$0.deleted }.sorted { $0.createdAt > $1.createdAt }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                if photoPlaces.isEmpty && tripPhotos.isEmpty { emptyState } else { photoGrid }
            }
            .background(PaperBackground())
            .safeAreaInset(edge: .top) {
                if remainingPhotos > 0 {
                    ProgressView(remainingPhotos == 1 ? "Noch 1 Foto" : "Noch \(remainingPhotos) Fotos")
                        .progressViewStyle(.automatic)
                        .schrift(.klein).foregroundStyle(Stitch.inkSoft)
                        .padding(.vertical, Stitch.Space.xs)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("memories-importing")
                }
            }
            .blattKopf("Fotos", closeLabel: "Fotos schließen", onClose: { dismiss() })
            .toolbar {
                if !photoPlaces.isEmpty || !tripPhotos.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { photoPickerPresented = true } label: { Label("Foto aus Mediathek", systemImage: "photo.on.rectangle") }
                            .accessibilityIdentifier("memories-library")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !photoPlaces.isEmpty || !tripPhotos.isEmpty {
                    cameraButton.padding(.horizontal, Stitch.Space.page)
                }
            }
            .sheet(isPresented: $cameraPresented) {
                CameraImagePicker { imageData in
                    cameraPresented = false
                    if let imageData { save(data: imageData) }
                } onCancel: { cameraPresented = false }
            }
            .deleteConfirmation(
                isPresented: Binding(get: { photoToDelete != nil }, set: { if !$0 { photoToDelete = nil } }),
                name: photoToDelete.flatMap { photo in photo.placeID.flatMap { id in store.places.first(where: { $0.id == id })?.title } } ?? "Erinnerungsfoto",
                message: "Das Foto verschwindet auch auf den anderen iPhones.",
                onDelete: {
                    if let photo = photoToDelete { store.deleteTripMemory(id: photo.id) }
                    photoToDelete = nil
                },
                preview: {
                    if let photo = photoToDelete {
                        LokaleFotoflaeche(url: store.tripMemoryURL(for: photo, thumbnail: true)) { Stitch.card }
                            .frame(height: 220).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    }
                })
            .photosPicker(isPresented: $photoPickerPresented, selection: $photoItems,
                          maxSelectionCount: 50, selectionBehavior: .ordered, matching: .images)
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                photoItems = []
                importPhotos(items)
            }
            .alert("Kamera nicht verfügbar", isPresented: $cameraUnavailable) {
                Button("Schließen", role: .cancel) {}
            } message: {
                Text("Auf diesem Gerät ist keine Kamera verfügbar, oder Album hat keinen Zugriff darauf. Wähle stattdessen ein Foto aus der Mediathek.")
            }
            .alert("Foto konnte nicht gespeichert werden", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Schließen", role: .cancel) { error = nil }
            } message: { Text(error ?? "") }
            .photoViewer($viewing, root: store.root)
            .sheet(item: $linkingPhoto) { photo in
                NavigationStack {
                    List {
                        Section("Foto zuordnen") {
                            Button("Ohne Ortszuordnung") { setPlace(nil, for: photo) }
                            ForEach(store.places.filter { !$0.deleted }) { place in
                                Button(place.title) { setPlace(place.id, for: photo) }.foregroundStyle(Stitch.ink)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden).background(PaperBackground())
                    .blattKopf("Ort verknüpfen", onClose: { linkingPhoto = nil })
                }
                .presentationDetents([.medium, .large])
            }
            .onAppear {
                guard startWithCamera, !didStartCamera else { return }
                didStartCamera = true
                openCamera()
            }
            .task { await store.refreshAuthenticatedUserID() }
        }
    }

    private var cameraButton: some View {
        Button("Foto aufnehmen", systemImage: "camera") { openCamera() }
            .buttonStyle(StitchButton(primary: true))
            .accessibilityIdentifier("memories-camera")
            .padding(.vertical, Stitch.Space.xs)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            ReiseMotiv(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName)
                .aspectRatio(2, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 24))
            Text("Euer erstes Foto").schrift(.titel).foregroundStyle(Stitch.ink)
            Text("Füge ein Foto für eure Gruppe hinzu. Den Ort kannst du auch später zuordnen.")
                .schrift(.neben).foregroundStyle(Stitch.inkSoft).fixedSize(horizontal: false, vertical: true)
            cameraButton
            Button("Aus Mediathek wählen", systemImage: "photo.on.rectangle") { photoPickerPresented = true }
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("memories-library")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
        .padding(Stitch.Space.page)
    }

    private var photoGrid: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.l) {
            if !tripPhotos.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    SectionTitle("Gemeinsame Fotos")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Stitch.Space.s)], spacing: Stitch.Space.s) {
                        ForEach(tripPhotos) { tripMemoryCard($0) }
                    }
                }
            }
            if !photoPlaces.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    SectionTitle("Fotos von Orten")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Stitch.Space.s)], spacing: Stitch.Space.s) {
                        ForEach(photoPlaces) { memoryCard($0) }
                    }
                }
            }
        }
        .padding(.horizontal, Stitch.Space.page).padding(.top, Stitch.Space.s).padding(.bottom, 110)
    }

    private func tripMemoryCard(_ photo: TripMemoryPhoto) -> some View {
        let imageURL = store.tripMemoryURL(for: photo, thumbnail: true)
        return Button { viewing = store.viewing(photo, in: tripPhotos) } label: {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                LokaleFotoflaeche(url: imageURL) {
                    ZStack { ReiseStil.auswahl; Image(systemName: "photo").foregroundStyle(Stitch.inkSoft) }
                }
                .frame(height: 150).frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                Text(photo.placeID.flatMap { id in store.places.first(where: { $0.id == id })?.title } ?? "Ohne Ortszuordnung")
                    .schrift(.ort).foregroundStyle(Stitch.ink).lineLimit(2)
                Text(photo.authorName.isEmpty ? photo.createdAt.formatted(date: .abbreviated, time: .omitted) : "Von \(photo.authorName)")
                    .schrift(.klein).foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading).stitchCard(padding: Stitch.Space.s)
        }
        .buttonStyle(KartenDruck())
        .contextMenu {
            if canManage(photo) {
                Button("Mit einem Ort verknüpfen", systemImage: "mappin.and.ellipse") { linkingPhoto = photo }
                if photo.placeID != nil {
                    Button("Ortsverknüpfung entfernen", systemImage: "link.badge.minus") { setPlace(nil, for: photo) }
                }
                Button("Foto löschen", systemImage: "trash", role: .destructive) { photoToDelete = photo }
            }
        }
        .accessibilityLabel(photo.placeID == nil ? "Reisefoto ohne Ortszuordnung, vergrößern" : "Reisefoto mit Ort, vergrößern")
    }

    private func memoryCard(_ place: Place) -> some View {
        Button {
            viewing = place.viewing(place.displayImage)
        } label: {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                AlbumPhoto(asset: place.displayImage, root: store.root, thumbnailWidth: 500)
                    .frame(height: 150).clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                Text(place.title).schrift(.ort).foregroundStyle(Stitch.ink).lineLimit(2)
                Text(place.category).schrift(.klein).foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading).stitchCard(padding: Stitch.Space.s)
        }
        .buttonStyle(KartenDruck()).accessibilityLabel("Foto von \(place.title), vergrößern")
    }

    private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { cameraUnavailable = true; return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: cameraUnavailable = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in if granted { cameraPresented = true } else { cameraUnavailable = true } }
            }
        case .authorized: cameraPresented = true
        @unknown default: cameraUnavailable = true
        }
    }

    /// Eins nach dem anderen, damit große Bilder den Speicher nicht füllen. Ein kaputtes Bild hält die übrigen nicht auf.
    private func importPhotos(_ items: [PhotosPickerItem]) {
        // Läuft weiter, auch wenn das Blatt schon zu ist. Sonst fehlten Fotos, ohne dass es jemand merkt.
        let earlier = photoLoadTask
        remainingPhotos += items.count
        photoLoadTask = Task { @MainActor in
            await earlier?.value
            var failed = 0
            for item in items {
                defer { remainingPhotos -= 1 }
                guard let data = try? await item.loadTransferable(type: Data.self), store.addTripMemory(data: data) != nil else {
                    failed += 1
                    continue
                }
            }
            guard failed > 0 else { return }
            _ = store.takeError()
            error = items.count == 1 ? "Das Foto konnte nicht geladen werden."
                : "\(failed) von \(items.count) Fotos konnten nicht geladen werden. Die übrigen sind gespeichert."
        }
    }

    private func save(data: Data?) {
        guard let data, store.addTripMemory(data: data) != nil else {
            error = store.takeError() ?? "Das Foto konnte nicht gespeichert werden."
            return
        }
    }

    private func setPlace(_ placeID: String?, for photo: TripMemoryPhoto) {
        var updated = photo
        updated.placeID = placeID
        store.updateTripMemory(updated)
        linkingPhoto = nil
    }

    private func canManage(_ photo: TripMemoryPhoto) -> Bool {
        if !photo.authorID.isEmpty { return photo.authorID.caseInsensitiveCompare(store.authenticatedUserID ?? "") == .orderedSame }
        return store.data.dirty.contains("photo-" + photo.id)
    }
}

extension AlbumStore {
    /// Der eigene Stand der gemeinsamen Kasse in einem Satz.
    var expenseSummary: String {
        let expenses = TravelLedger.visibleExpenses(data.trip.expenses ?? [])
        guard !expenses.isEmpty else { return "Kosten aufteilen" }
        let own = TravelLedger.balances(expenses: expenses, settlements: data.trip.settlements ?? [])[me] ?? 0
        if own > 0 { return "Du bekommst \(euro(own))" }
        if own < 0 { return "Du schuldest \(euro(-own))" }
        return "Alles ausgeglichen"
    }

    /// Was an Unterlagen schon da ist, sonst was hier hineingehört.
    var documentSummary: String {
        let flights = data.trip.flights?.count ?? 0, files = data.documents.count
        var parts: [String] = []
        if flights > 0 { parts.append(flights == 1 ? "1 Flug" : "\(flights) Flüge") }
        if data.trip.hotelDetails != nil || !data.trip.hotel.isEmpty { parts.append("Hotel") }
        if files > 0 { parts.append(files == 1 ? "1 PDF" : "\(files) PDFs") }
        return parts.isEmpty ? "Flüge, Hotel und PDFs" : parts.formatted(.list(type: .and).locale(Locale(identifier: "de_DE")))
    }

    /// Eigene Reisefotos im Betrachter, geöffnet bei `photo`.
    func viewing(_ photo: TripMemoryPhoto, in photos: [TripMemoryPhoto]) -> PhotoViewing {
        PhotoViewing(photos: photos.map { ViewerPhoto(file: tripMemoryURL(for: $0), title: $0.caption.isEmpty ? "Eigenes Foto" : $0.caption) },
                     start: photos.firstIndex { $0.id == photo.id } ?? 0)
    }
}

private struct CameraImagePicker: UIViewControllerRepresentable {
    var onImage: (Data?) -> Void
    var onCancel: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage, onCancel: onCancel) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController(); picker.sourceType = .camera; picker.delegate = context.coordinator; picker.allowsEditing = false; return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (Data?) -> Void; let onCancel: () -> Void
        init(onImage: @escaping (Data?) -> Void, onCancel: @escaping () -> Void) { self.onImage = onImage; self.onCancel = onCancel }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onCancel() }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onImage((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.92))
        }
    }
}
