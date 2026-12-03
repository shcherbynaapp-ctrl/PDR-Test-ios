import SwiftUI

/// All road signs with pictures and descriptions from section 33, free.
struct SignsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var search = ""
    @State private var showTrainer = false
    @State private var selected: RoadSign?
    private let groups = DataStore.shared.signs.groups

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24, pinnedViews: []) {
                    ForEach(filteredGroups) { group in
                        VStack(alignment: .leading, spacing: 12) {
                            Text("\(group.id). \(group.name)")
                                .font(.title3.weight(.bold))
                                .fixedSize(horizontal: false, vertical: true)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                                ForEach(group.signs) { sign in
                                    Button { selected = sign } label: { SignCell(sign: sign) }
                                        .buttonStyle(PressableStyle())
                                }
                            }
                        }
                    }
                    if filteredGroups.isEmpty {
                        EmptyStateView(symbol: "magnifyingglass", title: "Нічого не знайдено", text: "Спробуйте номер знака, наприклад 2.1, або слово з назви.")
                    }
                    Text("Зображення знаків: Wikimedia Commons, суспільне надбання. Описи — розділ 33 ПДР.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
            }
            .background(Palette.background)
            .navigationTitle("Дорожні знаки")
            .searchable(text: $search, prompt: "Номер або назва знака")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if store.isPremium { showTrainer = true } else { app.showPaywall(.lockedFeature) }
                    } label: {
                        Label("Тренажер", systemImage: "bolt.circle")
                    }
                }
            }
            .navigationDestination(isPresented: $showTrainer) { SignsTrainerView() }
            .sheet(item: $selected) { SignDetailView(sign: $0) }
        }
    }

    private var filteredGroups: [SignGroup] {
        let q = search.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return groups }
        return groups.compactMap { group in
            let signs = group.signs.filter { $0.n.hasPrefix(q) || $0.name.lowercased().contains(q) }
            return signs.isEmpty ? nil : SignGroup(id: group.id, name: group.name, signs: signs)
        }
    }
}

struct SignCell: View {
    let sign: RoadSign

    var body: some View {
        VStack(spacing: 8) {
            SignImageView(number: sign.n, size: 64)
            Text(sign.number)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(Palette.brand)
            Text(sign.name)
                .font(.caption2)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .top)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct SignDetailView: View {
    let sign: RoadSign
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    SignImageView(number: sign.n, size: 170)
                        .padding(.top, 10)
                    VStack(spacing: 6) {
                        Text("Знак \(sign.number)").font(.headline).foregroundStyle(Palette.brand)
                        Text(sign.name)
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !sign.d.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(sign.d.enumerated()), id: \.offset) { _, text in
                                RuleText(text: text, font: .callout)
                            }
                            if !sign.p.isEmpty {
                                Text("ПДР, пункт \(sign.p)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .card()
                    }
                }
                .padding()
            }
            .background(Palette.background)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
