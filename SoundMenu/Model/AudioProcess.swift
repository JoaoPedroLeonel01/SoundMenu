//
//  AudioProcess.swift
//  SoundMenu
//
//  Um processo que o Core Audio conhece (qualquer processo que já abriu um cliente de áudio).
//

import AppKit
import CoreAudio

nonisolated struct AudioProcess {
    let objectID: AudioObjectID
    let pid: pid_t
    let bundleID: String?
    let isPlaying: Bool

    /// Caminho do executável; helpers costumam ficar dentro do pacote do app.
    var executablePath: String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    /// Nome dado pelo sistema. O áudio de apps que usam WebKit sai de um processo compartilhado do
    /// macOS, cujo nome começa com o do app (ex.: "Safari Graphics and Media").
    var displayName: String? {
        NSRunningApplication(processIdentifier: pid)?.localizedName
    }

    static func all() -> [AudioProcess] {
        guard let objectIDs = try? AudioObjectID.system.readObjectList(kAudioHardwarePropertyProcessObjectList) else {
            return []
        }

        return objectIDs.compactMap { objectID in
            guard let pid = try? objectID.read(kAudioProcessPropertyPID, default: pid_t(-1)), pid > 0 else {
                return nil
            }
            let bundleID = try? objectID.readString(kAudioProcessPropertyBundleID)
            let isRunningOutput = (try? objectID.read(kAudioProcessPropertyIsRunningOutput, default: UInt32(0))) ?? 0

            return AudioProcess(objectID: objectID,
                                pid: pid,
                                bundleID: bundleID?.isEmpty == false ? bundleID : nil,
                                isPlaying: isRunningOutput != 0)
        }
    }
}
