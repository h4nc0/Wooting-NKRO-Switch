# Windows package checks

## Local checks without installing

Use 64-bit PowerShell on Windows with Windows Installer, MakeCab and the .NET Framework 4.8 C# compiler. Run `.\Build.ps1` and `.\Test-Package.ps1`. The second script evaluates the install, repair, upgrade removal and final uninstall conditions against the actual MSI. It checks the shared upgrade identity, package metadata, Start menu shortcut and tray icons.

[Test-Startup.cs](Test-Startup.cs) compiles with the same [Startup.cs](Startup.cs) that the MSI uses. It creates real shortcuts under a private temporary directory, with simulated registry values and Windows overrides. It covers twelve successive file replacements, the missing portable folder case, disabled and unknown Windows states, duplicate registrations, conflicting changes and unrelated commands. It never modifies the user's sign-in settings.

## Installation tests

Run `.\Test-Install.ps1 -DisposableAccount` only on a disposable Windows x64 VM with a clean account and network access. GitHub Actions runs it on an isolated Windows runner. The script downloads the original 2.1.1 beta MSI from this repository and verifies its pinned SHA-256 before executing it. It checks a direct upgrade, two consecutive major upgrades using an intermediate test-only package, a repair with startup on and off, fresh installation, a live portable copy, calibration retention and final removal. The intermediate package uses the current payload with synthetic version metadata. Never publish the test directory. No test sends keyboard commands.

## Future releases

- Update the app's three-part version and the pinned executable SHA-256. Keep the file name, installation directory, component ID and UpgradeCode stable. The build derives the ProductCode and package version from the executable. Increase the version for every release, including hotfixes.
- Include the matching startup code with the app and installer. Update both download links and release notes. Run both test stages and check the published asset job before recommending an update.
- Publish only the new version's MSI and its `SHA256SUMS.txt`. Never replace assets on an existing release.

## Manual release checklist

- Double-click the MSI. Check the current-user destination, cancel once, then install. Start the app from Windows Start.
- Test without a keyboard. Verify a gray tray icon and no unintended switching.
- On a supported device, verify each calibration step against Wootility. Close Wootility and check both tray states, F24 and USB reconnect behavior. Record the exact model and firmware.
- Check startup opt-in and opt-out, then reboot with the utility enabled. Exit and uninstall using Windows Settings. Confirm other files and calibration data remain.
- On another clean VM, test a different copy's startup command. Uninstall must not remove that entry.
- Confirm the release checksum matches the exact uploaded MSI. A rebuild has a new package identifier and hash.

The installer and application are unsigned. Passing packaging tests does not establish keyboard or firmware compatibility.
