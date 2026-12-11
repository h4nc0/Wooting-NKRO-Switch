# Wooting NKRO Switch

Toggle **NKRO (N-key rollover)** and **6KRO (Compatibility Mode)** on your Wooting 80HE from the Windows system tray or with a keyboard shortcut. After you calibrate with Wootility, you can close it and use the tray icon to check or change modes.

**[Download the x64 installer](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/download/v2.1.1-beta/Wooting-NKRO-Switch-2.1.1-beta-x64.msi)** · [Release notes and checksum](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/tag/v2.1.1-beta) · [한국어 안내](README.ko.md)

<img src="tray-modes.png" alt="Wooting 80HE tray icons for NKRO in green and 6KRO Compatibility Mode in orange" width="580">

This unofficial **2.1.1 beta** is independent of Wooting. The installer is unsigned.

## Install on Windows 10 or 11 (x64)

1. Use a Windows 10 or 11 x64 PC with .NET Framework 4.8 and a supported Wooting keyboard. Have [Wootility](https://wootility.io/) available for initial setup. The 80HE is the reference model. Model detection alone does not guarantee firmware compatibility.
2. If you use a portable copy, turn off **Start in the tray when I sign in** in that copy, then choose **Exit** in its tray menu. Close other instances before installing.
3. Download the **.msi** under **Assets**. The package is unsigned. Check the source and SHA-256 before opening it. If Windows or your organization blocks installation, stop and check with your administrator.
4. Double-click the MSI and choose **Install**. It installs for your Windows account in `%LOCALAPPDATA%\NKRO\`. Open **Wooting NKRO Switch** from Start. The installer leaves other copies and your Downloads folder alone.

To verify the download, open PowerShell in the download folder and run this command. Compare the entire hash with `SHA256SUMS.txt` from the same release.

```powershell
Get-FileHash .\Wooting-NKRO-Switch-2.1.1-beta-x64.msi -Algorithm SHA256
```

## How to switch Wooting Compatibility Mode on or off

1. Connect the keyboard by USB. Select it in the utility. Click **Refresh** if it is missing.
2. Open the same keyboard in Wootility. Click **Calibrate** in the utility. Follow the two prompts in the order shown. **Compatibility Mode ON means NKRO OFF**, and vice versa. Wait for the keyboard to reconnect and the display to update after each change.
3. Close Wootility when calibration completes. Choose **NKRO ON** or **NKRO OFF** in the window or tray menu. Allow the keyboard to reconnect before making another change. Avoid switching while active input is essential.
4. Select **Start in the tray when I sign in** if desired. **Hide to tray** keeps the utility running. **Exit** closes it.

| Tray icon | Meaning |
| --- | --- |
| Green NKRO | N-key rollover enabled |
| Orange 6KRO | NKRO disabled, Compatibility Mode enabled |
| Gray NKRO | Current state unknown. Check connection and calibration. |

### How to toggle NKRO with Fn + F10

In Wootility, open the Fn layer and assign **F24** to the **F10** key. Close Wootility and press **Fn + F10** while the utility is running. The tray icon changes when the keyboard reconnects. The utility listens for F24 globally, so you can also assign F24 to a different key. If the shortcut is unavailable, check whether another app is using F24.

## Troubleshooting

- **Missing icon** — check the hidden tray icons and launch the app from Start. Only one instance can run in a Windows session.
- **Switching inactive** — check the cable, refresh, then verify the setting in Wootility. Recalibrate if prompted. If unsupported, use Wootility directly.
- **Wrong mode after cancellation** — check the current setting in Wootility. Calibration can leave the keyboard in the last selected mode.
- **Reporting a problem** — include the keyboard model, firmware, Windows version and steps to reproduce. Review **Copy diagnostics** for device identifiers and private details before posting to a public issue.

## Update or remove

Exit the app first. Install a newer MSI to update. To uninstall, open **Settings > Apps**, find **Wooting NKRO Switch** and choose **Uninstall**. Keyboard configuration and calibration data under `%LOCALAPPDATA%\Wooting-NKRO-Switch\v2` are retained. Uninstalling does not reset the keyboard. Restore the desired mode in Wootility if needed.

## Build and test

This repository packages the precompiled x64 application. The original application C# source is not included. `Build.ps1` creates the MSI using Windows Installer and MakeCab. `build_icons.py` documents the separate icon generation step for the original, unmodified 2.1.1 binary. It is not needed to build the MSI.

```powershell
.\Build.ps1
.\Test-Package.ps1
```

Use 64-bit PowerShell on Windows. Outputs are written to `dist`. Each build has a fresh package code and checksum. The application hash is pinned in the build script. See [testing notes](TESTING.md) for clean-machine testing.
