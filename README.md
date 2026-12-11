# Wooting NKRO Switch

Switch between N-key rollover and Compatibility Mode from the Windows system tray. Check the current mode without opening Wootility. This unofficial **2.1.1 beta** targets Windows x64. It is an independent project and is not endorsed by Wooting.

**[Download the x64 installer](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/download/v2.1.1-beta/Wooting-NKRO-Switch-2.1.1-beta-x64.msi)** · [Release notes and checksum](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/tag/v2.1.1-beta) · [한국어 안내](README.ko.md)

## Install

1. Use a Windows 10 or 11 x64 PC with .NET Framework 4.8 and a supported Wooting keyboard. Have [Wootility](https://wootility.io/) available for initial setup. The 80HE is the reference model. Model detection alone does not guarantee firmware compatibility.
2. If you use a portable copy, turn off **Start in the tray when I sign in** in that copy, then choose **Exit** in its tray menu. Close other instances before installing.
3. Download the **.msi** under **Assets**. The package is unsigned. Check the source and SHA-256 before opening it. If Windows or your organization blocks installation, stop and check with your administrator.
4. Double-click the MSI and choose **Install**. It installs for your Windows account in `%LOCALAPPDATA%\NKRO\`. Open **Wooting NKRO Switch** from Start. The installer leaves other copies and your Downloads folder alone.

To verify the download, open PowerShell in the download folder and run this command. Compare the entire hash with `SHA256SUMS.txt` from the same release.

```powershell
Get-FileHash .\Wooting-NKRO-Switch-2.1.1-beta-x64.msi -Algorithm SHA256
```

## Set up your keyboard

1. Connect the keyboard by USB. Select it in the utility. Click **Refresh** if it is missing.
2. Open the same keyboard in Wootility. Click **Calibrate** in the utility. Follow the two prompts in the order shown. **Compatibility Mode ON means NKRO OFF**, and vice versa. Wait for the keyboard to reconnect and the display to update after each change.
3. Close Wootility when calibration completes. Choose **NKRO ON** or **NKRO OFF** in the window or tray menu. Allow the keyboard to reconnect before making another change. Avoid switching while active input is essential.
4. Optional shortcut — in Wootility, map the F10 key on your Fn layer to **F24**. The app listens for F24 globally while the shortcut is active. Fn + F10 works only if the keyboard sends F24. Close other apps using F24 if registration fails.
5. Select **Start in the tray when I sign in** if desired. **Hide to tray** keeps the utility running. **Exit** closes it.

| Tray icon | Meaning |
| --- | --- |
| Green NKRO | N-key rollover enabled |
| Orange 6KRO | NKRO disabled, Compatibility Mode enabled |
| Gray NKRO | Current state unknown. Check connection and calibration. |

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
