import SwiftUI

/// Full text of the Rules of the Road, free for everyone.
struct RulesView: View {
    @State private var search = ""
    private let book = DataStore.shared.rules

    var body: some View {
        NavigationStack {
            List {
                if search.count >= 2 {
                    let found = results
                    if found.isEmpty { Text("Нічого не знайдено").foregroundStyle(.secondary) }
                    ForEach(found) { point in
                        NavigationLink(value: point) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Пункт \(point.n)").font(.subheadline.weight(.semibold))
                                Text(point.plainText).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                            }
                        }
                    }
                } else {
                    Section {
                        ForEach(book.sections) { section in
                            NavigationLink(value: section) {
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(section.n)")
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                        .foregroundStyle(Palette.brand)
                                        .frame(width: 30, alignment: .leading)
                                    Text(section.title).font(.body).fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    } footer: {
                        Text("\(book.source). \(book.edition.isEmpty ? "" : "Редакція \(book.edition).") Офіційний текст — на zakon.rada.gov.ua.")
                    }
                }
            }
            .navigationTitle("ПДР України")
            .searchable(text: $search, prompt: "Пошук у Правилах")
            .navigationDestination(for: RuleSection.self) { RuleSectionView(section: $0) }
            .navigationDestination(for: RulePoint.self) { RulePointView(point: $0) }
        }
    }

    private var results: [RulePoint] {
        let words = search.lowercased().split(separator: " ").map(String.init)
        return book.sections.flatMap(\.points).filter { point in
            let text = point.plainText.lowercased()
            return words.allSatisfy { text.contains($0) }
        }.prefix(80).map { $0 }
    }
}

struct RuleSectionView: View {
    let section: RuleSection

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                Text("\(section.n). \(section.title)")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(section.points) { point in
                    RulePointBody(point: point)
                }
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Розділ \(section.n)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RulePointView: View {
    let point: RulePoint

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let section = DataStore.shared.sectionOfPoint[point.n] {
                    Text("Розділ \(section.n). \(section.title)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                RulePointBody(point: point)
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Пункт \(point.n)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RulePointBody: View {
    let point: RulePoint
    @State private var openSign: RoadSign?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(point.n)
                .font(.headline.monospacedDigit())
                .foregroundStyle(Palette.brand)
            ForEach(Array(point.b.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .card()
        .sheet(item: $openSign) { SignDetailView(sign: $0) }
    }

    @ViewBuilder
    private func blockView(_ block: RuleBlock) -> some View {
        switch block.t {
        case "li":
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(block.l.map { $0 } ?? "•").font(.body.weight(.semibold)).foregroundStyle(.secondary)
                RuleText(text: block.x)
            }
        case "table":
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(block.x.split(separator: "\n").enumerated()), id: \.offset) { _, row in
                    let cells = row.components(separatedBy: " | ")
                    HStack(alignment: .top, spacing: 10) {
                        RuleText(text: cells.first ?? "", font: .callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if cells.count > 1 {
                            RuleText(text: cells.dropFirst().joined(separator: " · "), font: .callout.weight(.semibold))
                        }
                    }
                    Divider()
                }
            }
        default:
            if let label = block.l {
                RuleText(text: "**\(label)** " + block.x)
            } else {
                RuleText(text: block.x)
            }
        }
        if let signs = block.s, !signs.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(signs, id: \.self) { number in
                        if let sign = DataStore.shared.signsById[number] {
                            Button { openSign = sign } label: {
                                VStack(spacing: 4) {
                                    SignImageView(number: number, size: 52)
                                    Text(sign.number).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                }
            }
        }
    }
}
