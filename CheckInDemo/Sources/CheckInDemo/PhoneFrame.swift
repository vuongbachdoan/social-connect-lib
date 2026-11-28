import SwiftUI

/// Wraps content in an iPhone-shaped frame with a mock status bar, so a screenshot reads as an
/// actual mobile app screen rather than a generic desktop window — this is a demo app, not the
/// real (iOS-only) host app, but the suggestions inside are real `SuggestionEngine` output.
struct PhoneFrame<Content: View>: View {
    @ViewBuilder let content: Content

    private let width: CGFloat = 320
    private let height: CGFloat = 692
    private let cornerRadius: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius + 10, style: .continuous)
                .fill(Color.black)
                .frame(width: width + 20, height: height + 20)
                .shadow(color: .black.opacity(0.35), radius: 30, y: 20)
            VStack(spacing: 0) {
                statusBar
                content
            }
            .frame(width: width, height: height)
            .background(Theme.background)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            Capsule()
                .fill(Color.black)
                .frame(width: 100, height: 28)
                .offset(y: -height / 2 + 24)
        }
        .frame(width: width + 20, height: height + 20)
    }

    private var statusBar: some View {
        HStack {
            Text("9:41").font(.system(size: 15, weight: .semibold))
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100")
            }.font(.system(size: 13))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 28)
        .padding(.top, 18)
        .padding(.bottom, 6)
    }
}
