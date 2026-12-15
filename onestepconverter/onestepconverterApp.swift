//
//  OneStepConverterApp.swift
//  OneStepConverter
//
//  Punto de entrada de la aplicación.
//  Ventana fija 760×560 con barra de título oculta y adaptador de AppDelegate.
//

import SwiftUI

@main
struct OneStepConverterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var queueViewModel = QueueViewModel()

    private var isMenuBarVisible: Binding<Bool> {
        Binding(
            get: { queueViewModel.screenState == .converting },
            set: { _ in }
        )
    }

    var body: some Scene {
        WindowGroup {
            MainContainerView(queueViewModel: queueViewModel)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 760, height: 560)
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra(isInserted: isMenuBarVisible) {
            MenuBarProgressView(viewModel: queueViewModel)
        } label: {
            MenuBarLabelView(viewModel: queueViewModel)
        }
        .menuBarExtraStyle(.window)
    }
}
