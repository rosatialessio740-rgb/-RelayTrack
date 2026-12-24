import SwiftUI

/// Applies authentic Apple iOS 26 Liquid Glass (`.glassEffect`) with automatic Reduce Transparency
/// support and a clean ultraThinMaterial fallback on iOS 18–25.
struct LiquidGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    let interactive: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Theme.surfaceElevated, in: shape)
                .overlay(shape.stroke(Theme.border, lineWidth: 1))
        } else if #available(iOS 26.0, *) {
            content.glassEffect(resolvedGlass, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.24), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                )
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var g = Glass.regular
        if let tint {
            g = g.tint(tint)
        }
        if interactive {
            g = g.interactive()
        }
        return g
    }
}

extension View {
    func liquidGlass<S: Shape>(
        in shape: S,
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        modifier(LiquidGlassModifier(shape: shape, interactive: interactive, tint: tint))
    }

    func liquidGlassCapsule(interactive: Bool = false, tint: Color? = nil) -> some View {
        liquidGlass(in: Capsule(), interactive: interactive, tint: tint)
    }

    func liquidGlassCircle(interactive: Bool = false, tint: Color? = nil) -> some View {
        liquidGlass(in: Circle(), interactive: interactive, tint: tint)
    }

    func liquidGlassCard(cornerRadius: CGFloat = 28, interactive: Bool = false, tint: Color? = nil) -> some View {
        liquidGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), interactive: interactive, tint: tint)
    }
}

/// Groups sibling Liquid Glass controls inside Apple's native `GlassEffectContainer` on iOS 26+
/// so they render in a single glass pass without sampling artifacts.
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    /// Expands the hit area to Apple's 44pt minimum and makes the full shape tappable.
    func reliableTapTarget(minWidth: CGFloat = 44, minHeight: CGFloat = 44) -> some View {
        self
            .frame(minWidth: minWidth, minHeight: minHeight)
            .contentShape(Rectangle())
    }
}

/// Native Liquid Glass `IT | EN` instant language switcher.
struct LanguageTogglePill: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Button {
            settings.toggleLanguage()
        } label: {
            HStack(spacing: 4) {
                Text("IT")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(settings.language == .it ? Theme.accent : Theme.textSecondary)
                Text("|")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
                Text("EN")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(settings.language == .en ? Theme.accent : Theme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minWidth: 64, minHeight: 44)
            .contentShape(Capsule())
            .liquidGlassCapsule()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Switch language IT / EN")
    }
}

/// Prominent native Liquid Glass button style on iOS 26+ with clean fallback on iOS 18–25.
struct GlassPrimaryButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
        } else {
            content
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
        }
    }
}

struct GlassSecondaryButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.buttonStyle(.glass)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

extension View {
    func glassPrimaryButton() -> some View {
        modifier(GlassPrimaryButtonStyle())
    }

    func glassSecondaryButton() -> some View {
        modifier(GlassSecondaryButtonStyle())
    }
}
