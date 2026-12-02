import SwiftUI

/// Animated circular progress.
struct ProgressRing: View {
    var value: Double
    var lineWidth: CGFloat = 12
    var color: Color = Palette.brand
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .onAppear { withAnimation(.spring(response: 1.0, dampingFraction: 0.85).delay(0.1)) { shown = value } }
        .onChange(of: value) { _, new in withAnimation(.spring(response: 0.8)) { shown = new } }
    }
}

/// Thin horizontal progress bar.
struct ProgressBar: View {
    var value: Double
    var color: Color = Palette.brand
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.15))
                Capsule().fill(color).frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.5), value: value)
    }
}

struct PremiumBadge: View {
    var small = false
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "crown.fill")
            if !small { Text("PRO") }
        }
        .font(.caption2.weight(.heavy))
        .foregroundStyle(.white)
        .padding(.horizontal, small ? 5 : 7)
        .padding(.vertical, 3)
        .background(Palette.premiumGradient, in: Capsule())
        .accessibilityLabel("Premium")
    }
}

/// Square tile on the home screen.
struct FeatureTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let color: Color
    var locked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 42, height: 42)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer(minLength: 4)
                if locked { PremiumBadge(small: true) }
            }
            Spacer(minLength: 0)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .leading)
        .card(padding: 14)
    }
}

struct StatPill: View {
    let value: String
    let label: String
    var color: Color = .primary

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Shown instead of a Premium feature in the free version.
struct LockedCard: View {
    let title: String
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "lock.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Palette.premiumGradient, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .card()
        }
        .buttonStyle(PressableStyle())
    }
}

/// Picture of a question; tap to view full screen with zoom.
struct QuestionImageView: View {
    let name: String
    @State private var zoomed = false

    var body: some View {
        if let image = DataStore.shared.questionImage(name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(7)
                        .background(.black.opacity(0.45), in: Circle())
                        .padding(8)
                }
                .onTapGesture { zoomed = true }
                .fullScreenCover(isPresented: $zoomed) { ZoomImageView(image: image) }
                .accessibilityLabel("Ілюстрація до питання")
        }
    }
}

struct ZoomImageView: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(
                    MagnifyGesture()
                        .onChanged { scale = max(1, min(5, lastScale * $0.magnification)) }
                        .onEnded { _ in lastScale = scale; if scale == 1 { offset = .zero; lastOffset = .zero } }
                        .simultaneously(with: DragGesture()
                            .onChanged { v in
                                guard scale > 1 else { return }
                                offset = CGSize(width: lastOffset.width + v.translation.width,
                                                height: lastOffset.height + v.translation.height)
                            }
                            .onEnded { _ in lastOffset = offset })
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring) {
                        if scale > 1 { scale = 1; offset = .zero } else { scale = 2.5 }
                        lastScale = scale
                        lastOffset = offset
                    }
                }
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.2), in: Circle())
            }
            .padding()
            .accessibilityLabel("Закрити")
        }
    }
}

struct SignImageView: View {
    let number: String
    var size: CGFloat = 64

    var body: some View {
        Group {
            if let image = DataStore.shared.signImage(number) {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "questionmark.square.dashed").resizable().scaledToFit().foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
    }
}

/// ПДР text with **bold** markdown.
struct RuleText: View {
    let text: String
    var font: Font = .body

    var body: some View {
        Text(Self.attributed(text))
            .font(font)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    static func attributed(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text.replacingOccurrences(of: "**", with: ""))
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.brand)
                .symbolEffect(.bounce, value: title)
            Text(title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
            Text(text).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
