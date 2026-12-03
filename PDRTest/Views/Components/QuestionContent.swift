import SwiftUI

/// A question with its pictures and answer options. Used by practice and exam.
struct QuestionContent: View {
    let question: Question
    let selected: Int?
    /// Show which answer is right after the learner picked one.
    let reveal: Bool
    /// The choice can still be changed (exam screen with a confirm button).
    var allowsChange = false
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let section = DataStore.shared.sectionsById[question.sectionId] {
                Text("\(section.name) · № \(question.number)")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(question.images, id: \.self) { QuestionImageView(name: $0) }
            Text(question.text)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                ForEach(question.options.indices, id: \.self) { index in
                    OptionRow(index: index, text: question.options[index], state: state(for: index)) {
                        onSelect(index)
                    }
                    .disabled(selected != nil && !allowsChange)
                }
            }
        }
    }

    private func state(for index: Int) -> OptionRow.State {
        guard let selected else { return .idle }
        guard reveal else { return index == selected ? .chosen : .idle }
        if index == question.correctIndex { return index == selected ? .correct : .missed }
        if index == selected { return .wrong }
        return .dimmed
    }
}

struct OptionRow: View {
    enum State { case idle, chosen, correct, wrong, missed, dimmed }

    let index: Int
    let text: String
    let state: State
    let action: () -> Void
    @SwiftUI.State private var shake: CGFloat = 0

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(badgeColor)
                    if let symbol {
                        Image(systemName: symbol).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    } else {
                        Text("\(index + 1)").font(.subheadline.weight(.bold)).foregroundStyle(badgeText)
                    }
                }
                .frame(width: 30, height: 30)
                Text(text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(14)
            .background(background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(border, lineWidth: 2))
            .opacity(state == .dimmed ? 0.55 : 1)
            .modifier(ShakeEffect(amount: shake))
        }
        .buttonStyle(PressableStyle())
        .onChange(of: state) { _, new in
            if new == .wrong { withAnimation(.linear(duration: 0.4)) { shake += 1 } }
        }
        .accessibilityLabel("Відповідь \(index + 1). \(text)")
        .accessibilityValue(accessibilityValue)
    }

    private var symbol: String? {
        switch state {
        case .correct, .missed: return "checkmark"
        case .wrong: return "xmark"
        default: return nil
        }
    }

    private var badgeColor: Color {
        switch state {
        case .correct, .missed: return Palette.green
        case .wrong: return Palette.red
        case .chosen: return Palette.brand
        default: return Palette.brand.opacity(0.12)
        }
    }

    private var badgeText: Color { state == .chosen ? .white : Palette.brand }

    private var background: Color {
        switch state {
        case .correct: return Palette.green.opacity(0.14)
        case .wrong: return Palette.red.opacity(0.12)
        case .chosen: return Palette.brand.opacity(0.1)
        default: return Palette.card
        }
    }

    private var border: Color {
        switch state {
        case .correct, .missed: return Palette.green
        case .wrong: return Palette.red
        case .chosen: return Palette.brand
        default: return .clear
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .correct: return "Правильно"
        case .wrong: return "Неправильно"
        case .missed: return "Правильна відповідь"
        case .chosen: return "Обрано"
        default: return ""
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(amount * .pi * 4), y: 0))
    }
}

/// “What the Rules say”: the ПДР point linked to the question (Premium).
struct ExplanationCard: View {
    let question: Question
    @State private var openPoint: RulePoint?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Правильна відповідь", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.green)
            Text("\(question.correctIndex + 1). \(question.options[question.correctIndex])")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            if let point = linkedPoint {
                Divider()
                Label("Що каже ПДР, пункт \(point.n)", systemImage: "book.closed.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.brand)
                ForEach(Array(point.b.prefix(3).enumerated()), id: \.offset) { _, block in
                    RuleText(text: (block.t == "li" ? "• " : "") + block.x, font: .callout)
                }
                let signs = point.b.prefix(3).flatMap { $0.s ?? [] }
                if !signs.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(Set(signs)).sorted(), id: \.self) { SignImageView(number: $0, size: 48) }
                        }
                    }
                }
                Button("Відкрити пункт \(point.n) повністю") { openPoint = point }
                    .font(.subheadline.weight(.semibold))
            } else if let section = ruleSection {
                Divider()
                Label("Тема в ПДР: розділ \(section.n) «\(section.title)»", systemImage: "book.closed.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.brand)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
        .sheet(item: $openPoint) { point in
            NavigationStack { RulePointView(point: point) }
        }
    }

    private var linkedPoint: RulePoint? {
        question.rulePoint.flatMap { DataStore.shared.pointsById[$0] }
    }

    private var ruleSection: RuleSection? {
        question.major <= 34 ? DataStore.shared.ruleSection(number: question.major) : nil
    }
}
