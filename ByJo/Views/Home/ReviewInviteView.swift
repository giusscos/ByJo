//
//  ReviewInviteView.swift
//  ByJo
//

import SwiftUI

/// A note from the maker with the way to the App Store review page, opened from What's New.
///
/// Only true things go here. Reviews may be quoted once real ones exist on the App Store,
/// word for word; made-up ones mislead people and are against the App Store rules and the law.
struct ReviewInviteView: View {
    static let reviewURL = URL(string: "https://apps.apple.com/app/id6738330716?action=write-review")!

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("lastReviewRequestedVersion") private var lastReviewRequestedVersion: String = ""
    @State private var litStars = 0
    @State private var contentHeight: CGFloat = 480

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                stars

                VStack(spacing: 12) {
                    Text("Help others find ByJo")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)

                    Text("Hi, I'm Giuseppe. I design and build ByJo on my own, with no ads and no tracking. Small apps are hard to find on the App Store, and an honest review helps people decide.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    Button(action: writeReview) {
                        Text("Write a Review")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)

                    Button("Not Now") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, 40)
            .padding(.bottom, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
        // Solid: through the glass, the green button behind the sheet hid "Not Now".
        .presentationBackground(Color(.systemBackground))
        .task(lightStars)
    }

    private var stars: some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { index in
                let isLit = index < litStars
                Image(systemName: isLit ? "star.fill" : "star")
                    .foregroundStyle(isLit ? AnyShapeStyle(.yellow) : AnyShapeStyle(.tertiary))
                    .scaleEffect(isLit ? 1 : 0.85)
            }
        }
        .font(.largeTitle)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    @Sendable private func lightStars() async {
        guard !reduceMotion else { litStars = 5; return }
        try? await Task.sleep(for: .seconds(0.4))
        for count in 1...5 {
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) { litStars = count }
            try? await Task.sleep(for: .seconds(0.12))
        }
    }

    private func writeReview() {
        // Someone who went to write one shouldn't get the system's prompt for this version too.
        lastReviewRequestedVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        openURL(Self.reviewURL)
        dismiss()
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) { ReviewInviteView() }
}
