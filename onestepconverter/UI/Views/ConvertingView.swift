//
//  ConvertingView.swift
//  OneStepConverter
//
//  Vista de procesamiento activo con lista deslizable de videos, estimaciones en tiempo real
//  y footer de progreso global (Fiel a Convirtiendo_2.png).
//

import SwiftUI

struct ConvertingView: View {
    @Bindable var viewModel: QueueViewModel

    @State private var isCancelAllHovered: Bool = false
    @State private var isSecondaryActionHovered: Bool = false

    var body: some View {
        ZStack {
            // Fondo espacial profundo
            AppTheme.Gradients.mainBackground
                .ignoresSafeArea()

            // Luces ambientales difusas
            backgroundLights
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                // Título superior (V2: PROCESANDO)
                Text("PROCESANDO")
                    .screenTitleStyle()
                    .padding(.top, 24)
                    .padding(.bottom, 16)

                // Lista de videos agrupados por carpeta con desvanecimiento superior e inferior suave (ConvirtiendoV2.png)
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(viewModel.groupedItems) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                // Encabezado tipo cápsula púrpura con nombre real o "Carpeta N" en Modo Privado
                                folderHeaderPill(for: group)

                                ForEach(group.entries) { entry in
                                    VideoRowView(
                                        item: entry.item,
                                        index: entry.globalIndex,
                                        isPrivateMode: viewModel.options.isPrivateMode,
                                        shouldCompress: viewModel.options.shouldCompress,
                                        onCancel: {
                                            viewModel.cancelItem(id: entry.item.id)
                                        },
                                        onRemove: {
                                            viewModel.removeItem(id: entry.item.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 48)
                    .padding(.top, 14)
                    .padding(.bottom, 20)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.08),
                            .init(color: .black, location: 0.90),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Spacer(minLength: 12)

                // Footer de Progreso Global (ConvirtiendoV3.png)
                globalProgressFooter
                    .padding(.bottom, 22)
            }
        }
        .onChange(of: viewModel.items.isEmpty) { _, isEmpty in
            if isEmpty && viewModel.screenState == .converting {
                withAnimation(.easeInOut(duration: 0.35)) {
                    viewModel.screenState = .dropzone
                }
            }
        }
    }

    // MARK: - Encabezado de Carpeta (ConvirtiendoV2.png)
    private func folderHeaderPill(for group: VideoFolderGroup) -> some View {
        let title = viewModel.options.isPrivateMode
            ? "Carpeta \(group.folderIndex)"
            : group.folderName

        return HStack {
            Text(title)
                .font(Font.custom("Inter-Regular_SemiBold", size: 12))
                .foregroundStyle(Color.white.opacity(0.95))
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(AppTheme.Colors.folderHeaderBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .opacity(group.isAllQueued ? 0.45 : 1.0)
    }

    // MARK: - Footer de Progreso Global (ConvirtiendoV3.png)
    private var globalProgressFooter: some View {
        VStack(spacing: 6) {
            // Conteo global excluyendo cancelados: "2 de 10 videos completados"
            Text("\(viewModel.completedCount) de \(viewModel.activeTotalCount) videos completados")
                .font(Font.custom("Inter-Regular_Bold", size: 18))
                .foregroundStyle(Color.white)

            // Subtítulo rojo cuando existen videos cancelados ("1 video cancelado", "4 videos cancelados")
            if let cancelledText = viewModel.formattedCancelledCount {
                Text(cancelledText)
                    .font(Font.custom("Inter-Regular_SemiBold", size: 13))
                    .foregroundStyle(AppTheme.Colors.errorRed)
            }

            // Tiempo restante total estimado o indicador de sesión pausada
            Text(viewModel.isSessionPaused ? "Sesión pausada" : viewModel.formattedTotalRemainingTime)
                .font(Font.custom("Inter-Regular", size: 13))
                .foregroundStyle(AppTheme.Colors.textSecondary)

            // Botonera de control de lote: CANCELAR TODO + CONTINUAR DESPUÉS / REANUDAR
            HStack(spacing: 14) {
                Button(action: {
                    viewModel.cancelAll()
                }) {
                    Text("CANCELAR TODO")
                        .font(AppTheme.Typography.buttonFontFallback)
                        .tracking(1.2)
                        .foregroundStyle(AppTheme.Colors.textPrimary)
                        .frame(width: 170, height: 38)
                        .background(
                            isCancelAllHovered
                                ? AppTheme.Colors.cancelDarkRedHover
                                : AppTheme.Colors.cancelDarkRed
                        )
                        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                        .shadow(
                            color: AppTheme.Colors.cancelDarkRedGlow,
                            radius: isCancelAllHovered ? 24 : 18,
                            x: 0,
                            y: 8
                        )
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                .scaleEffect(isCancelAllHovered ? 1.02 : 1.0)
                .onHover { hovering in
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isCancelAllHovered = hovering
                    }
                }

                if viewModel.isSessionPaused {
                    Button(action: {
                        viewModel.resumeSavedSession()
                    }) {
                        Text("REANUDAR")
                            .font(AppTheme.Typography.buttonFontFallback)
                            .tracking(1.2)
                            .foregroundStyle(AppTheme.Colors.textPrimary)
                            .frame(width: 185, height: 38)
                            .background(
                                isSecondaryActionHovered
                                    ? AppTheme.Colors.neonPurpleLight
                                    : AppTheme.Colors.neonPurple
                            )
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius)
                                    .stroke(Color.white.opacity(0.25), lineWidth: 1)
                            )
                            .shadow(
                                color: AppTheme.Colors.neonPurple.opacity(0.45),
                                radius: 14
                            )
                    }
                    .buttonStyle(.plain)
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                    .scaleEffect(isSecondaryActionHovered ? 1.02 : 1.0)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSecondaryActionHovered = hovering
                        }
                    }
                } else {
                    Button(action: {
                        viewModel.continueLaterAndQuit()
                    }) {
                        Text("CONTINUAR DESPUÉS")
                            .font(AppTheme.Typography.buttonFontFallback)
                            .tracking(1.2)
                            .foregroundStyle(AppTheme.Colors.textPrimary)
                            .frame(width: 205, height: 38)
                            .background(
                                isSecondaryActionHovered
                                    ? AppTheme.Colors.buttonBackground.opacity(0.95)
                                    : AppTheme.Colors.buttonBackground
                            )
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius)
                                    .stroke(
                                        isSecondaryActionHovered
                                            ? Color.white.opacity(0.35)
                                            : AppTheme.Colors.glowBorder,
                                        lineWidth: 1
                                    )
                            )
                            .shadow(
                                color: isSecondaryActionHovered
                                    ? AppTheme.Colors.neonPurple.opacity(0.40)
                                    : Color.clear,
                                radius: 12
                            )
                    }
                    .buttonStyle(.plain)
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                    .scaleEffect(isSecondaryActionHovered ? 1.02 : 1.0)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSecondaryActionHovered = hovering
                        }
                    }
                }
            }
            .padding(.top, 6)

            // Barra de progreso global (6 pt de alto)
            NeonProgressBar(
                progress: viewModel.globalProgress,
                height: AppTheme.Dimensions.globalProgressBarHeight
            )
            .padding(.horizontal, 48)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: - Luces Ambientales
    private var backgroundLights: some View {
        ZStack {
            Circle()
                .fill(AppTheme.Colors.backgroundLight.opacity(0.35))
                .frame(
                    width: AppTheme.Dimensions.backgroundLightDiameter,
                    height: AppTheme.Dimensions.backgroundLightDiameter
                )
                .blur(radius: AppTheme.Dimensions.backgroundLightBlur)
                .offset(x: -120, y: -80)

            Circle()
                .fill(AppTheme.Colors.neonPurple.opacity(0.12))
                .frame(width: 400, height: 400)
                .blur(radius: 120)
                .offset(x: 140, y: 100)
        }
    }
}

#Preview {
    ConvertingView(viewModel: QueueViewModel())
        .frame(width: 760, height: 532)
}
