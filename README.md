# MacHaptic

MacHaptic is a macOS menu bar utility for testing Force Touch trackpad feedback.

Click the waveform icon and choose an option. Each plays once after three seconds so you can rest a finger on the trackpad.

- **Vibrate in 3 Seconds** uses AppKit’s generic haptic feedback.
- **Private Preset** plays waveform ID 16 at an amplitude multiplier of 1.0.
- **Custom Waveform** plays a 250 Hz sine pulse for 15 ms at an amplitude multiplier of 1.0.

## Build and run

Use Xcode 27.2 or later on a Mac running macOS 27.2 or later with a Force Touch trackpad. Open `MacHaptic.xcodeproj`, select the **MacHaptic** scheme and **My Mac**, then press **Run**.

The last two options use the private `MultitouchSupport` framework with an App Sandbox exception for the trackpad actuator. Availability and feel can vary with the hardware and macOS version.
