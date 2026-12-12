# Wooting NKRO Switch

Use **Fn + F10** to switch your Wooting 80HE between **NKRO (N-key rollover)** and **6KRO (Compatibility Mode)** on Windows. This shortcut requires a custom F24 mapping and the calibrated utility running in the system tray. You can also switch modes from the tray menu without mapping a key.

**[Download the x64 installer](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/download/v2.1.4-beta/Wooting-NKRO-Switch-2.1.4-beta-x64.msi)** · [Release notes and checksum](https://github.com/h4nc0/Wooting-NKRO-Switch/releases/tag/v2.1.4-beta) · [한국어 안내](README.ko.md)

This unofficial **2.1.4 beta** is independent of Wooting. The installer is unsigned.

<a id="how-to-toggle-nkro-with-fn--f10"></a>

## Wooting NKRO keyboard shortcut setup

1. [Install the utility](#install-on-windows-10-or-11-x64) and [calibrate your keyboard](#how-to-switch-wooting-compatibility-mode-on-or-off).
2. In [Wootility](https://wootility.io/), open the **Fn layer** and assign **F24** to **F10**. Leave the base layer unchanged so F10 still works normally.
3. Close Wootility and keep Wooting NKRO Switch running. Press **Fn + F10** once and wait for the keyboard to reconnect. The tray icon turns green for NKRO or orange for 6KRO.

The utility listens for **F24** globally. You can map another key to F24 instead. If the tray menu works but the shortcut does nothing, check the active layer and whether another app is using F24.

<img src="tray-modes.png" alt="Wooting 80HE tray icons for NKRO in green and 6KRO Compatibility Mode in orange" width="580">

## Install on Windows 10 or 11 (x64)

1. Use a Windows 10 or 11 x64 PC with .NET Framework 4.8 and a supported Wooting keyboard. Have [Wootility](https://wootility.io/) available for initial setup. The 80HE is the reference model. Model detection alone does not guarantee firmware compatibility.
2. Exit the tray app before installing. If you already use the MSI, leave its sign-in setting as it is. If you are switching from a **working portable copy**, turn off startup in that copy before exiting it, then enable startup in the installed app if desired.
3. Download the **.msi** under **Assets**. The package is unsigned. Check the source and SHA-256 before opening it. If Windows or your organization blocks installation, stop and check with your administrator.
4. Double-click the MSI and choose **Install**. It installs for your Windows account in `%LOCALAPPDATA%\NKRO\`. Open **Wooting NKRO Switch** from Start. The installer leaves other copies and your Downloads folder alone.

To verify the download, open PowerShell in the download folder and run this command. Compare the entire hash with `SHA256SUMS.txt` from the same release.

```powershell
Get-FileHash .\Wooting-NKRO-Switch-2.1.4-beta-x64.msi -Algorithm SHA256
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

## Troubleshooting

- **Missing icon** — check the hidden tray icons and launch the app from Start. Only one instance can run in a Windows session.
- **Switching inactive** — check the cable, refresh, then verify the setting in Wootility. Recalibrate if prompted. If unsupported, use Wootility directly.
- **Wrong mode after cancellation** — check the current setting in Wootility. Calibration can leave the keyboard in the last selected mode.
- **Reporting a problem** — include the keyboard model, firmware, Windows version and steps to reproduce. Review **Copy diagnostics** for device identifiers and private details before posting to a public issue.

## Update or remove

Choose **Exit** in the tray and run the new MSI under the same Windows account. You can upgrade directly from 2.1.1. The installer keeps the same folder and replaces the old version. You do not need to uninstall first.

### What happens to startup?

- A new installation starts with sign-in off. An upgrade preserves the existing setting. The checkbox recognizes both the app’s Startup folder shortcut and its older registry entry.
- Setup keeps a valid shortcut and removes duplicate tray commands for the same installation. If only the older registry entry is active, setup verifies the replacement shortcut before removing that entry. Windows startup restrictions take priority.
- Setup removes broken entries only when the name, executable and `/tray` argument match and the old target is missing on a local fixed drive. A broken entry alone never turns on startup. Other live copies, custom commands and inaccessible locations are left alone.
- If Windows disabled the app, use **Settings > Apps > Startup** to enable it. If an old portable copy still exists, turn off startup in that copy before enabling it here.

### Uninstall

Choose **Exit** in the tray. Open **Settings > Apps**, find **Wooting NKRO Switch** and choose **Uninstall**. The uninstaller removes the sign-in entries that point to the installed app. Keyboard configuration and calibration data under `%LOCALAPPDATA%\Wooting-NKRO-Switch\v2` are retained. Uninstalling does not reset the keyboard. Restore the desired mode in Wootility if needed.

## Build and test

The x64 app is precompiled. [Startup.cs](Startup.cs) contains the sign-in logic used by the app and the installer. The rest of the app source is private. `Build.ps1` checks the app hash, compiles the startup helper and builds the MSI with Windows Installer and MakeCab. `build_icons.py` documents the earlier 2.1.1 icons.

```powershell
.\Build.ps1
.\Test-Package.ps1
```

Use 64-bit PowerShell on Windows. Outputs are written to `dist`. Each build has a fresh package code and checksum. The application hash is pinned in the build script. See [testing notes](TESTING.md) for clean-machine testing.
