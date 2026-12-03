import SwiftUI

/// "Guess the sign": a sign picture, four names, a few seconds per card.
struct SignsTrainerView: View {
    enum Speed: Int, CaseIterable, Identifiable {
        case calm = 0, fast = 5, blitz = 3
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .calm: return "Без таймера"
            case .fast: return "5 секунд"
            case .blitz: return "3 секунди"
            }
        }
    }

    private struct Card: Identifiable {
        let sign: RoadSign
        let options: [RoadSign]
        var id: String { sign.n }
    }

    @AppStorage("signsTrainer.best") private var best = 0
    @State private var speed: Speed = .fast
    @State private var groupIds: Set<String> = ["1", "2", "3", "4", "5"]
    @State private var cards: [Card] = []
    @State private var index = 0
    @State private var picked: String?
    @State private var score = 0
    @State private var missed: [RoadSign] = []
    @State private var cardStart = Date()
    @State private var now = Date()
    @State private var finished = false
    /// Changes with every new round, so the card timer restarts even when the index stays 0.
    @State private var round = 0

    private static let roundSize = 20
    private let groups = DataStore.shared.signs.groups.filter { $0.id != "7" }

    var body: some View {
        Group {
            if cards.isEmpty {
                setup
            } else if finished {
                summary
            } else {
                cardView
            }
        }
        .background(Palette.background)
        .navigationTitle("Тренажер знаків")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(round)-\(index)") {
            guard !cards.isEmpty, !finished, speed != .calm else { return }
            while !Task.isCancelled && picked == nil {
                try? await Task.sleep(for: .milliseconds(100))
                now = Date()
                if remaining <= 0 && picked == nil { choose(nil) }
            }
        }
    }

    // MARK: Setup

    private var setup: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "bolt.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Palette.orange)
                    .symbolEffect(.pulse)
                Text("Упізнайте знак за кілька секунд").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text("\(Self.roundSize) карток. На кожній — знак і чотири назви. Що швидше впізнаєте, то впевненіше почуватиметеся на дорозі й на іспиті.")
                    .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Швидкість").font(.headline)
                    Picker("Швидкість", selection: $speed) {
                        ForEach(Speed.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text("Групи знаків").font(.headline).padding(.top, 6)
                    ForEach(groups) { group in
                        Toggle(isOn: Binding(get: { groupIds.contains(group.id) },
                                             set: { on in if on { groupIds.insert(group.id) } else if groupIds.count > 1 { groupIds.remove(group.id) } })) {
                            Text(group.name).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .card()
                if best > 0 {
                    Text("Ваш рекорд: \(best) з \(Self.roundSize)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                }
                Button("Почати") { start() }.buttonStyle(PrimaryButtonStyle())
            }
            .padding()
        }
    }

    private func start() {
        let pool = groups.filter { groupIds.contains($0.id) }.flatMap(\.signs)
            .filter { DataStore.shared.signImage($0.n) != nil }
        guard pool.count >= 4 else { return }
        cards = pool.shuffled().prefix(Self.roundSize).map { sign in
            let sameGroup = pool.filter { $0.n != sign.n && $0.n.split(separator: ".").first == sign.n.split(separator: ".").first }
            var wrong = Array(sameGroup.shuffled().prefix(3))
            if wrong.count < 3 { wrong += pool.filter { $0.n != sign.n && !wrong.contains($0) }.shuffled().prefix(3 - wrong.count) }
            return Card(sign: sign, options: (wrong + [sign]).shuffled())
        }
        index = 0
        round += 1
        score = 0
        missed = []
        picked = nil
        finished = false
        cardStart = Date()
        now = Date()
        AppAnalytics.log("signs_trainer_start", ["speed": speed.rawValue])
    }

    // MARK: Card

    private var remaining: Double {
        max(0, Double(speed.rawValue) - now.timeIntervalSince(cardStart))
    }

    private var cardView: some View {
        let card = cards[index]
        return VStack(spacing: 16) {
            HStack {
                Text("\(index + 1) / \(cards.count)").font(.subheadline.weight(.semibold).monospacedDigit())
                Spacer()
                Label("\(score)", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Palette.green)
            }
            if speed != .calm {
                ProgressBar(value: remaining / Double(speed.rawValue),
                            color: remaining < 1.2 ? Palette.red : Palette.orange, height: 6)
                    .animation(.linear(duration: 0.1), value: remaining)
            }
            SignImageView(number: card.sign.n, size: 170)
                .padding(.vertical, 6)
                .id(card.id)
                .transition(.scale.combined(with: .opacity))
            VStack(spacing: 10) {
                ForEach(card.options) { option in
                    Button { choose(option.n) } label: {
                        Text(option.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .padding(.horizontal, 12)
                            .background(background(for: option, card: card), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(picked != nil)
                }
            }
            if picked != nil {
                Text("Знак \(card.sign.number)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
    }

    private func background(for option: RoadSign, card: Card) -> Color {
        guard let picked else { return Palette.card }
        if option.n == card.sign.n { return Palette.green.opacity(0.25) }
        if option.n == picked { return Palette.red.opacity(0.2) }
        return Palette.card
    }

    private func choose(_ number: String?) {
        guard picked == nil, !finished else { return }
        let card = cards[index]
        let right = number == card.sign.n
        withAnimation(.easeOut(duration: 0.2)) { picked = number ?? "timeout" }
        if right {
            score += 1
            Haptics.success()
        } else {
            missed.append(card.sign)
            Haptics.error()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (right ? 0.6 : 1.4)) {
            guard !finished else { return }
            if index + 1 < cards.count {
                cardStart = Date()
                now = Date()
                withAnimation(.spring(response: 0.35)) {
                    index += 1
                    picked = nil
                }
            } else {
                best = max(best, score)
                withAnimation(.spring) { finished = true }
                AppAnalytics.log("signs_trainer_finish", ["score": score])
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        ScrollView {
            VStack(spacing: 18) {
                ZStack {
                    ProgressRing(value: Double(score) / Double(max(1, cards.count)), lineWidth: 14, color: Palette.orange)
                        .frame(width: 140, height: 140)
                    Text("\(score)/\(cards.count)").font(.title.weight(.bold).monospacedDigit())
                }
                .padding(.top, 20)
                Text(score == cards.count ? "Ідеально!" : score >= cards.count * 3 / 4 ? "Дуже добре!" : "Є над чим попрацювати")
                    .font(.title2.weight(.bold))
                if !missed.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Варто запам'ятати").font(.headline)
                        ForEach(missed) { sign in
                            HStack(spacing: 12) {
                                SignImageView(number: sign.n, size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sign.number).font(.caption.weight(.bold)).foregroundStyle(Palette.brand)
                                    Text(sign.name).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .card()
                }
                Button("Ще раунд") { start() }.buttonStyle(PrimaryButtonStyle())
                Button("Змінити налаштування") { cards = [] }.buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
    }
}
