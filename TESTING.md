# Windows package checks

Run `.\Build.ps1` and `.\Test-Package.ps1` in 64-bit PowerShell on Windows with Windows Installer available. The second script checks the MSI without installing the application. MakeCab, the Windows Installer COM interface and .NET Framework are required.

For a full install test, use a **disposable Windows x64 VM** with a fresh user account. Run `.\Test-Install.ps1 -DisposableAccount`. The script installs and removes the MSI, checks the application hash and shortcut, simulates the app's sign-in setting and verifies that an unrelated file survives uninstall. It never sends keyboard commands. Do not run it in an everyday account.

## Manual release checklist

- Double-click the MSI. Check the current-user destination, cancel once, then install. Start the app from Windows Start.
- Test without a keyboard. Verify a gray tray icon and no unintended switching.
- On a supported device, verify each calibration step against Wootility. Close Wootility and check both tray states, F24 and USB reconnect behavior. Record the exact model and firmware.
- Check startup opt-in and opt-out, then reboot with the utility enabled. Exit and uninstall using Windows Settings. Confirm other files and calibration data remain.
- On another clean VM, test a different copy's startup command. Uninstall must not remove that entry.
- Confirm the release checksum matches the exact uploaded MSI. A rebuild has a new package identifier and hash.

The installer and application are unsigned. Passing packaging tests does not establish keyboard or firmware compatibility.
