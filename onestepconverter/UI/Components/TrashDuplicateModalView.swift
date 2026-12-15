//
//  TrashDuplicateModalView.swift
//  OneStepConverter
//
//  Modal de confirmación previa para videos que ya existen en la Papelera de macOS,
//  agrupados por carpeta con switch individual para decidir cuáles reprocesar.
//

import SwiftUI

struct TrashDuplicateModalView: View {
    @Bindable var viewModel: QueueViewModel

    @State private var isCancelHovered: Bool = false
    @State private var isContinueHovered: Bool = false

    var body: some View {
        ZStack {
            // Capa oscura semitransparente sobre el fondo difuminado
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    // Evitar cierre accidental al hacer clic fuera
                }

            VStack(spacing: 0) {
                // Título y subtítulo explicativo
                VStack(spacing: 6) {
                    Text("VIDEOS YA EN PAPELERA")
                        .screenTitleStyle()

                    Text("Activa los videos que deseas volver a procesar")
                        .font(Font.custom("Inter-Regular", size: 12))
                        .foregroundStyle(AppTheme.Colors.textSecondary)
                }
                .padding(.top, 24)
                .padding(.bottom, 16)

                // Lista scrolleable de videos detectados en Papelera agrupados por carpeta
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(viewModel.groupedTrashItems) { group in
                            VStack(alignment: .leading, spacing: 12) {
                                folderHeaderPill(for: group)

                                ForEach(group.entries) { entry in
                                    trashRow(for: entry)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 6)
                    .padding(.bottom, 16)
                }
                .frame(maxHeight: 265)

                // Botonera inferior: CANCELAR y CONTINUAR
                HStack(spacing: 16) {
                    Button(action: {
                        viewModel.cancelTrashModal()
                    }) {
                        Text("CANCELAR")
                            .font(AppTheme.Typography.buttonFontFallback)
                            .tracking(AppTheme.Typography.buttonTracking)
                            .foregroundStyle(AppTheme.Colors.textPrimary)
                            .frame(
                                width: AppTheme.Dimensions.confirmCancelButtonWidth,
                                height: AppTheme.Dimensions.buttonHeight
                            )
                            .background(
                                isCancelHovered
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
                                radius: isCancelHovered ? 24 : 18,
                                x: 0,
                                y: 8
                            )
                    }
                    .buttonStyle(.plain)
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                    .scaleEffect(isCancelHovered ? 1.02 : 1.0)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isCancelHovered = hovering
                        }
                    }

                    Button(action: {
                        viewModel.confirmTrashModalAndContinue()
                    }) {
                        Text("CONTINUAR")
                            .font(AppTheme.Typography.buttonFontFallback)
                            .tracking(AppTheme.Typography.buttonTracking)
                            .foregroundStyle(AppTheme.Colors.textPrimary)
                            .frame(
                                width: AppTheme.Dimensions.confirmConvertButtonWidth,
                                height: AppTheme.Dimensions.buttonHeight
                            )
                            .background(
                                isContinueHovered
                                    ? AppTheme.Colors.buttonBackground.opacity(0.95)
                                    : AppTheme.Colors.buttonBackground
                            )
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius)
                                    .stroke(
                                        isContinueHovered
                                            ? Color.white.opacity(0.35)
                                            : AppTheme.Colors.glowBorder,
                                        lineWidth: 1
                                    )
                            )
                            .shadow(
                                color: isContinueHovered
                                    ? AppTheme.Colors.neonPurple.opacity(0.40)
                                    : Color.clear,
                                radius: 12
                            )
                    }
                    .buttonStyle(.plain)
                    .contentShape(RoundedRectangle(cornerRadius: AppTheme.Dimensions.capsuleCornerRadius))
                    .scaleEffect(isContinueHovered ? 1.02 : 1.0)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isContinueHovered = hovering
                        }
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
            .frame(width: 560)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color(hex: "#03051A").opacity(0.96))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.55), radius: 32, x: 0, y: 12)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    // MARK: - Encabezado de Carpeta (Cápsula Púrpura)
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
    }

    // MARK: - Fila Individual de Video Detectado en Papelera
    private func trashRow(for entry: VideoFolderEntry) -> some View {
        let item = entry.item
        let displayTitle = viewModel.options.isPrivateMode
            ? "Video \(entry.globalIndex)"
            : item.fileName

        let binding = Binding<Bool>(
            get: { item.shouldReprocessIfInTrash },
            set: { newValue in
                viewModel.setReprocessIfInTrash(id: item.id, enabled: newValue)
            }
        )

        return HStack(spacing: 14) {
            ZStack {
                OrbNeonGlowView(
                    diameter: 44,
                    accentColor: AppTheme.Colors.neonPurple,
                    isTargeted: false,
                    isAnimated: false
                )
                .opacity(0.75)

                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 44, height: 44)

                    Circle()
                        .fill(AppTheme.Colors.glassOrbFill.opacity(0.45))
                        .frame(width: 44, height: 44)

                    Circle()
                        .stroke(AppTheme.Gradients.glassStroke, lineWidth: 1.0)
                        .frame(width: 44, height: 44)

                    Image("IconoVideoFigma")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 15)
                        .foregroundStyle(Color.white)
                }
                .frame(width: 44, height: 44)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayTitle)
                    .font(Font.custom("Inter-Regular_SemiBold", size: 14))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text("\(item.originalExtension.uppercased()) - \(item.formattedFileSize)")
                        .font(Font.custom("Inter-Regular", size: 12))
                        .foregroundStyle(AppTheme.Colors.textSecondary)

                    Text(" | ")
                        .font(Font.custom("Inter-Regular", size: 12))
                        .foregroundStyle(AppTheme.Colors.textSecondary.opacity(0.6))

                    Text("En Papelera")
                        .font(Font.custom("Inter-Regular_Bold", size: 12))
                        .foregroundStyle(Color(hex: "#F59E0B"))
                }
            }

            Spacer()

            // Switch individual (OFF = omitir, ON = volver a procesar)
            Toggle("", isOn: binding)
                .toggleStyle(.switch)
                .tint(AppTheme.Colors.switchActive)
                .labelsHidden()
                .controlSize(.regular)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
    }
}
