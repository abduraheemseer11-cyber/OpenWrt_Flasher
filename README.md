# UISP Mobile — Independent Ubiquiti Field Toolkit

An independent Flutter project inspired by the publicly described workflows and the uploaded UISP APK's static package contents. It is **not** Ubiquiti's application, does not contain Ubiquiti source code, and is not affiliated with Ubiquiti.

## APK inspection notes

The uploaded APK was inspected as an Android package. Static strings/classes show implementation areas including:
- package/application identifier `com.ubnt.umobile`;
- BLE discovery and Bluetooth GATT APIs;
- local device/network management and UISP controller/cloud API code;
- device recovery workflow classes (`DeviceRecoveryAction`, `RecoveryFirmwareUpgradeVM`);
- TFTP client classes and firmware recovery error/success states;
- CRM/contact, cloud controller, device configuration and monitoring-related modules.

An APK is compiled software, not the original project source. Static inspection can identify modules and strings but cannot reproduce private source, proprietary protocols, UI logic, or all runtime behavior. This project therefore provides an independent implementation foundation rather than a binary clone.

## Current project modules

- **Dashboard:** quick entry points to field workflows.
- **Bluetooth discovery:** BLE scan with Android runtime permissions. Device-specific GATT setup is not yet implemented.
- **Recovery:** choose a firmware file from Android device storage, set the recovery IP, run a harmless TFTP read probe, then upload the selected file with TFTP WRQ/DATA/ACK flow. The selected file's basename is used as the remote filename.
- **UISP Controller:** HTTPS/API-token connection test and a basic API request. Confirm the exact endpoint and auth header in your UISP instance's `/nms/api-docs/`.
- **Security:** API token stored using Android secure storage.

## Recovery workflow

1. Connect the phone to the device's recovery Ethernet/Wi-Fi network. The phone must have network reachability to the device. Some recovery workflows require manually assigning a static IP to the phone; configure this in Android network settings if needed.
2. Enter the device's recovery IP. Ubiquiti's published UISP-device recovery instructions describe `192.168.1.20/24` for the listed UISP device recovery procedure. **This is not a universal address for every Ubiquiti product.**
3. Tap **Detect recovery mode**. The app sends a TFTP Read Request for a deliberately nonexistent probe filename. A TFTP error/data response indicates a TFTP service answered; a timeout is inconclusive because some bootloaders may ignore read requests.
4. Select the exact recovery image from the phone using Android's file picker.
5. Verify the exact model, hardware revision, and recovery-image requirements. Then explicitly confirm and upload.
6. Wait for the device's recovery/reboot cycle. A completed TFTP transfer does not prove that the image was accepted or that recovery succeeded.

### Important compatibility warning

TFTP recovery behavior, IP address, expected remote filename, image format, block size/options, and bootloader behavior differ by product and hardware revision. The generic uploader is not a universal recovery implementation. Do not use it on a device until its official recovery instructions confirm TFTP WRQ compatibility and the correct image. A wrong image can brick hardware.

## Build with GitHub Actions

1. Upload the repository contents to GitHub.
2. Open **Actions**.
3. Run **Build UISP Mobile** (or push to `main`/`master`).
4. Download the `UISP-Mobile-Android` artifact.

The workflow installs Flutter, resolves packages, runs `flutter analyze`, and builds a release APK.

## Known limitations — do not mistake these for completed features

- BLE scanning is implemented; vendor-specific provisioning, Bluetooth GATT services, setup wizard and alignment telemetry still need device protocol work.
- Recovery has a phone file picker, TFTP service probe and TFTP upload. The probe may return a false negative for bootloaders that ignore RRQ. It does not identify the model or validate firmware compatibility.
- UISP controller integration is a starter API connection view, not full UISP Network API coverage.
- Device inventory, live performance metrics, wireless alignment, outage/event views, full local LAN discovery, device configuration, UISP Key enrollment and SSO are not fully implemented.
- iOS is not currently configured; this repository builds Android only.
- The app has not been built or tested against physical Ubiquiti recovery hardware in this environment.

## Requirements

- Flutter stable / Dart 3.3+
- Android Studio or GitHub Actions
- Android 8.0+ is the intended minimum (verify Gradle `minSdk` before release)
- Network permissions and Bluetooth permissions are declared in the Android manifest

## Legal

UISP and Ubiquiti are trademarks of Ubiquiti Inc. This independent project uses the name only to describe compatibility/intended integration. Do not redistribute Ubiquiti's proprietary APK, assets, source, or firmware without permission.
