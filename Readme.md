# tzroller

**tzroller** is a Magisk module that automatically fetches the latest [IANA tzdata](https://www.iana.org/time-zones), compiles it, and installs it on your Android device.

## Features

- Automatically downloads the latest IANA timezone database
- Compiles tzdata into Android-compatible format
- Installs updated time zone definitions system-wide via Magisk
- Keeps your Android device's time zone data in sync with upstream

## Requirements

- Rooted Android device with [Magisk](https://topjohnwu.github.io/Magisk/) installed
- Internet connection  
**Note for users in Iran 🇮🇷:** Accessing the IANA tzdata server requires a **VPN**.

## Installation

1. Go to the [Releases](https://github.com/Sina-Ghaderi/tzroller/releases) section of this repository.
2. Download the latest `tzroller.zip` file.
3. Open the Magisk app.
4. Navigate to **Modules** > **Install from storage**.
5. Select the downloaded ZIP file.
6. Reboot your device.

## How It Works

1. On installation or update, the module downloads the latest tzdata from IANA.
2. It compiles the tzdata using `zic` (zone information compiler).
3. The official ICU time zone resources for the same version are downloaded from [unicode-org/icu-data](https://github.com/unicode-org/icu-data) (Android 11 and above).
4. On Android 10 and above, `post-fs-data.sh` bind mounts the new files over the tzdata APEX at boot. A copy is also overlaid on `/system/usr/share/zoneinfo`.
5. Reboot, and Android uses the updated time zone definitions without a system update.

## Notes

- The system partition and APEX files are never modified, disabling the module restores the original data.
- Supports flattened and packaged APEX, on arm, arm64, x86 and x64.
- ICU data is not updated on Android 10 and below.
- To update the data manually, simply re-install the module.
- `build-zic.sh` rebuilds the `zic` binaries from source.

## Disclaimer

Use at your own risk. While the module is designed to be safe and non-destructive, modifying system behavior always carries some risk. Make sure to have a backup before making changes.

## License

MIT License

---

Feel free to contribute or open issues for bugs and suggestions.
