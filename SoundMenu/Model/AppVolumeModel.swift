//
//  AppVolumeModel.swift
//  SoundMenu
//
//  Model principal: sabe quais apps estão abertos, guarda o volume de cada um,
//  controla a saída de áudio e mantém um ProcessTap ativo para todo app que não está em 100%.
//

import AppKit
import CoreAudio

struct AudioApp {
    let bundleID: String
    let name: String
    let icon: NSImage?
    let pid: pid_t
    let isPlaying: Bool
}

struct VolumeSetting: Codable, Equatable {
    var volume: Float = 1
    var isMuted = false

    /// Em 100% e sem mudo o app toca direto, sem passar por um tap.
    var isDefault: Bool { volume >= 1 && !isMuted }

    /// Curva quadrática: o ouvido percebe volume de forma logarítmica, então um
    /// slider linear deixaria quase todo o curso "alto demais".
    var gain: Float { isMuted ? 0 : volume * volume }
}

final class AppVolumeModel {
    private enum Permission {
        case unknown, granted, denied
    }

    private static let settingsKey = "volumeSettings"

    /// Avisa o controller quando algo mudou fora da interação do usuário (ex.: trocou o fone).
    var onChange: (() -> Void)?

    private var outputDeviceUID = ""
    private var settings: [String: VolumeSetting] = [:]
    private var taps: [String: ProcessTap] = [:]

    /// Apps cujo tap não pôde ser criado: tocam no volume original até uma nova tentativa dar certo.
    private var failedBundleIDs = Set<String>()

    /// Taps só são criados com a permissão confirmada: sem ela, eles silenciariam o app e só capturariam silêncio.
    private var permission = Permission.unknown
    private var isCheckingPermission = false
    private var lastPermissionCheck = Date.distantPast
    private var settingsWatchDeadline = Date.distantPast

    var isPermissionDenied: Bool { permission == .denied }


    init() {
        loadSettings()
        outputDeviceUID = OutputDevice.current?.uid ?? ""

        AudioObjectID.system.addListener(kAudioHardwarePropertyProcessObjectList) { [weak self] in
            guard let self else { return }
            let failedBefore = failedBundleIDs
            reconcileTaps()
            if failedBundleIDs != failedBefore { onChange?() }
        }
        AudioObjectID.system.addListener(kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in
            guard let self else { return }
            outputDeviceUID = OutputDevice.current?.uid ?? ""
            reconcileTaps()
            onChange?()
        }
        reconcileTaps()
    }

    // MARK: - Apps

    /// Apps abertos (com ícone no Dock), os que estão tocando áudio primeiro.
    func runningApps() -> [AudioApp] {
        let processes = audioProcessesByApp()

        return regularApps()
            .compactMap { app -> AudioApp? in
                guard let bundleID = app.bundleIdentifier else { return nil }
                return AudioApp(bundleID: bundleID,
                                name: app.localizedName ?? bundleID,
                                icon: app.icon,
                                pid: app.processIdentifier,
                                isPlaying: processes[app.processIdentifier]?.contains { $0.isPlaying } ?? false)
            }
            .sorted { ($0.isPlaying ? 0 : 1, $0.name.localizedLowercase) < ($1.isPlaying ? 0 : 1, $1.name.localizedLowercase) }
    }

    func setting(for bundleID: String) -> VolumeSetting {
        settings[bundleID] ?? VolumeSetting()
    }

    func setVolume(_ volume: Float, for bundleID: String) {
        update(bundleID) { $0.volume = min(max(volume, 0), 1) }
    }

    func toggleMute(for bundleID: String) {
        update(bundleID) { $0.isMuted.toggle() }
    }

    func resetAll() {
        settings.removeAll()
        saveSettings()
        reconcileTaps()
    }

    func hasFailed(_ bundleID: String) -> Bool {
        failedBundleIDs.contains(bundleID)
    }

    /// Tenta de novo controlar os apps que falharam (o reconcile recria todo tap que falta).
    func retryFailedTaps() {
        reconcileTaps()
    }

    /// Recria todos os taps; usado quando a permissão de áudio mudou.
    private func restartTaps() {
        taps.values.forEach { $0.invalidate() }
        taps.removeAll()
        reconcileTaps()
    }

    // MARK: - Permissão

    /// Testa a permissão. Na primeira vez, isso faz o macOS mostrar o pedido.
    func checkPermission(completion: @escaping (_ isGranted: Bool) -> Void = { _ in }) {
        guard !isCheckingPermission else {
            completion(permission == .granted)
            return
        }
        isCheckingPermission = true

        AudioPermission.check { [weak self] result in
            guard let self else { return }
            isCheckingPermission = false
            lastPermissionCheck = Date()

            let previous = permission
            switch result {
            case .granted: permission = .granted
            case .denied: permission = .denied
            case .inconclusive: break
            }
            if permission != previous {
                restartTaps()
                onChange?()
            }
            completion(permission == .granted)
        }
    }

    /// Chamado ao abrir o menu. Com a permissão em dia, testa no máximo a cada 30 s, para perceber se foi retirada.
    func refreshPermission() {
        guard permission != .granted || Date().timeIntervalSince(lastPermissionCheck) > 30 else { return }
        checkPermission()
    }

    /// O macOS não avisa quando a permissão muda, então testamos de novo por 2 minutos depois de abrir os Ajustes.
    func watchPermissionAfterOpeningSettings() {
        let isAlreadyWatching = Date() < settingsWatchDeadline
        settingsWatchDeadline = Date(timeIntervalSinceNow: 120)
        if !isAlreadyWatching { watchPermission() }
    }

    private func watchPermission() {
        checkPermission { [weak self] isGranted in
            guard let self, !isGranted, Date() < settingsWatchDeadline else {
                self?.settingsWatchDeadline = .distantPast
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.watchPermission() }
        }
    }

    private func update(_ bundleID: String, _ change: (inout VolumeSetting) -> Void) {
        var setting = setting(for: bundleID)
        change(&setting)
        settings[bundleID] = setting.isDefault ? nil : setting
        saveSettings()

        // Caminho rápido enquanto o slider é arrastado: só troca o ganho do tap existente.
        if let tap = taps[bundleID], !setting.isDefault {
            tap.gain = setting.gain
        } else {
            reconcileTaps()
        }
    }

    // MARK: - Saída

    func outputDevices() -> [OutputDevice] {
        OutputDevice.all()
    }

    func isCurrentOutput(_ device: OutputDevice) -> Bool {
        device.uid == outputDeviceUID
    }

    /// Troca a saída do sistema; o listener de saída padrão recria os taps no novo dispositivo.
    func selectOutput(_ device: OutputDevice) {
        do {
            try device.makeDefault()
        } catch {
            NSLog("SoundMenu: não foi possível trocar a saída para \(device.name): \(error)")
        }
    }

    // MARK: - Taps

    /// Cria, recria ou destrói taps para que reflitam os apps abertos, os volumes e a saída atual.
    private func reconcileTaps() {
        let processes = audioProcessesByApp()
        var runningBundleIDs = Set<String>()

        for app in regularApps() {
            guard let bundleID = app.bundleIdentifier, runningBundleIDs.insert(bundleID).inserted else { continue }

            let setting = setting(for: bundleID)
            let objectIDs = (processes[app.processIdentifier] ?? []).map(\.objectID).sorted()

            guard permission == .granted, !setting.isDefault, !objectIDs.isEmpty, !outputDeviceUID.isEmpty else {
                failedBundleIDs.remove(bundleID)
                taps.removeValue(forKey: bundleID)?.invalidate()
                continue
            }

            if let tap = taps[bundleID], tap.processObjectIDs == objectIDs, tap.outputDeviceUID == outputDeviceUID {
                tap.gain = setting.gain
                continue
            }

            taps.removeValue(forKey: bundleID)?.invalidate()
            do {
                taps[bundleID] = try ProcessTap(processObjectIDs: objectIDs, outputDeviceUID: outputDeviceUID, gain: setting.gain)
                failedBundleIDs.remove(bundleID)
            } catch {
                failedBundleIDs.insert(bundleID)
                NSLog("SoundMenu: não foi possível controlar \(bundleID): \(error)")
            }
        }

        for bundleID in taps.keys where !runningBundleIDs.contains(bundleID) {
            taps.removeValue(forKey: bundleID)?.invalidate()
        }
        failedBundleIDs.formIntersection(runningBundleIDs)
    }

    /// Agrupa os processos de áudio pelo app dono (pid do app principal).
    private func audioProcessesByApp() -> [pid_t: [AudioProcess]] {
        let apps = regularApps()
        let appPIDs = Set(apps.map(\.processIdentifier))
        var result: [pid_t: [AudioProcess]] = [:]

        for process in AudioProcess.all() where process.pid != getpid() {
            if let owner = owner(of: process, apps: apps, appPIDs: appPIDs) {
                result[owner, default: []].append(process)
            }
        }
        return result
    }

    /// Descobre o app dono de um processo de áudio, da pista mais segura para a menos segura.
    private func owner(of process: AudioProcess, apps: [NSRunningApplication], appPIDs: Set<pid_t>) -> pid_t? {
        if appPIDs.contains(process.pid) { return process.pid }

        // Helper dentro do pacote do app (ex.: Chrome e apps Electron).
        if let path = process.executablePath,
           let app = apps.first(where: { app in app.bundleURL.map { path.hasPrefix($0.path + "/") } ?? false }) {
            return app.processIdentifier
        }

        guard let bundleID = process.bundleID else { return nil }
        if bundleID.hasPrefix("com.apple.WebKit.") {
            return webKitOwner(of: process, apps: apps)
        }

        // Helper fora do pacote, com bundle ID derivado do app (ex.: com.exemplo.app.helper).
        return apps.first { app in
            guard let appBundleID = app.bundleIdentifier else { return false }
            return bundleID.hasPrefix(appBundleID + ".")
        }?.processIdentifier
    }

    private func webKitOwner(of process: AudioProcess, apps: [NSRunningApplication]) -> pid_t? {
        guard let name = process.displayName else { return nil }
        // O nome mais longo ganha: "Safari Technology Preview" também começa com "Safari".
        return apps
            .compactMap { app in app.localizedName.map { (app, $0) } }
            .filter { name.hasPrefix($0.1 + " ") }
            .max { $0.1.count < $1.1.count }?
            .0.processIdentifier
    }

    private func regularApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != getpid()
        }
    }

    // MARK: - Persistência

    private func loadSettings() {
        guard let data = UserDefaults.standard.data(forKey: Self.settingsKey),
              let saved = try? JSONDecoder().decode([String: VolumeSetting].self, from: data) else { return }
        settings = saved
    }

    private func saveSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }
}
