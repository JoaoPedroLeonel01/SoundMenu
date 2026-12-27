//
//  StatusMenuController.swift
//  SoundMenu
//
//  Controller: dono do ícone na barra de menus. Monta o menu a partir do model
//  e traduz as ações das views em alterações no model.
//

import AppKit

final class StatusMenuController: NSObject {
    private static let privacySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!

    private let model: AppVolumeModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    init(model: AppVolumeModel) {
        self.model = model
        super.init()

        // Ícone próprio (template) para não ser confundido com o ícone de Som do sistema.
        let icon = NSImage(resource: .menuBarIcon)
        icon.isTemplate = true
        icon.accessibilityDescription = "SoundMenu"
        statusItem.button?.image = icon
        menu.delegate = self
        statusItem.menu = menu

        model.onChange = { [weak self] in self?.rebuildMenu() }
    }

    func openMenu() {
        statusItem.button?.performClick(nil)
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        addOutputDeviceItem()
        menu.addItem(.separator())

        if model.isPermissionDenied {
            let notice = PermissionNoticeView()
            notice.onOpenSettings = { [weak self] in self?.openPrivacySettings() }
            addItem(with: notice)
        }

        let apps = model.runningApps()
        addAppItems(apps)
        menu.addItem(.separator())

        // Sem ação o item aparece desativado.
        let canReset = !apps.isEmpty && !model.isPermissionDenied
        let reset = NSMenuItem(title: "Restaurar todos para 100%", action: canReset ? #selector(resetAll) : nil, keyEquivalent: "")
        reset.target = self
        menu.addItem(reset)

        menu.addItem(NSMenuItem(title: "Sair do SoundMenu", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    /// Um único item com a saída atual e submenu de escolha única, para não ocupar espaço no menu.
    private func addOutputDeviceItem() {
        let devices = model.outputDevices()
        let current = devices.first(where: model.isCurrentOutput)
        let submenu = NSMenu()

        for device in devices {
            let item = NSMenuItem(title: device.name, action: #selector(selectOutputDevice(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = device.uid
            item.state = model.isCurrentOutput(device) ? .on : .off
            submenu.addItem(item)
        }

        let name = current?.name ?? "Nenhuma"
        let title = NSMutableAttributedString(string: "Saída\n", attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
        title.append(NSAttributedString(string: name, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .medium),
            .foregroundColor: NSColor.labelColor,
        ]))

        let outputItem = NSMenuItem(title: "Saída: \(name)", action: nil, keyEquivalent: "")
        outputItem.attributedTitle = title
        outputItem.image = NSImage(systemSymbolName: "hifispeaker.fill", accessibilityDescription: nil)
        outputItem.submenu = submenu
        menu.addItem(outputItem)
    }

    /// Quem está tocando ganha a linha grande; o resto fica em linhas compactas.
    private func addAppItems(_ apps: [AudioApp]) {
        guard !apps.isEmpty else {
            addItem(with: EmptyAppsView())
            return
        }
        guard !model.isPermissionDenied else {
            addSection("Apps", apps: apps, style: .compact)
            return
        }

        let playing = apps.filter(\.isPlaying)
        let others = apps.filter { !$0.isPlaying }
        addSection("Tocando agora", apps: playing, style: .large)
        if !playing.isEmpty, !others.isEmpty { menu.addItem(.separator()) }
        addSection(playing.isEmpty ? "Apps" : "Outros apps", apps: others, style: .compact)
    }

    private func addSection(_ title: String, apps: [AudioApp], style: AppVolumeRowView.Style) {
        guard !apps.isEmpty else { return }
        menu.addItem(.sectionHeader(title: title))

        for app in apps {
            let row = AppVolumeRowView(bundleID: app.bundleID, name: app.name, icon: app.icon, style: style)
            row.delegate = self
            refresh(row)
            addItem(with: row)
        }
    }

    private func addItem(with view: NSView) {
        let item = NSMenuItem()
        item.view = view
        menu.addItem(item)
    }

    // MARK: - Ações

    @objc private func selectOutputDevice(_ sender: NSMenuItem) {
        guard let uid = sender.representedObject as? String,
              let device = model.outputDevices().first(where: { $0.uid == uid }) else { return }
        model.selectOutput(device)
    }

    @objc private func resetAll() {
        model.resetAll()
    }

    private func openPrivacySettings() {
        menu.cancelTracking()
        NSWorkspace.shared.open(Self.privacySettingsURL)
        model.watchPermissionAfterOpeningSettings()
    }
}

// MARK: - NSMenuDelegate

extension StatusMenuController: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        model.refreshPermission()
        rebuildMenu()
    }
}

// MARK: - AppVolumeRowViewDelegate

extension StatusMenuController: AppVolumeRowViewDelegate {
    func rowView(_ rowView: AppVolumeRowView, didChangeVolume volume: Float) {
        model.setVolume(volume, for: rowView.bundleID)
        refresh(rowView)
    }

    func rowViewDidToggleMute(_ rowView: AppVolumeRowView) {
        model.toggleMute(for: rowView.bundleID)
        refresh(rowView)
    }

    func rowViewDidRequestRetry(_ rowView: AppVolumeRowView) {
        model.retryFailedTaps()
        // A nova tentativa vale para todos os apps, então atualiza todas as linhas.
        menu.items.compactMap { $0.view as? AppVolumeRowView }.forEach(refresh)
    }

    private func refresh(_ rowView: AppVolumeRowView) {
        let setting = model.setting(for: rowView.bundleID)
        let control: AppVolumeRowView.Control = model.isPermissionDenied ? .disabled
            : model.hasFailed(rowView.bundleID) ? .failed
            : .available
        rowView.update(volume: setting.volume, isMuted: setting.isMuted, control: control)
    }
}
