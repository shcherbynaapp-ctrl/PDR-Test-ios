import SwiftUI
import WidgetKit

struct PDREntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct PDRProvider: TimelineProvider {
    func placeholder(in context: Context) -> PDREntry {
        PDREntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (PDREntry) -> Void) {
        completion(PDREntry(date: .now, snapshot: context.isPreview ? .sample : (WidgetSnapshot.load() ?? .sample)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PDREntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        // One entry now and one at each of the next midnights: a new question every day.
        var entries = [PDREntry(date: .now, snapshot: snapshot)]
        for offset in 1...6 {
            if let day = cal.date(byAdding: .day, value: offset, to: today) {
                entries.append(PDREntry(date: day, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private let brand = Color(red: 0.18, green: 0.42, blue: 1.0)
private let flame = Color(red: 1.0, green: 0.55, blue: 0.1)
private let dailyURL = URL(string: "pdrtest://daily")!

// MARK: - Question of the day

struct QuestionWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PDREntry

    var body: some View {
        let q = entry.snapshot?.question(on: entry.date)
        Group {
            switch family {
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Label("Питання дня", systemImage: "questionmark.circle.fill")
                        .font(.caption2.weight(.bold))
                    Text(q?.text ?? "Відкрийте застосунок, щоб отримати питання дня")
                        .font(.caption)
                        .lineLimit(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Питання дня", systemImage: "questionmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(brand)
                        Spacer()
                        if let streak = entry.snapshot?.streak(on: entry.date), streak > 0 {
                            Label("\(streak)", systemImage: "flame.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(flame)
                        }
                    }
                    Text(q?.text ?? "Відкрийте застосунок, щоб отримати питання дня")
                        .font(family == .systemLarge ? .headline : .subheadline.weight(.semibold))
                        .lineLimit(family == .systemLarge ? 6 : 4)
                        .minimumScaleFactor(0.85)
                    if family == .systemLarge, let q {
                        ForEach(Array(q.options.prefix(4).enumerated()), id: \.offset) { index, option in
                            HStack(alignment: .top, spacing: 6) {
                                Text("\(index + 1)").font(.caption.weight(.bold)).foregroundStyle(brand)
                                Text(option).font(.caption).lineLimit(2)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Text(entry.snapshot?.doneToday(on: entry.date) == true ? "Виклик дня пройдено ✓" : "Торкніться, щоб відповісти")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(dailyURL)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct QuestionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuestionOfDay", provider: PDRProvider()) { entry in
            QuestionWidgetView(entry: entry)
        }
        .configurationDisplayName("Питання дня")
        .description("Нове питання з бази ГСЦ щодня.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

// MARK: - Streak and countdown

struct StreakWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PDREntry

    var body: some View {
        let streak = entry.snapshot?.streak(on: entry.date) ?? 0
        let days = entry.snapshot?.daysToExam(from: entry.date)
        let done = entry.snapshot?.doneToday(on: entry.date) ?? false
        Group {
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Image(systemName: "flame.fill").font(.caption)
                        Text("\(streak)").font(.title3.weight(.bold).monospacedDigit())
                    }
                }
            case .accessoryInline:
                if let days {
                    Text("🔥 \(streak) · до іспиту \(days) дн.")
                } else {
                    Text("🔥 Серія: \(streak) дн.")
                }
            default:
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.title)
                        .foregroundStyle(done ? flame : flame.opacity(0.5))
                    Text("\(streak)")
                        .font(.system(size: 36, weight: .heavy).monospacedDigit())
                    Text(streak == 1 ? "день поспіль" : "днів поспіль")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    if let days {
                        Text(days == 0 ? "Іспит сьогодні!" : "До іспиту: \(days) дн.")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(brand)
                    } else {
                        Text(done ? "Сьогодні ✓" : "Час для виклику дня")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(brand)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(dailyURL)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Streak", provider: PDRProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Серія і відлік")
        .description("Скільки днів поспіль ви тренуєтеся і скільки лишилося до іспиту.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}

@main
struct PDRTestWidgets: WidgetBundle {
    var body: some Widget {
        QuestionWidget()
        StreakWidget()
    }
}
