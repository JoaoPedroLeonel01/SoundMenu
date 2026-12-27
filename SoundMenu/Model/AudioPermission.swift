//
//  AudioPermission.swift
//  SoundMenu
//
//  Permissão de "Gravação de Áudio do Sistema", necessária para os process taps.
//
//  O macOS não tem API pública para consultar essa permissão, e sem ela o tap é criado
//  sem erro, mas só entrega silêncio. Então fazemos um teste: o app toca um sinal
//  mínimo e tenta capturá-lo com um tap em si mesmo. O tap silencia o original, por
//  isso nada chega à saída. Se o sinal volta, há permissão; se só vem silêncio, não há.
//
//  O primeiro teste também faz o macOS mostrar o pedido de permissão.
//

import CoreAudio
import Foundation
import Synchronization

nonisolated enum AudioPermission {
    enum CheckResult {
        case granted, denied
        /// O teste não rodou (ex.: nenhum dispositivo de saída); não diz nada sobre a permissão.
        case inconclusive
    }

    private static let queue = DispatchQueue(label: "SoundMenu.AudioPermission", qos: .userInitiated)

    /// Leva cerca de 1 s quando a permissão falta e bem menos quando ela existe. Responde na main queue.
    static func check(completion: @escaping @MainActor (CheckResult) -> Void) {
        queue.async {
            let result = (try? PermissionProbe().run()) ?? .inconclusive
            DispatchQueue.main.async { completion(result) }
        }
    }
}

nonisolated private final class PermissionProbe {
    /// Resultado compartilhado com a thread de áudio em tempo real, sem locks.
    private final class Signal: Sendable {
        let wasHeard = Atomic(false)
        let hasStarted = Atomic(false)
    }

    private static let amplitude: Float = 0.0001 // -80 dB: inaudível mesmo se escapasse do tap.
    private static let startTimeout: TimeInterval = 4 // Fones Bluetooth podem demorar para acordar.
    private static let listenDuration: TimeInterval = 1

    private let signal = Signal()
    private var tapID = AudioObjectID.unknown
    private var aggregateID = AudioObjectID.unknown
    private var ioProcID: AudioDeviceIOProcID?

    func run() throws -> AudioPermission.CheckResult {
        guard let output = OutputDevice.current else { return .inconclusive }
        defer { invalidate() }
        try start(outputDeviceUID: output.uid)

        let startDeadline = Date(timeIntervalSinceNow: Self.startTimeout)
        while !signal.hasStarted.load(ordering: .relaxed) {
            guard Date() < startDeadline else { return .inconclusive }
            Thread.sleep(forTimeInterval: 0.02)
        }

        let listenDeadline = Date(timeIntervalSinceNow: Self.listenDuration)
        while Date() < listenDeadline {
            if signal.wasHeard.load(ordering: .relaxed) { return .granted }
            Thread.sleep(forTimeInterval: 0.02)
        }
        return .denied
    }

    private func start(outputDeviceUID: String) throws {
        let ownProcess = try AudioObjectID.system.readProcessObject(for: getpid())
        let tapDescription = CATapDescription(stereoMixdownOfProcesses: [ownProcess])
        tapDescription.uuid = UUID()
        tapDescription.muteBehavior = .muted
        tapDescription.isPrivate = true
        try checkStatus(AudioHardwareCreateProcessTap(tapDescription, &tapID), "Criar tap de teste")

        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "SoundMenu Permission",
            kAudioAggregateDeviceUIDKey: OutputDevice.internalUIDPrefix + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputDeviceUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            // Sem auto start: ele esperaria o processo capturado tocar, e esse processo somos nós.
            kAudioAggregateDeviceTapAutoStartKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputDeviceUID]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapDriftCompensationKey: true,
                kAudioSubTapUIDKey: tapDescription.uuid.uuidString,
            ]],
        ]
        try checkStatus(AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &aggregateID),
                        "Criar aggregate device de teste")

        let signal = signal
        let tapChannel = try firstTapChannel()
        try checkStatus(AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, nil) { _, input, _, output, _ in
            signal.hasStarted.store(true, ordering: .relaxed)
            if Self.hasSound(in: input, fromChannel: tapChannel) { signal.wasHeard.store(true, ordering: .relaxed) }
            Self.fillWithTone(output)
        }, "Criar IOProc de teste")
        try checkStatus(AudioDeviceStart(aggregateID, ioProcID), "Iniciar teste")
    }

    private func invalidate() {
        if aggregateID != .unknown {
            if let ioProcID {
                AudioDeviceStop(aggregateID, ioProcID)
                AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != .unknown { AudioHardwareDestroyProcessTap(tapID) }
    }

    /// Se a saída também tem microfone (ex.: headset USB), os canais dele vêm antes dos do tap e devem ser ignorados.
    private func firstTapChannel() throws -> Int {
        let total = try aggregateID.inputChannelCount()
        return max(total - 2, 0) // O tap é um mixdown estéreo.
    }

    // As funções abaixo rodam na thread de áudio em tempo real: nada de alocação nem locks aqui.

    private static func hasSound(in list: UnsafePointer<AudioBufferList>, fromChannel first: Int) -> Bool {
        var channel = 0
        for buffer in UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list)) {
            let channels = Int(buffer.mNumberChannels)
            defer { channel += channels }
            guard channels > 0, let data = buffer.mData else { continue }
            let samples = data.assumingMemoryBound(to: Float.self)
            for index in 0..<Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
            where channel + index % channels >= first && samples[index] != 0 {
                return true
            }
        }
        return false
    }

    private static func fillWithTone(_ list: UnsafeMutablePointer<AudioBufferList>) {
        for buffer in UnsafeMutableAudioBufferListPointer(list) {
            guard buffer.mNumberChannels > 0, let data = buffer.mData else { continue }
            let samples = data.assumingMemoryBound(to: Float.self)
            for index in 0..<Int(buffer.mDataByteSize) / MemoryLayout<Float>.size {
                let frame = index / Int(buffer.mNumberChannels)
                samples[index] = (frame / 16).isMultiple(of: 2) ? amplitude : -amplitude
            }
        }
    }
}
