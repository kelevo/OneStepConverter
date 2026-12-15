//
//  MenuBarProgressView.swift
//  OneStepConverter
//
//  Indicador de progreso en la barra de menús de macOS y popover nativo Liquid Glass.
//

import AppKit
import SwiftUI

/// Etiqueta compacta en la barra de menús: [IconoVideoFigma] 31/55
struct MenuBarLabelView: View {
    let viewModel: QueueViewModel

    /// Ícono template redimensionado para respetar la altura estándar de la barra de menús en macOS
    private static let statusBarIcon: NSImage? = {
        guard let original = NSImage(named: "IconoVideoFigma"),
              let copy = original.copy() as? NSImage else {
            return nil
        }
        copy.size = NSSize(width: 16, height: 11)
        copy.isTemplate = true
        return copy
    }()

    private var activeTotalCount: Int {
        viewModel.items.filter { $0.status != .cancelled }.count
    }

    var body: some View {
        HStack(spacing: 4) {
            if let nsImage = Self.statusBarIcon {
                Image(nsImage: nsImage)
                    .renderingMode(.template)
            } else {
                Image(systemName: "video.fill")
            }

            Text("\(viewModel.completedCount)/\(activeTotalCount)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
        }
    }
}

/// Popover nativo Liquid Glass desplegado al hacer clic en el indicador de la barra de menús
struct MenuBarProgressView: View {
    let viewModel: QueueViewModel
    @State private var isOpenHovered: Bool = false

    private var activeTotalCount: Int {
        viewModel.items.filter { $0.status != .cancelled }.count
    }

    private var formattedCancelledCount: String? {
        let count = viewModel.items.filter { $0.status == .cancelled }.count
        guard count > 0 else { return nil }
        return count == 1 ? "1 video cancelado" : "\(count) videos cancelados"
    }

    private var percentageText: String {
        let clamped = min(1.0, max(0.0, viewModel.globalProgress))
        return "\(Int(round(clamped * 100)))%"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Encabezado superior con acceso rápido a la ventana principal
            HStack {
                Text("OneStepConverter")
                    .font(Font.custom("Inter-Regular_SemiBold", size: 12))
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: {
                    viewModel.bringAppToFront()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Abrir")
                            .font(Font.custom("Inter-Regular_SemiBold", size: 11))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(isOpenHovered ? 0.14 : 0.08))
                    )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.easeInOut(duration: 0.15)) {
                        isOpenHovered = hovering
                    }
                }
            }

            Divider()
                .opacity(0.35)

            // Conteo global, cancelados y tiempo restante (mismo formato que ConvertingView)
            VStack(spacing: 4) {
                Text("\(viewModel.completedCount) de \(activeTotalCount) videos completados")
                    .font(Font.custom("Inter-Regular_Bold", size: 15))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                if let cancelledText = formattedCancelledCount {
                    Text(cancelledText)
                        .font(Font.custom("Inter-Regular_SemiBold", size: 12))
                        .foregroundStyle(AppTheme.Colors.errorRed)
                        .frame(maxWidth: .infinity)
                }

                Text(viewModel.formattedTotalRemainingTime)
                    .font(Font.custom("Inter-Regular", size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, 2)

            // Barra de progreso global + porcentaje exacto
            HStack(spacing: 10) {
                NeonProgressBar(
                    progress: viewModel.globalProgress,
                    height: 6
                )

                Text(percentageText)
                    .font(Font.custom("Inter-Regular_SemiBold", size: 12))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                    .frame(width: 36, alignment: .trailing)
            }
            .padding(.bottom, 2)
        }
        .padding(14)
        .frame(width: 300)
        .background(Color.clear)
    }
}

#Preview {
    MenuBarProgressView(viewModel: QueueViewModel())
}
