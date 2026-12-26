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
        guard AudioPermission.status == .unknown else { return }

        // Pede a permissão logo ao abrir, em vez de esperar o primeiro ajuste de volume.
        // Na primeira vez, explica antes para que ela serve.
        if UserDefaults.standard.bool(forKey: Self.hasSeenWelcomeKey) {
            requestPermission(for: model)
        } else {
            showWelcome(for: model)
        }
    }

    private func showWelcome(for model: AppVolumeModel) {
        let controller = WelcomeWindowController { [weak self] in
            UserDefaults.standard.set(true, forKey: Self.hasSeenWelcomeKey)
            self?.requestPermission(for: model) {
                self?.welcomeWindowController?.close()
                self?.welcomeWindowController = nil
                // Abre o menu para mostrar onde o app fica (ou o aviso, se a permissão foi negada).
                self?.statusMenuController?.openMenu()
            }
        }
        welcomeWindowController = controller
        controller.show()
    }

    private func requestPermission(for model: AppVolumeModel, completion: @escaping @MainActor () -> Void = {}) {
        AudioPermission.request { granted in
            if granted { model.restartTaps() }
            model.refreshPermission()
            completion()
        }
    }
}
