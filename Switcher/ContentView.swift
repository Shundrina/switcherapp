import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SwitchItem.createdAt) private var items: [SwitchItem]
    @State private var isAddingSwitch = false
    @State private var selectedItem: SwitchItem?
    @State private var itemPendingDeletion: SwitchItem?
    /// Запам'ятовується під час свайпу: поки вікно зникає, перемикача вже може не бути.
    @State private var deletionTitle = ""
    @Environment(\.now) private var now
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(NotificationRouter.self) private var router: NotificationRouter?
    @Environment(NotificationHints.self) private var hints: NotificationHints?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var onCount: Int {
        items.filter(\.isOn).count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                if items.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .background(Theme.background)
            .navigationTitle("Перемикачі")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selectedItem) { item in
                // Інший перемикач зі сповіщення — новий екран, без стану попереднього (відкритих вікон, редагування).
                // `uuid`, а не `persistentModelID`: той до першого збереження тимчасовий, і екран нового перемикача
                // після збереження створився б наново.
                SwitchHistoryView(item: item)
                    .id(item.uuid)
            }
            .sheet(isPresented: $isAddingSwitch) {
                AddSwitchView()
            }
            .alert(deletionTitle, isPresented: isConfirmingDeletion, presenting: itemPendingDeletion) { item in
                Button(SwitchDeletion.confirmButtonTitle, role: .destructive) {
                    withAnimation {
                        _ = SwitchDeletion.delete(item, from: modelContext, reminders: reminders)
                    }
                }
                Button(SwitchDeletion.cancelButtonTitle, role: .cancel) {}
            } message: { _ in
                Text(SwitchDeletion.confirmationMessage)
            }
            // `initial`: сповіщення могли натиснути, коли списку ще не було (запуск, онбординг).
            .onChange(of: router?.pendingSwitchID, initial: true) { _, switchID in
                guard let router, let switchID else { return }
                router.pendingSwitchID = nil
                openFromNotification(switchID, router: router)
            }
        }
        .tint(Theme.ink)
    }

    private func openFromNotification(_ switchID: UUID, router: NotificationRouter) {
        let target = items.first { $0.uuid == switchID }
        switch NotificationNavigation.resolve(switchID: switchID, switchExists: target != nil,
                                              hasUnsavedChanges: router.hasUnsavedChanges) {
        case .stay:
            return
        case .showSwitch, .showList:
            router.closeWindows()
            isAddingSwitch = false
            itemPendingDeletion = nil
            selectedItem = target
        }
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(
            get: { itemPendingDeletion != nil },
            set: { if !$0 { itemPendingDeletion = nil } }
        )
    }

    /// На великих розмірах шрифту «Увімкнено N з M» — під рядком із «+»: «+» вирівняний по низу, і з цим
    /// написом у кілька рядків опинився б нижче за заголовок.
    private var header: some View {
        let countBelowTitleRow = typeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(SwitchFormatting.locale)))
                        .wrapsWholeWords()
                        .capsStyle()
                        .accessibilityIdentifier("mainDate")
                    // Межа — найбільший розмір, при якому слово, проміжок і кружечок «+» уміщаються в один
                    // рядок на найвужчому iPhone (375 pt) з полями по 20 pt.
                    Text("Перемикачі")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Theme.ink)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        .accessibilityIdentifier("mainTitle")
                    if !countBelowTitleRow {
                        onCountText
                    }
                }
                Spacer(minLength: 8)
                Button {
                    isAddingSwitch = true
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.background)
                        .frame(width: 44, height: 44)
                        .background(Theme.ink, in: Circle())
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .accessibilityShowsLargeContentViewer()
                .accessibilityLabel("Додати перемикач")
                .accessibilityIdentifier("addSwitchButton")
            }
            if countBelowTitleRow {
                onCountText
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 16)
        // Список під шапкою забирає всю висоту й на великих розмірах шрифту стискав би шапку — дата обрізалася.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// «N з M» — через нерозривні пробіли, щоб на великих розмірах шрифту не розривалося «з / 10».
    @ViewBuilder
    private var onCountText: some View {
        if !items.isEmpty {
            Text("Увімкнено \(onCount)\u{00A0}з\u{00A0}\(items.count)")
                .accessibilityLabel("Увімкнено \(onCount) з \(items.count)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.muted)
                .contentTransition(.numericText())
                .animation(.default, value: onCount)
        }
    }

    private var list: some View {
        List {
            // Першим рядком, прокручується разом зі списком.
            if let hints, hints.showsDisabledCardOnMainScreen(permission: reminders?.permission ?? .notDetermined,
                                                              items: items) {
                NotificationsDisabledCard {
                    withAnimation { hints.dismissDisabledCard() }
                }
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            ForEach(items) { item in
                SwitchRow(item: item) {
                    selectedItem = item
                }
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .swipeActions(edge: .trailing) {
                    // Без ролі destructive: з нею список прибирає рядок одразу, не чекаючи підтвердження.
                    Button("Видалити") {
                        deletionTitle = SwitchDeletion.confirmationTitle(for: item.name)
                        itemPendingDeletion = item
                    }
                    .tint(.red)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // На iPhone без смужки «додому» (SE) остання картка інакше впиралася б у низ екрана.
        .contentMargins(.bottom, 24, for: .scrollContent)
    }

    /// Прокручується, коли на великих розмірах шрифту не вміщається на екран; інакше стоїть посередині,
    /// як без прокрутки. Бокові поля на великих розмірах вужчі — щоб «перемикач» уміщався в кнопку цілим словом.
    private var emptyState: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 28) {
                    EmptyStateToggle()
                    VStack(spacing: 8) {
                        Text("Поки що жодного перемикача")
                            .font(.title2.bold())
                            .wrapsWholeWords()
                            .foregroundStyle(Theme.ink)
                            .accessibilityIdentifier("emptyStateTitle")
                        Text("Додайте перший — наприклад, «Полила квіти» чи «Двері зачинені». Застосунок запам'ятає, коли ви його перемкнули.")
                            .font(.subheadline)
                            .wrapsWholeWords()
                            .foregroundStyle(Theme.muted)
                            .accessibilityIdentifier("emptyStateMessage")
                    }
                    .multilineTextAlignment(.center)
                    Button {
                        isAddingSwitch = true
                    } label: {
                        Text("Додати перемикач")
                            .font(.headline)
                            .wrapsWholeWords()
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Theme.background)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 14)
                            .frame(minHeight: 52)
                            .background(Theme.ink, in: Capsule())
                    }
                    .accessibilityIdentifier("emptyStateAddButton")
                }
                .padding(.horizontal, typeSize.isAccessibilitySize ? 20 : 36)
                .padding(.bottom, 80)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

private struct SwitchRow: View {
    let item: SwitchItem
    let onOpen: () -> Void
    @Environment(\.now) private var now
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                largeTextLayout
            } else {
                HStack(spacing: 14) {
                    Button(action: onOpen) {
                        SwitchCardLabel(name: item.name, status: item.statusText(now: now), icon: item.icon, tone: item.tone,
                                        isOn: item.isOn)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Відкрити історію")
                    .accessibilityIdentifier("switchRowOpenButton")

                    toggle
                }
            }
        }
        .padding(16)
        // Колір розливається від перемикача: на великих розмірах шрифту він угорі праворуч.
        .switchCard(isOn: item.isOn, tone: item.tone,
                    origin: typeSize.isAccessibilitySize ? UnitPoint(x: 0.88, y: 0.15) : UnitPoint(x: 0.88, y: 0.5))
    }

    /// На великих розмірах шрифту поруч зі значком і перемикачем для назви й стану лишається замало місця:
    /// значок і перемикач — угорі, назва й стан — під ними на всю ширину картки. Значок теж відкриває історію,
    /// а для VoiceOver його назва — у мітці кнопки з текстом; VoiceOver, як і на звичайному шрифті, читає
    /// спершу кнопку, потім перемикач.
    private var largeTextLayout: some View {
        let status = item.statusText(now: now)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Button(action: onOpen) {
                    IconBubble(icon: item.icon, tone: item.tone, isOn: item.isOn)
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                toggle
            }
            Button(action: onOpen) {
                SwitchCardText(name: item.name, status: status, isOn: item.isOn)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.icon.title), \(item.name), \(status)")
            .accessibilityHint("Відкрити історію")
            .accessibilityIdentifier("switchRowOpenButton")
            .accessibilitySortPriority(1)
        }
        .accessibilityElement(children: .contain)
    }

    private var toggle: some View {
        Toggle(item.name, isOn: Binding(
            get: { item.isOn },
            set: { isOn in
                item.setOn(isOn)
                Task { await reminders?.didToggle(item) }
            }
        ))
        .labelsHidden()
        .toggleStyle(LampToggleStyle())
        .accessibilityIdentifier("switchRowToggle")
    }
}

#Preview {
    ContentView()
        .modelContainer(for: SwitchItem.self, inMemory: true)
}
