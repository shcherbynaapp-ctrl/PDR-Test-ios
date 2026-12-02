import StoreKit
import SwiftUI

/// “Do you like the app?” Yes → the system rating dialog, No → feedback page.
struct ReviewPromptView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @State private var answeredNo = false

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: answeredNo ? "envelope.open.fill" : "heart.fill")
                .font(.system(size: 46))
                .foregroundStyle(answeredNo ? Palette.brand : Palette.red)
                .symbolEffect(.bounce, value: answeredNo)
                .padding(.top, 24)
            Text(answeredNo ? "Підкажіть, що покращити" : "Подобається ПДР Тест?")
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
            Text(answeredNo ? "Напишіть нам: ми читаємо кожен відгук і швидко виправляємо помилки."
                            : "Ваша оцінка допомагає іншим знайти застосунок і скласти іспит.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if answeredNo {
                Button("Написати відгук") {
                    openURL(Links.support)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Не зараз") { dismiss() }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Так, подобається!") {
                    AppAnalytics.log("review_yes")
                    ReviewPolicy.finished()
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { requestReview() }
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Не дуже") {
                    AppAnalytics.log("review_no")
                    ReviewPolicy.finished()
                    withAnimation(.spring) { answeredNo = true }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(24)
        .presentationDetents([.medium])
        .onAppear { ReviewPolicy.asked() }
    }
}
