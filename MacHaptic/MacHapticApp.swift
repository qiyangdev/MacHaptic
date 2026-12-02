//
//  MacHapticApp.swift
//  MacHaptic
//
//  Created by qiyang on 2026/12/2.
//

import SwiftUI
#if os(macOS)
import AppKit
import OSLog
#endif

@main
struct MacHapticApp: App {
#if os(macOS)
    @State private var isHapticPending = false
    @State private var didHapticFail = false

    private let logger = Logger(subsystem: "dev.qiyang.MacHaptic", category: "Haptics")
#endif

    var body: some Scene {
#if os(macOS)
        MenuBarExtra("MacHaptic", systemImage: "waveform") {
            if isHapticPending {
                Text("Waiting to vibrate…")
            } else {
                if didHapticFail {
                    Text("Couldn’t trigger trackpad feedback")
                }

                Button("Vibrate in 3 Seconds") {
                    scheduleHaptic {
                        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                    }
                }
                Button("Vibrate in 3 Seconds (Private Preset)") {
                    scheduleHaptic {
                        try await PrivateTrackpadHaptics.play(.preset)
                        logger.notice("Private preset haptic submitted")
                    }
                }
                Button("Vibrate in 3 Seconds (Custom Waveform)") {
                    scheduleHaptic {
                        try await PrivateTrackpadHaptics.play(.custom)
                        logger.notice("Private custom haptic submitted")
                    }
                }
            }

            Divider()

            Button("Quit MacHaptic") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .menuBarExtraStyle(.menu)
#else
        WindowGroup {
            ContentView()
        }
#endif
    }

#if os(macOS)
    private func scheduleHaptic(_ play: @escaping @MainActor () async throws -> Void) {
        guard !isHapticPending else { return }
        isHapticPending = true
        didHapticFail = false

        Task { @MainActor in
            defer { isHapticPending = false }

            do {
                try await Task.sleep(for: .seconds(3))
                try await play()
            } catch is CancellationError {
                return
            } catch {
                didHapticFail = true
                logger.error("Haptic failed: \(String(describing: error), privacy: .public)")
            }
        }
    }
#endif
}
