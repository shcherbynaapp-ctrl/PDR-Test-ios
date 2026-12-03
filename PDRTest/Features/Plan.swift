import SwiftUI
import UIKit
import UserNotifications

/// Daily study plan up to the exam date.
@MainActor
enum StudyPlan {
    /// Questions a day to learn the rest of the base by the exam (nil without a date).
    static func dailyGoal(progress: ProgressStore, pool: [Question], daysLeft: Int?) -> Int {
        let left = max(0, pool.count - progress.learnedCount(in: pool))
        guard let daysLeft, daysLeft > 0 else { return min(60, max(20, left)) }
        // Leave the last day for exams only; every question needs about two answers to stick.
        let days = max(1, daysLeft - 1)
        let goal = Int((Double(left) * 2 / Double(days)).rounded(.up))
        return min(250, max(20, goal))
    }

    /// Chance to pass on the exam day if the learner keeps the recent pace.
    static func forecast(progress: ProgressStore, category: LicenseCategory, daysLeft: Int) -> Double {
        let pool = DataStore.shared.questions(for: category)
        let now = Readiness.passChance(progress: progress, category: category)
        guard daysLeft > 0, !pool.isEmpty else { return now }
        let unlearned = max(0, pool.count - progress.learnedCount(in: pool))
        // About half of the questions answered in a day end up learned.
        let gained = min(Double(unlearned), progress.recentPace() * 0.5 * Double(daysLeft))
        guard gained > 0 else { return now }
        let boost = gained / Double(pool.count) * 0.45
        return Readiness.passChance(progress: progress, category: category, masteryBoost: boost)
    }
}

/// Daily reminder (local notification, nothing leaves the device).
enum Reminders {
    static let enabledKey = "reminders.on"
    static let hourKey = "reminders.hour"
    static let minuteKey = "reminders.minute"
    private static let id = "daily-study"

    static func requestAndSchedule(hour: Int, minute: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return false }
        schedule(hour: hour, minute: minute)
        return true
    }

    static func schedule(hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = "Час для ПДР"
        content.body = "15 хвилин сьогодні — і ви на крок ближче до іспиту. Вас чекає щоденний виклик і повторення."
        content.sound = .default
        var when = DateComponents()
        when.hour = hour
        when.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

/// Exam date, countdown, today's goal and (Premium) the personal plan with reminders.
struct PlanView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(ProgressStore.self) private var progress
    @AppStorage(Reminders.enabledKey) private var remindersOn = false
    @AppStorage(Reminders.hourKey) private var hour = 19
    @AppStorage(Reminders.minuteKey) private var minute = 0
    @State private var deniedAlert = false

    private var pool: [Question] { DataStore.shared.questions(for: app.category) }
    private var openPool: [Question] { pool.filter { Access.isOpen($0, premium: store.isPremium) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                dateCard
                todayCard
                if store.isPremium {
                    tasksCard
                    forecastCard
                    reminderCard
                } else {
                    LockedCard(title: "Персональний план",
                               text: "Що повторити сьогодні, прогноз на дату іспиту й щоденні нагадування — у Преміум.") {
                        app.showPaywall(.lockedFeature)
                    }
                }
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("План до іспиту")
        .alert("Сповіщення вимкнені", isPresented: $deniedAlert) {
            Button("Налаштування") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Скасувати", role: .cancel) {}
        } message: {
            Text("Щоб отримувати нагадування, дозвольте сповіщення для ПДР Тест у Налаштуваннях.")
        }
    }

    private var dateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if let days = app.daysToExam, days >= 0 {
                    Text(days == 0 ? "Іспит сьогодні" : "\(days)")
                        .font(.system(size: days == 0 ? 30 : 52, weight: .heavy).monospacedDigit())
                        .foregroundStyle(Palette.brand)
                        .contentTransition(.numericText())
                    if days > 0 {
                        Text("\(Plural.days(days)) до іспиту").font(.title3.weight(.semibold))
                    }
                } else {
                    Text("Коли іспит?").font(.title2.weight(.bold))
                }
            }
            DatePicker(selection: Binding(get: { app.examDate ?? .now.addingTimeInterval(14 * 86_400) },
                                          set: { app.examDate = $0 }),
                       in: Date.now..., displayedComponents: .date) {
                Label("Дата іспиту", systemImage: "calendar")
            }
            if app.examDate == nil {
                Text("Вкажіть дату — і застосунок порахує, скільки питань проходити щодня.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private var todayCard: some View {
        let goal = StudyPlan.dailyGoal(progress: progress, pool: openPool, daysLeft: app.daysToExam)
        let done = progress.answeredToday()
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Сьогодні").font(.headline)
                Spacer()
                Text("\(min(done, goal)) / \(goal)").font(.headline.monospacedDigit())
                    .foregroundStyle(done >= goal ? Palette.green : Palette.brand)
            }
            ProgressBar(value: Double(done) / Double(max(1, goal)), color: done >= goal ? Palette.green : Palette.brand)
            Text(done >= goal ? "Денну норму виконано. Чудово!" :
                    "Ще \(goal - done) \(Plural.questions(goal - done)), щоб іти за планом.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var weakest: ExamSection? {
        DataStore.shared.sections(for: app.category)
            .compactMap { section -> (ExamSection, Double)? in
                let qs = DataStore.shared.questionsBySection[section.id] ?? []
                guard let acc = progress.accuracy(in: qs) else { return nil }
                return (section, acc)
            }
            .min { $0.1 < $1.1 }?.0
    }

    private var tasksCard: some View {
        let due = progress.due(in: pool)
        let unseen = pool.filter { progress.stat($0.id) == nil }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Що зробити сьогодні").font(.headline)
            planRow(done: progress.dailyDoneToday, symbol: "calendar.badge.checkmark", title: "Щоденний виклик",
                    detail: progress.dailyDoneToday ? "Пройдено" : "10 питань дня") {
                startDaily()
            }
            planRow(done: due.isEmpty, symbol: "brain.head.profile", title: "Повторення",
                    detail: due.isEmpty ? "На сьогодні все" : "\(due.count) \(Plural.questions(due.count)) чекають") {
                app.session = SessionRequest(kind: .review, title: "Повторення", questionIds: due.prefix(50).map(\.id))
            }
            if let weak = weakest {
                planRow(done: false, symbol: "target", title: "Слабка тема", detail: weak.name) {
                    let ids = (DataStore.shared.questionsBySection[weak.id] ?? []).map(\.id)
                    app.session = SessionRequest(kind: .theme(weak.id), title: weak.name, questionIds: ids)
                }
            }
            if !unseen.isEmpty {
                planRow(done: false, symbol: "sparkles", title: "Нові питання", detail: "\(min(20, unseen.count)) ще не бачених") {
                    app.session = SessionRequest(kind: .custom("new"), title: "Нові питання",
                                                 questionIds: unseen.shuffled().prefix(20).map(\.id))
                }
            }
            planRow(done: false, symbol: "stopwatch", title: "Пробний іспит", detail: "Перевірте себе в умовах іспиту") {
                app.examRunning = true
            }
        }
        .card()
    }

    private func planRow(done: Bool, symbol: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : symbol)
                    .font(.title3)
                    .foregroundStyle(done ? Palette.green : Palette.brand)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(detail).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var forecastCard: some View {
        let now = Readiness.passChance(progress: progress, category: app.category)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Прогноз").font(.headline)
            HStack {
                StatPill(value: "\(Int((now * 100).rounded()))%", label: "шанс зараз")
                if let days = app.daysToExam, days > 0 {
                    let then = StudyPlan.forecast(progress: progress, category: app.category, daysLeft: days)
                    StatPill(value: "\(Int((then * 100).rounded()))%", label: "у день іспиту",
                             color: then >= 0.8 ? Palette.green : then >= 0.5 ? Palette.orange : Palette.red)
                }
            }
            Text(app.daysToExam == nil ? "Вкажіть дату іспиту, щоб побачити прогноз на цей день."
                 : "Прогноз враховує, скільки питань ви проходили за останній тиждень. Що більше практики, то вищий шанс.")
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(get: { remindersOn }, set: { setReminders($0) })) {
                Label("Щоденне нагадування", systemImage: "bell.badge.fill")
            }
            if remindersOn {
                DatePicker("Час", selection: Binding(get: {
                    Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
                }, set: { date in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                    hour = c.hour ?? 19
                    minute = c.minute ?? 0
                    Reminders.schedule(hour: hour, minute: minute)
                }), displayedComponents: .hourAndMinute)
            }
        }
        .card()
    }

    private func setReminders(_ on: Bool) {
        if on {
            Task {
                let ok = await Reminders.requestAndSchedule(hour: hour, minute: minute)
                remindersOn = ok
                if !ok { deniedAlert = true }
            }
        } else {
            remindersOn = false
            Reminders.cancel()
        }
    }

    private func startDaily() {
        app.session = SessionRequest(kind: .daily, title: "Виклик дня",
                                     questionIds: progress.dailyQuestionIds(pool: openPool))
    }
}
