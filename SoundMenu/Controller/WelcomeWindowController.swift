//
//  WelcomeWindowController.swift
//  SoundMenu
//
//  Janela da primeira abertura. A única saída é "Continuar", que leva ao pedido de permissão do sistema.
//

import AppKit

final class WelcomeWindowController: NSWindowController {
    /// A pessoa leu a explicação: hora de mostrar o pedido do sistema.
    var onContinue: (() -> Void)?
    /// A pessoa diz que já respondeu ao pedido.
    var onAnswered: (() -> Void)?

    init() {
        let view = WelcomeView(appIcon: NSApp.applicationIconImage)

        let window = NSWindow(contentRect: view.frame, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "SoundMenu"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentView = view
        super.init(window: window)

        view.onContinue = { [weak self] in self?.onContinue?() }
        view.onAnswered = { [weak self] in self?.onAnswered?() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        window?.center()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless() // App sem ícone no Dock pode abrir atrás das outras janelas.
    }
}
