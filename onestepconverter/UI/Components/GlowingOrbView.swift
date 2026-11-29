//
//  GlowingOrbView.swift
//  OneStepConverter
//
//  Orbe circular Liquid Glass con APIs nativas de Apple (.ultraThinMaterial),
//  soporte para ícono de flecha, ícono de carga y contador de videos (Fase 4).
//

import SwiftUI

/// Tipo de contenido visual dentro del orbe Liquid Glass
enum OrbContentType: Equatable {
    case uploadArrow
    case addingIcon
    case counter(Int)
    case successCheckmark
}

struct GlowingOrbView: View {
    var diameter: CGFloat = AppTheme.Dimensions.orbDiameter
    var contentType: OrbContentType = .uploadArrow
    var accentColor: Color = AppTheme.Colors.neonPurple
    var isHighlighted: Bool = false

    private var isErrorState: Bool {
        accentColor == AppTheme.Colors.errorRed
    }

    var body: some View {
        ZStack {
            // Capa 1: Liquid Glass nativo de Apple (Shader Metal de refracción y desenfoque)
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: diameter, height: diameter)

            // Capa 2: Tinte espacial translúcido (violeta o rojo si es error)
            Circle()
                .fill(
                    isErrorState
                        ? AppTheme.Colors.errorRed.opacity(0.12)
                        : AppTheme.Colors.glassOrbFill
                )
                .frame(width: diameter, height: diameter)

            // Capa 3: Gradiente de luz especular y refracción a -45° (Figma Glass effect)
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.24),
                            Color.white.opacity(0.04),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: diameter, height: diameter)

            // Capa 4: Borde reflectivo exterior a -45°
            Circle()
                .stroke(
                    isErrorState ? glassErrorStroke : AppTheme.Gradients.glassStroke,
                    lineWidth: 1.2
                )
                .frame(width: diameter, height: diameter)

            // Capa 5: Contenido central según el estado
            orbContent
        }
        .frame(width: diameter, height: diameter)
        .scaleEffect(isHighlighted ? 1.03 : 1.0)
        .animation(.easeInOut(duration: 0.25), value: isHighlighted)
        .animation(.easeInOut(duration: 0.3), value: accentColor)
    }

    // MARK: - Contenido Central
    @ViewBuilder
    private var orbContent: some View {
        let iconSize = diameter * (132.0 / 222.0)

        switch contentType {
        case .uploadArrow:
            Image("UploadArrow")
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(Color.white)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))

        case .addingIcon:
            Image("IconoAgregando")
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(Color.white)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))

        case .counter(let count):
            VStack(spacing: diameter <= 180 ? 2 : 4) {
                Text("\(count)")
                    .font(diameter <= 180 ? Font.custom("Inter", size: 44).weight(.bold) : AppTheme.Typography.counterFontFallback)
                    .foregroundStyle(Color.white)

                Text("Videos Agregados")
                    .font(diameter <= 180 ? Font.custom("Inter", size: 13) : AppTheme.Typography.counterLabelFontFallback)
                    .foregroundStyle(Color.white.opacity(0.60))
            }
            .transition(.opacity.combined(with: .scale(scale: 0.95)))

        case .successCheckmark:
            Image("IconoSuccessFigma")
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: diameter * 0.45, height: diameter * 0.45)
                .foregroundStyle(Color.white)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
        }
    }

    private var glassErrorStroke: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.65),
                Color.white.opacity(0.20),
                AppTheme.Colors.errorRed.opacity(0.70)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Resplandor Neón Pulsante Continuo (Breathing Glow Autónomo)
struct OrbNeonGlowView: View {
    var diameter: CGFloat = AppTheme.Dimensions.orbDiameter
    var accentColor: Color = AppTheme.Colors.neonPurple
    var isTargeted: Bool = false
    var isAnimated: Bool = true

    private var isErrorState: Bool {
        accentColor == AppTheme.Colors.errorRed
    }

    var body: some View {
        Group {
            if isAnimated {
                PhaseAnimator([false, true]) { isPulsing in
                    glowLayers(isPulsing: isPulsing)
                        .opacity(isTargeted ? 1.0 : (isPulsing ? 0.96 : 0.72))
                        .scaleEffect(isTargeted ? 1.08 : (isPulsing ? 1.06 : 0.96))
                } animation: { _ in
                    .easeInOut(duration: 2.2)
                }
            } else {
                glowLayers(isPulsing: false)
                    .opacity(0.80)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: accentColor)
        .allowsHitTesting(false)
    }

    /// Capas con radios de blur estáticos (aceleradas en GPU sin recomputar shaders por fotograma)
    private func glowLayers(isPulsing: Bool) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            outerColor1.opacity(0.88),
                            outerColor2.opacity(0.60),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 30,
                        endRadius: diameter * 0.95
                    )
                )
                .frame(width: diameter * 1.70, height: diameter * 1.70)
                .blur(radius: 38)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            coreColor1.opacity(0.80),
                            coreColor2.opacity(0.45),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: diameter * 0.55
                    )
                )
                .frame(width: diameter * 1.15, height: diameter * 1.15)
                .blur(radius: 20)
        }
        .drawingGroup()
    }

    // MARK: - Paleta Dinámica según Estado
    private var outerColor1: Color {
        isErrorState ? AppTheme.Colors.errorRed : AppTheme.Colors.neonPurple
    }

    private var outerColor2: Color {
        isErrorState ? AppTheme.Colors.errorRedDark : AppTheme.Colors.accentPurple
    }

    private var coreColor1: Color {
        isErrorState ? AppTheme.Colors.errorRed : AppTheme.Colors.neonPurpleLight
    }

    private var coreColor2: Color {
        isErrorState ? AppTheme.Colors.errorRedDark : AppTheme.Colors.neonPurple
    }
}

#Preview {
    ZStack {
        Color(hex: "#000320")
            .ignoresSafeArea()
        GlowingOrbView(contentType: .counter(20))
    }
}
