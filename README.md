# Malachite Essential

An unofficial hardware-control app for the **POCO X7 (`malachite`)**, based on [Rodin Essential](https://github.com/NEESCHAL-3/Rodin-Essential) by NEESCHAL-3. It is not supported by the original author.

> **Work in progress.** It runs as root and writes to hardware. Use it at your own risk and back up first.

## Device

- SoC: MediaTek Dimensity 7300-Ultra
- CPU: 4× Cortex-A55 (up to 2.0 GHz) and 4× Cortex-A78 (up to 2.5 GHz)
- GPU: Mali-G615 MC2, 265–1047 MHz

## Status

| Feature | State |
| --- | --- |
| Live CPU, GPU, memory and battery readings | Working |
| I/O scheduler, swappiness, ZRAM | Working |
| CPU frequency limits | Working |
| GPU Battery Saver and Extreme Beast | Working |
| GPU Stock Balanced and Gaming Dynamic | Working |
| Core on/off, charging, display, touch | Not ported |
| Restoring settings after reboot | Disabled |

Some screens from the original app may still appear even though the feature is not ported.

## Heat warning

Custom CPU limits, Gaming Dynamic and Extreme Beast lift Xiaomi's thermal limits. Charger and battery cooling are left alone. Watch the temperature. A reboot returns to the ROM defaults.

## Install

1. Back up `boot`, `init_boot`, `vendor_boot` and your files.
2. Open **Actions**, pick the latest successful run and download the `malachite-readonly` artifact. The name is historical.
3. Extract it once, flash the zip inside with your root manager, then reboot.

If the phone does not boot properly, use your root manager's safe mode to disable modules.

## License

Apache 2.0, as the original project. See [LICENSE](LICENSE). This version modifies the original code.
