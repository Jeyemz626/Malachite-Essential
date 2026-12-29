# Malachite Essential

<p align="center">
  <img src="docs/banner.png" alt="Malachite Essential Banner" width="100%">
</p>

Malachite Essential is a native hardware-control application for Xiaomi Malachite
(POCO X7 / Redmi Note 14 Pro 5G) and its MediaTek Dimensity 7300-Ultra platform.

> Malachite port of [Rodin Essential](https://github.com/NEESCHAL-3/Rodin-Essential)
> by NEESCHAL-3, rebranded by Jeyemz626. It combines an Android NativeActivity, a Flutter AOT interface, a Rust host runtime, and a separately privileged Rust daemon. The UI and hardware-control logic remain native/AOT. A small, framework-only DEX adapter provides the Quick Settings bypass tile and Android predictive Back callbacks; it contains no AndroidX, Compose or third-party managed libraries.

The APK never runs as root, does not use the system UID, and does not request
privileged Android permissions. Kernel and vendor controls are owned by the
daemon and reached through authenticated local transports restricted to the
installed application UID.

## Supported target

- Device codename: `malachite`
- SoC: MediaTek MT6878 / Dimensity 7300-Ultra
- CPU: 4× Cortex-A55 + 4× Cortex-A78 (4+4 policies), up to 2.5 Ghz
- GPU: Mali-G615 MC2, 2 cores, up to 1047 MHz
- ABI: ARM64
- Android: API 31 or newer
- Kernel userspace: 16 KB page-compatible native binaries
- Vendor dependencies: Xiaomi touch (`ITouchFeature`) and display AIDL services plus MediaTek GED

This is device-specific software. Other devices are rejected by the root-module
installer and are not supported by this module.

## Main features

- Four persistent GPU performance profiles with live hardware readback.

- Mali devfreq range, governor, GED boost, power-policy, and OPP controls.

- CPU core mask, independent cluster governors, and validated per-cluster minimum/maximum or sustained exact-lock controls sourced from the live kernel OPP table.

- Touch profiles for 240 Hz native timing, 480 Hz native timing, and the one-millisecond Android output stream (1000 Hz) resampled from the native 480 Hz.

- Xiaomi touch/display AIDL integration, color modes, expert calibration, sunlight mode, HDR/video controls, resolution, and density controls.

- ZRAM size, algorithm, swappiness, compaction, and live battery/power telemetry.

- Whole-app hardware-control pause and reset, plus OEM Control defaults for touch response and display colour/temperature.

- System Colors: Android Material You seed palettes, wallpaper reset, style previews, and capability-based native color readback.

- Daemon-owned persistence and background reassertion after boot, screen wake, vendor resets, app force-close, or removal from recents.

- Configurable in-app motion timing with native 120 Hz frame pacing.

- Per-App Controls: foreground touch, refresh-rate, CPU and GPU overrides, with saved profiles and global/ROM restoration. Starts disabled; system apps are hidden by default.

- Per-App Resolution downscale

- Per-App Thermal profile

- Memory DVFS: mtk-dvfsrc-devfreq dynamic ranges (754–4212 MHz), exact driver-policy requests and OEM Reset.

- Bypass Charging Quick Settings/Control Center tile with direct access to Charging Control on long-press.

- Dedicated Battery Health section for viewing battery health information.

- Global refresh-rate controls for managing the device's display refresh rate.

- Redesigned Malachite Essential app logo and updated application branding.

- Game Monitor overlay with live CPU load, MediaTek GED GPU load, and FPS sampling.

- Audio Hub: Bluetooth A2DP device authorization, codec selection, and saved per-device profiles based on earbud capabilities.

## Screenshots

The redesigned interface groups live device telemetry and hardware tuning into
focused panels for each subsystem.

<table width="100%" align="center" border="0" cellpadding="8" cellspacing="0">
  <tr>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/home-redesigned.png"><img src="docs/screenshots/home-redesigned.png" alt="Home dashboard" width="100%"></a><br><sub><b>Home</b> - Device Pulse and quick controls</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/control-hubs-redesigned.png"><img src="docs/screenshots/control-hubs-redesigned.png" alt="Control hubs" width="100%"></a><br><sub><b>Control Hubs</b> - Hardware subsystem navigation</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/cpu.png"><img src="docs/screenshots/cpu.png" alt="CPU controls" width="100%"></a><br><sub><b>CPU</b> - Core and frequency control</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/gpu.png"><img src="docs/screenshots/gpu.png" alt="GPU controls" width="100%"></a><br><sub><b>GPU</b> - Mali profiles and GED</sub></td>
  </tr>
  <tr>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/touch.png"><img src="docs/screenshots/touch.png" alt="Touch controls" width="100%"></a><br><sub><b>Touch</b> - Response profiles</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/display.png"><img src="docs/screenshots/display.png" alt="Display controls" width="100%"></a><br><sub><b>Display</b> - Color and HDR tuning</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/battery.png"><img src="docs/screenshots/battery.png" alt="Charging Control" width="100%"></a><br><sub><b>Charging Control</b> - Telemetry and bypass charging</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/charging-limit.png"><img src="docs/screenshots/charging-limit.png" alt="Charging Limit Control" width="100%"></a><br><sub><b>Charging Limit</b> - Bypass and charge limit controls</sub></td>
  </tr>
  <tr>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/battery-health.png"><img src="docs/screenshots/battery-health.png" alt="Battery Health" width="100%"></a><br><sub><b>Battery Health</b> - Capacity, voltage, and cycle count</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/zram.png"><img src="docs/screenshots/zram.png" alt="ZRAM controls" width="100%"></a><br><sub><b>ZRAM</b> - Memory compression and presets</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/advanced-configuration.png"><img src="docs/screenshots/advanced-configuration.png" alt="Advanced Configuration" width="100%"></a><br><sub><b>Advanced Configuration</b> - CPU governors and device tuning</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/global-refresh-rate.png"><img src="docs/screenshots/global-refresh-rate.png" alt="Global Refresh Rate" width="100%"></a><br><sub><b>Global Refresh Rate</b> - Auto, 60, 90, and 120 Hz</sub></td>
  </tr>
  <tr>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/per-app-controls.png"><img src="docs/screenshots/per-app-controls.png" alt="Per-App Controls" width="100%"></a><br><sub><b>Per-App Controls</b> - Touch, refresh rate, and resolution downscale</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/per-app-thermal.png"><img src="docs/screenshots/per-app-thermal.png" alt="Per-App Thermal" width="100%"></a><br><sub><b>Per-App Thermal</b> - Downscale and OEM thermal profiles</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/resolution.png"><img src="docs/screenshots/resolution.png" alt="Resolution controls" width="100%"></a><br><sub><b>Resolution</b> - Canvas, density, and refresh settings</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/system-colors.png"><img src="docs/screenshots/system-colors.png" alt="System Colors" width="100%"></a><br><sub><b>System Colors</b> - Material You palette control</sub></td>
  </tr>
  <tr>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/game-monitor.png"><img src="docs/screenshots/game-monitor.png" alt="Game Monitor" width="100%"></a><br><sub><b>Game Monitor</b> - FPS, CPU, and GPU overlay</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/bluetooth-audio.png"><img src="docs/screenshots/bluetooth-audio.png" alt="Audio Hub" width="100%"></a><br><sub><b>Audio Hub</b> - Bluetooth codecs and device profiles</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/diagnostics.png"><img src="docs/screenshots/diagnostics.png" alt="Diagnostics" width="100%"></a><br><sub><b>Diagnostics</b> - Runtime health checks</sub></td>
    <td width="25%" valign="top" align="center" style="border: 0;"><a href="docs/screenshots/support.png"><img src="docs/screenshots/support.png" alt="Support and branding" width="100%"></a><br><sub><b>Support</b> - Redesigned logo, links, and info</sub></td>
  </tr>
</table>

## Performance profiles

| Profile | GPU range and governor | GED / power policy | CPU behavior |
| --- | --- | --- | --- |
| Stock Balanced | Vendor-managed 265–1047 MHz, `dummy` | GED off, `coarse_demand` | Unchanged; controlled separately |
| Gaming Dynamic | 265–1047 MHz, `simple_ondemand` | GED on, `always_on` | Unchanged; controlled separately |
| Battery Saver | 265–598 MHz, `powersave` | GED off, `coarse_demand` | Unchanged; controlled separately |
| Extreme Beast | Fixed 1047 MHz, `performance`, DVFS off | GED on, `always_on` | Unchanged; controlled separately |

GPU profiles never modify CPU governors, CPU clock ranges, or CPU core state.
Vendor CPU and platform thermal services remain running in every mode. Gaming
Dynamic and Extreme Beast override the Mali cooling constraint and can still
cause extreme heat, rapid battery drain, instability, or an emergency hardware
shutdown.

Custom CPU ranges remain separate from GPU profiles and governors. While at
least one custom CPU range is active, the daemon selects Malachite's OEM
`thermal-nolimits` configuration so Xiaomi's userspace policy cannot replace an
exact lock with a lower ceiling. It keeps the thermal services alive, remembers
the configuration that was active beforehand, and restores it when the final
custom CPU range is reset.

## Installation

Install the module ZIP through KernelSU Next Manager or Magisk while Android is running, reboot, and enable Malachite Essential. The bundled APK is an ordinary user app; the privileged backend runs in the module daemon. A standalone APK does not provide hardware control. Recovery installation is not supported.

## Build from source

Required tools:

- Linux host
- Flutter SDK and revision-matched Flutter engine checkout
- Rust toolchain with `aarch64-linux-android`
- Android SDK, platform 36, build-tools, and NDK r27 or newer
- JDK 17 or newer, `ninja`, `zip`, `unzip`, and standard ELF tools

Build the pinned engine once:

```bash
rustup target add aarch64-linux-android
./tools/build-flutter-engine.sh
```

Build without touching a connected device:

```bash
MALACHITE_BUILD_ONLY=1 ./build-and-install.sh
```

Output is written under `out/release/<timestamp>/`. The build verifies
Flutter analysis, ARM64 AOT output, the restricted platform DEX adapter, APK signing, 16 KB ZIP alignment,
16 KB ELF segment alignment, and a content stamp covering the packaged Flutter
assets and ICU data. If no signing key is supplied, a stable development key is
created once under the ignored `out/signing/` directory and reused by later
local builds.

For release signing, set:

```bash
MALACHITE_KEYSTORE=/absolute/path/release.jks \
MALACHITE_KEY_ALIAS=release \
MALACHITE_KEYSTORE_PASS='store-password' \
MALACHITE_KEY_PASS='key-password' \
MALACHITE_BUILD_ONLY=1 ./build-and-install.sh
```

## KernelSU Next and Magisk module

For an existing rooted ROM, build the combined application and daemon module:

```bash
MALACHITE_KEYSTORE=/absolute/path/release.jks \
MALACHITE_KEY_ALIAS=release \
MALACHITE_KEYSTORE_PASS='store-password' \
MALACHITE_KEY_PASS='key-password' \
  ./tools/build-kernelsu-next-module.sh
```

Install the ZIP from KernelSU Next Manager or the Magisk app while Android is
running. The installer registers the bundled APK as an ordinary user app and
the module runs only the separate hardware daemon as root. No live SELinux
patch, system overlay, privileged-app conversion, or app-to-root socket rule is
used. The direct Unix transport uses `SO_PEERCRED`. ROMs that block cross-domain
Unix `connectto` use a root-privileged localhost port instead; the app first
proves from its own UID/SELinux context that low-port binding is denied, and the
daemon resolves the accepted client's UID from `/proc/net/tcp` before serving a
command. A daemon-initiated Unix path remains as a compatibility fallback.
Module Action reports which authenticated transport completed instead of
treating a root-only control-client ping as proof. The package uses `skip_mount`;
because it overlays no partition files, KernelSU does not require a metamodule.
Recovery installation is not supported.

Keep the signing key for every future module update. Android rejects an APK
update signed by a different certificate. The first release after the signing
identity reset includes a one-time migration for module installations: it tries
a normal update first and only removes/reinstalls the user application when
Android reports a certificate mismatch. Hardware profiles stored under
`/data/adb/malachite-essential` remain intact, while application-local preferences
reset once. Later releases signed by the retained key update normally.

## Repository layout

```text
android/
  kernelsu-next/        KernelSU Next and Magisk module source
  package/              Manifest and Android resources
  platform/             Minimal Android tile and Back callback adapters
docs/                   Architecture, build, and ROM maintainer documentation
runtime/
  daemon-rust/          Privileged hardware backend and control client
  flutter-engine/       Embedder header and ignored pinned engine prebuilts
  host-rust/            NativeActivity, Flutter embedder, JNI, and IPC bridge
tools/                  Engine, AOSP export, and module build scripts
ui/flutter/             Flutter AOT interface
```

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Building and verification](docs/BUILDING.md)
- [Flutter runtime pin](docs/FLUTTER_RUNTIME.md)
- [Commit convention](docs/COMMITS.md)

## Credits

- **[NEESCHAL-3](https://github.com/NEESCHAL-3/Rodin-Essential)** — Original `Rodin-Essential` codebase, hardware-control suite, and EVONIX bypass interface.
- **[Chandan977808](https://github.com/Chandan977808/Duchamp-Essential)** — `Duchamp-Essential` updated Game Monitor, Audio Hub, and UI polish.
- **[chainonyourdoor](https://github.com/chainonyourdoor/LuminaireKernel-6.1)** — `LuminaireKernel-6.1` used with Malachite Essential.

## License

Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE).
