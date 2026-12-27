//
//  AppDelegate.swift
//  SoundMenu
//
//  Ponto de entrada: app só de barra de menus (sem ícone no Dock; a única janela é a da primeira abertura).
//

import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let hasSeenWelcomeKey = "hasSeenWelcome"

    private var statusMenuController: StatusMenuController?
    private var welcomeWindowController: WelcomeWindowController?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppVolumeModel()
        statusMenuController = StatusMenuController(model: model)

        // Na primeira vez, explica a permissão antes de o macOS pedi-la.
        if UserDefaults.standard.bool(forKey: Self.hasSeenWelcomeKey) {
            model.checkPermission()
        } else {
            showWelcome(for: model)
        }
    }

    private func showWelcome(for model: AppVolumeModel) {
        let controller = WelcomeWindowController()
        controller.onContinue = { [weak self] in
            UserDefaults.standard.set(true, forKey: Self.hasSeenWelcomeKey)
            self?.waitForPermission(model)
        }
        controller.onAnswered = { [weak self] in
            // Testa mais uma vez para o menu já abrir no estado certo.
            model.checkPermission { _ in self?.finishWelcome() }
        }
        welcomeWindowController = controller
        controller.show()
    }

    /// Não há aviso público da resposta, então testa até a permissão chegar ou a pessoa dizer que já respondeu.
    private func waitForPermission(_ model: AppVolumeModel) {
        model.checkPermission { [weak self] isGranted in
            guard let self, welcomeWindowController != nil else { return }
            if isGranted {
                finishWelcome()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.waitForPermission(model) }
            }
        }
    }

    private func finishWelcome() {
        guard let controller = welcomeWindowController else { return }
        controller.close()
        welcomeWindowController = nil
        // Abre o menu para mostrar onde o app fica (ou o aviso, se a permissão foi negada).
        statusMenuController?.openMenu()
    }
}
