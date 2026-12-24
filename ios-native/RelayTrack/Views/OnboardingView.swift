import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var page = 0
    @State private var pulse = false

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            // Subtle ambient orange radial glow
            RadialGradient(
                colors: [Theme.accent.opacity(0.28), Theme.background.opacity(0)],
                center: .top,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 24) {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "shippingbox.fill")
                            .font(.headline)
                            .foregroundStyle(Theme.accent)
                        Text("RelayTrack")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    Spacer()
                    LanguageTogglePill()
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                Spacer()

                // Animated hero badge
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.16))
                        .frame(width: 170, height: 170)
                        .scaleEffect(pulse ? 1.07 : 0.94)

                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .fill(Theme.heroGradient)
                        .frame(width: 112, height: 112)
                        .shadow(color: Theme.accent.opacity(0.45), radius: 28, y: 12)
                        .overlay {
                            Image(systemName: page == 0 ? "shippingbox.fill" : "map.fill")
                                .font(.system(size: 46, weight: .semibold))
                                .foregroundStyle(.white)
                                .contentTransition(.symbolEffect(.replace))
                        }
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }

                TabView(selection: $page) {
                    onboardingSlide(
                        badge: l10n.onboardingTagline,
                        title: l10n.onboardingTitle1,
                        subtitle: l10n.onboardingBody1
                    )
                    .tag(0)

                    onboardingSlide(
                        badge: "iOS 26 • SwiftUI",
                        title: l10n.onboardingTitle2,
                        subtitle: l10n.onboardingBody2
                    )
                    .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .frame(height: 220)

                Spacer()

                Button {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                        settings.hasCompletedOnboarding = true
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text(l10n.onboardingCTA)
                            .font(.headline.weight(.semibold))
                        Image(systemName: "arrow.right")
                            .font(.headline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .glassPrimaryButton()
                .controlSize(.large)
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private func onboardingSlide(badge: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 14) {
            Text(badge.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .liquidGlassCapsule()

            Text(title)
                .font(.title.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }
}
