import SwiftUI

// MARK: - Checklists (exam day, practical exam)

struct ChecklistItem: Identifiable {
    let id: String
    let title: String
    var note: String? = nil
}

struct ChecklistSection: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let items: [ChecklistItem]
}

/// A checklist whose ticks are kept on the device.
struct ChecklistView: View {
    let sections: [ChecklistSection]
    let storageKey: String
    var links: [GuideLink] = []
    var footnote: String? = nil

    @AppStorage private var stored: String

    init(sections: [ChecklistSection], storageKey: String, links: [GuideLink] = [], footnote: String? = nil) {
        self.sections = sections
        self.storageKey = storageKey
        self.links = links
        self.footnote = footnote
        _stored = AppStorage(wrappedValue: "", storageKey)
    }

    private var checked: Set<String> { Set(stored.split(separator: ",").map(String.init)) }
    private var total: Int { sections.reduce(0) { $0 + $1.items.count } }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Готово \(checked.count) з \(total)").font(.headline)
                    ProgressBar(value: Double(checked.count) / Double(max(1, total)), color: Palette.green)
                }
                .padding(.vertical, 4)
            }
            ForEach(sections) { section in
                Section {
                    ForEach(section.items) { item in
                        Button { toggle(item.id) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: checked.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(checked.contains(item.id) ? Palette.green : Color.secondary)
                                    .contentTransition(.symbolEffect(.replace))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .foregroundStyle(.primary)
                                        .strikethrough(checked.contains(item.id), color: .secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if let note = item.note {
                                        Text(note).font(.footnote).foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
            if !links.isEmpty {
                Section("Корисні посилання") {
                    ForEach(links) { link in
                        Link(destination: link.url) {
                            Label(link.title, systemImage: "arrow.up.right.square")
                        }
                    }
                }
            }
            if let footnote {
                Section {
                    Text(footnote).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !checked.isEmpty {
                Section {
                    Button("Зняти всі позначки", role: .destructive) { stored = "" }
                }
            }
        }
    }

    private func toggle(_ id: String) {
        Haptics.tap()
        var set = checked
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
        withAnimation { stored = set.sorted().joined(separator: ",") }
    }
}

struct GuideLink: Identifiable {
    let title: String
    let url: URL
    var id: String { title }
}

enum GuideLinks {
    static let hsc = URL(string: "https://hsc.gov.ua/")!
    static let queue = URL(string: "https://eq.hsc.gov.ua/")!
    static let codex = URL(string: "https://zakon.rada.gov.ua/laws/show/80731-10")!
}

struct ExamDayView: View {
    var body: some View {
        ChecklistView(sections: Self.sections, storageKey: "checklist.examDay",
                      links: [GuideLink(title: "Запис в електронну чергу ГСЦ", url: GuideLinks.queue),
                              GuideLink(title: "Адреси сервісних центрів — hsc.gov.ua", url: GuideLinks.hsc)],
                      footnote: "Порядок і перелік документів можуть змінюватися. Перед іспитом перевірте актуальні вимоги на офіційному сайті ГСЦ МВС або в сервісному центрі.")
            .navigationTitle("День іспиту")
    }

    static let sections: [ChecklistSection] = [
        ChecklistSection(id: "before", title: "Заздалегідь", symbol: "calendar", items: [
            ChecklistItem(id: "queue", title: "Запишіться на іспит в електронну чергу",
                          note: "Онлайн на сайті ГСЦ МВС або безпосередньо в сервісному центрі. Оберіть зручний ТСЦ і час."),
            ChecklistItem(id: "med", title: "Перевірте медичну довідку",
                          note: "Довідка про придатність до керування транспортним засобом має бути чинною."),
            ChecklistItem(id: "school", title: "Підготуйте документ про навчання в автошколі",
                          note: "Свідоцтво про закінчення закладу підготовки водіїв (або інший документ, якого вимагає ТСЦ)."),
            ChecklistItem(id: "pay", title: "Дізнайтеся вартість послуг і як оплатити",
                          note: "Актуальні суми — на сайті ГСЦ або в ТСЦ. Оплатити можна онлайн або на місці."),
            ChecklistItem(id: "mock", title: "Складіть 3–5 пробних іспитів поспіль без провалу"),
        ]),
        ChecklistSection(id: "docs", title: "Що взяти з собою", symbol: "wallet.pass", items: [
            ChecklistItem(id: "passport", title: "Паспорт громадянина України (ID-картка або книжечка)"),
            ChecklistItem(id: "tax", title: "РНОКПП (ідентифікаційний код)"),
            ChecklistItem(id: "medDoc", title: "Медична довідка"),
            ChecklistItem(id: "schoolDoc", title: "Свідоцтво автошколи"),
            ChecklistItem(id: "receipt", title: "Квитанція або спосіб оплати"),
            ChecklistItem(id: "glasses", title: "Окуляри або лінзи, якщо вони вказані в медичній довідці"),
        ]),
        ChecklistSection(id: "day", title: "У день іспиту", symbol: "sun.max", items: [
            ChecklistItem(id: "sleep", title: "Виспіться й поснідайте"),
            ChecklistItem(id: "early", title: "Приходьте за 15–20 хвилин до часу запису"),
            ChecklistItem(id: "phone", title: "Вимкніть телефон: під час іспиту ним користуватися не можна"),
            ChecklistItem(id: "read", title: "Читайте кожне питання до кінця й дивіться на всю ілюстрацію",
                          note: "20 питань, 20 хвилин, не більше 2 помилок. Складне питання можна пропустити й повернутися до нього."),
            ChecklistItem(id: "calm", title: "Не поспішайте: часу вистачає з запасом",
                          note: "У середньому на одне питання є хвилина."),
        ]),
    ]
}

struct PracticalExamView: View {
    var body: some View {
        ChecklistView(sections: Self.sections, storageKey: "checklist.practical",
                      footnote: "Склад вправ і маршрут залежать від категорії й сервісного центру. Уточнюйте вимоги в ТСЦ та у свого інструктора.")
            .navigationTitle("Практичний іспит")
    }

    static let sections: [ChecklistSection] = [
        ChecklistSection(id: "start", title: "Перед початком руху", symbol: "car.fill", items: [
            ChecklistItem(id: "walk", title: "Огляньте автомобіль і місце довкола нього"),
            ChecklistItem(id: "seat", title: "Налаштуйте сидіння, кермо й підголівник"),
            ChecklistItem(id: "mirrors", title: "Налаштуйте всі три дзеркала"),
            ChecklistItem(id: "belt", title: "Пристебніться ременем безпеки"),
            ChecklistItem(id: "lights", title: "Увімкніть світло фар, якщо цього вимагають ПДР"),
            ChecklistItem(id: "gear", title: "Перевірте нейтраль (або P) і стоянкове гальмо перед запуском"),
        ]),
        ChecklistSection(id: "site", title: "Вправи на майданчику (можуть бути)", symbol: "square.dashed", items: [
            ChecklistItem(id: "hill", title: "Зупинка й рушання на підйомі без відкату"),
            ChecklistItem(id: "parallel", title: "Паралельне паркування заднім ходом"),
            ChecklistItem(id: "box", title: "Заїзд у бокс заднім ходом"),
            ChecklistItem(id: "uturn", title: "Розворот в обмеженому просторі з заднім ходом"),
            ChecklistItem(id: "snake", title: "Проїзд «змійкою» між конусами"),
        ]),
        ChecklistSection(id: "route", title: "Маршрут у місті", symbol: "map", items: [
            ChecklistItem(id: "look", title: "Дзеркала й «сліпа зона» перед кожним маневром"),
            ChecklistItem(id: "signal", title: "Поворотник заздалегідь і вимкнути після маневру"),
            ChecklistItem(id: "stop", title: "Повна зупинка перед знаком «Рух без зупинки заборонено»"),
            ChecklistItem(id: "ped", title: "Пропускати пішоходів на переходах"),
            ChecklistItem(id: "speed", title: "Тримати швидкість за знаками, без різких гальмувань"),
            ChecklistItem(id: "lane", title: "Обирати правильну смугу до перехрестя"),
            ChecklistItem(id: "gap", title: "Тримати дистанцію й безпечний бічний інтервал"),
        ]),
        ChecklistSection(id: "errors", title: "Типові помилки, через які не складають", symbol: "exclamationmark.triangle", items: [
            ChecklistItem(id: "e1", title: "Не подивився в дзеркала перед перестроюванням"),
            ChecklistItem(id: "e2", title: "Відкат назад на підйомі або заглухлий двигун"),
            ChecklistItem(id: "e3", title: "Наїзд на суцільну лінію розмітки або конус"),
            ChecklistItem(id: "e4", title: "Не дав дорогу тому, хто мав перевагу"),
            ChecklistItem(id: "e5", title: "Перевищення швидкості"),
            ChecklistItem(id: "e6", title: "Неповна зупинка перед знаком «STOP» або стоп-лінією"),
        ]),
    ]
}

// MARK: - Fines

struct Fine: Identifiable {
    let id = UUID()
    let title: String
    let amount: String
    let article: String
    var extra: String? = nil
}

struct FineGroup: Identifiable {
    let title: String
    let symbol: String
    let fines: [Fine]
    var id: String { title }
}

struct FinesView: View {
    @State private var search = ""

    static let groups: [FineGroup] = [
        FineGroup(title: "Швидкість і рух", symbol: "speedometer", fines: [
            Fine(title: "Перевищення швидкості більш ніж на 20 км/год", amount: "340 грн", article: "ст. 122"),
            Fine(title: "Перевищення швидкості більш ніж на 50 км/год", amount: "1 700 грн", article: "ст. 122"),
            Fine(title: "Проїзд на заборонний сигнал світлофора або жест регулювальника", amount: "510 грн", article: "ст. 122"),
            Fine(title: "Порушення правил зупинки чи стоянки", amount: "340 грн", article: "ст. 122"),
        ]),
        FineGroup(title: "Безпека", symbol: "shield.lefthalf.filled", fines: [
            Fine(title: "Не пристебнуто ремінь безпеки або без мотошолома", amount: "510 грн", article: "ст. 121"),
            Fine(title: "Керування технічно несправним транспортним засобом", amount: "340 грн", article: "ст. 121"),
        ]),
        FineGroup(title: "Документи й право керування", symbol: "person.text.rectangle", fines: [
            Fine(title: "Немає при собі посвідчення водія, реєстраційного документа або поліса", amount: "425 грн", article: "ст. 126"),
            Fine(title: "Керування без права керування", amount: "3 400 грн", article: "ст. 126"),
            Fine(title: "Керування особою, позбавленою права керування", amount: "20 400 грн", article: "ст. 126"),
        ]),
        FineGroup(title: "Алкоголь і наркотики", symbol: "wineglass", fines: [
            Fine(title: "Керування в стані сп'яніння або відмова від огляду", amount: "17 000 грн", article: "ст. 130",
                 extra: "і позбавлення права керування на 1 рік"),
            Fine(title: "Те саме повторно протягом року", amount: "34 000 грн", article: "ст. 130",
                 extra: "і позбавлення права керування на 10 років"),
        ]),
    ]

    private var filtered: [FineGroup] {
        let q = search.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return Self.groups }
        return Self.groups.compactMap { group in
            let fines = group.fines.filter { $0.title.lowercased().contains(q) || $0.article.contains(q) }
            return fines.isEmpty ? nil : FineGroup(title: group.title, symbol: group.symbol, fines: fines)
        }
    }

    var body: some View {
        List {
            ForEach(filtered) { group in
                Section {
                    ForEach(group.fines) { fine in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(fine.title).fixedSize(horizontal: false, vertical: true)
                            HStack(alignment: .firstTextBaseline) {
                                Text(fine.amount)
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(Palette.red)
                                if let extra = fine.extra {
                                    Text(extra).font(.footnote).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 6)
                                Text(fine.article + " КУпАП").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                } header: {
                    Label(group.title, systemImage: group.symbol)
                }
            }
            Section {
                Text("Довідка для навчання, а не юридична консультація. Суми наведено орієнтовно за чинною редакцією КУпАП станом на 2025 рік і можуть змінюватися.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: GuideLinks.codex) {
                    Label("КУпАП на сайті Верховної Ради", systemImage: "arrow.up.right.square")
                }
            }
        }
        .searchable(text: $search, prompt: "Порушення або стаття")
        .navigationTitle("Штрафи")
    }
}
