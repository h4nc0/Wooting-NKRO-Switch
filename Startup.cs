using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;
using Microsoft.Win32;

// Read a shortcut without resolving it, executing its target or writing it back.
internal static class StartupLink
{
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
    class ShellLink { }

    [ComImport, Guid("000214F9-0000-0000-C000-000000000046"),
     InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellLinkW
    {
        void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, int size, IntPtr find, uint flags);
        void GetIDList(out IntPtr id);
        void SetIDList(IntPtr id);
        void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder text, int size);
        void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string text);
        void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, int size);
        void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string path);
        void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder text, int size);
        void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string text);
        void GetHotkey(out short hotkey);
        void SetHotkey(short hotkey);
        void GetShowCmd(out int cmd);
        void SetShowCmd(int cmd);
        void GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, int size, out int index);
        void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string path, int index);
        void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string path, uint reserved);
        void Resolve(IntPtr owner, uint flags);
        void SetPath([MarshalAs(UnmanagedType.LPWStr)] string path);
    }

    // null = absent, empty = present but not our simple tray shortcut.
    internal static string TrayPath(string file)
    {
        try {
            var attr = File.GetAttributes(file);
            if ((attr & (FileAttributes.Directory | FileAttributes.ReparsePoint)) != 0) return "";
        } catch (FileNotFoundException) { return null; }
          catch (DirectoryNotFoundException) { return null; }

        var shortcut = (IShellLinkW)new ShellLink();
        try {
            ((IPersistFile)shortcut).Load(file, 0);
            var target = new StringBuilder(32768);
            var args = new StringBuilder(32768);
            shortcut.GetPath(target, target.Capacity, IntPtr.Zero, 4); // SLGP_RAWPATH
            shortcut.GetArguments(args, args.Capacity);
            if (args.ToString().Trim() != "/tray") return "";
            return Environment.ExpandEnvironmentVariables(target.ToString());
        } catch (COMException) {
            return ""; // Keep damaged links, advertised shortcuts and formats we cannot parse.
        } finally { Marshal.FinalReleaseComObject(shortcut); }
    }

    internal static bool? Matches(string file, string exe)
    {
        string path = TrayPath(file);
        return path == null ? (bool?)null : String.Equals(path, exe, StringComparison.OrdinalIgnoreCase);
    }

    internal static void Create(string file, string exe, string args)
    {
        string parent = Path.GetDirectoryName(file);
        Directory.CreateDirectory(parent);
        string temp = Path.Combine(parent, Guid.NewGuid().ToString("N") + ".tmp");
        var shortcut = (IShellLinkW)new ShellLink();
        try {
            shortcut.SetPath(exe);
            shortcut.SetWorkingDirectory(Path.GetDirectoryName(exe));
            shortcut.SetArguments(args);
            shortcut.SetDescription(StartupSettings.Name);
            ((IPersistFile)shortcut).Save(temp, true);
            File.Move(temp, file); // Never overwrite a pre-existing or concurrently created shortcut.
        } finally {
            Marshal.FinalReleaseComObject(shortcut);
            if (File.Exists(temp)) File.Delete(temp);
        }
    }
}

internal sealed class StartupState
{
    internal bool? Link, LinkAllowed, RunAllowed;
    internal string Command, MissingTarget, LinkTarget, MissingLink;
    internal bool OwnRun, Enabled, Uncertain;
    internal bool Configured { get { return Link == true || OwnRun; } }
    internal bool CanClean { get { return Link == true && Enabled && MissingTarget != null; } }
}

internal sealed class StartupSettings
{
    internal const string Name = "Wooting NKRO Switch";
    internal const string FileName = "Wooting-NKRO-Switch.exe";
    internal static string StartupFolder {
        get { return Environment.GetFolderPath(Environment.SpecialFolder.Startup,
            Environment.SpecialFolderOption.DoNotVerify); }
    }
    internal static string InstalledPath {
        get {
            var root = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            if (String.IsNullOrEmpty(root)) throw new IOException("Local AppData is unavailable.");
            return Path.Combine(root, "NKRO", FileName);
        }
    }
    const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string Approved = @"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\";
    internal const string Changed = "The startup entry changed. Refresh and try again.";
    internal const string Disabled = "Windows has disabled startup for this app. Enable it in Settings > Apps > Startup.";
    internal const string Unknown = "Couldn't verify the Windows startup setting. Check Settings > Apps > Startup.";
    readonly string exe, link;
    // Tests supply an isolated Startup directory and an in-memory Run value.
    internal Func<string> ReadRun = ReadCommand;
    internal Action<string> RemoveRun = RemoveCommand;
    internal Func<bool,bool?> IsAllowed = ReadApproval;

    internal StartupSettings(string executable, string folder)
    {
        if (String.IsNullOrEmpty(folder) || !Path.IsPathRooted(folder))
            throw new IOException("Windows could not locate your Startup folder.");
        exe = Path.GetFullPath(executable);
        link = Path.Combine(folder, Name + ".lnk");
    }

    static string ReadCommand()
    {
        using (var key = Registry.CurrentUser.OpenSubKey(Run)) {
            if (key == null) return null;
            object value = key.GetValue(Name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
            if (value == null) return null;
            // The utility only wrote REG_SZ. Never adopt another registry type.
            return key.GetValueKind(Name) == RegistryValueKind.String ? (string)value : "<unrecognized>";
        }
    }

    static void RemoveCommand(string expected)
    {
        using (var key = Registry.CurrentUser.OpenSubKey(Run, true)) {
            if (key == null || String.IsNullOrEmpty(expected) ||
                !Object.Equals(key.GetValue(Name, null, RegistryValueOptions.DoNotExpandEnvironmentNames), expected) ||
                key.GetValueKind(Name) != RegistryValueKind.String)
                throw new IOException(Changed);
            key.DeleteValue(Name);
        }
    }

    // Explorer owns these overrides. Read known states only and leave them untouched.
    internal static bool? Approval(object raw)
    {
        if (raw == null) return true;
        var b = raw as byte[];
        if (b == null || b.Length < 4) return null;
        switch (BitConverter.ToUInt32(b,0)) {
            case 2: case 4: case 6: return true;
            case 3: case 5: case 7: return false;
            default: return null;
        }
    }

    static bool? ReadApproval(bool folder)
    {
        using (var key = Registry.CurrentUser.OpenSubKey(Approved + (folder ? "StartupFolder" : "Run")))
            return key == null ? true : Approval(key.GetValue(folder ? Name + ".lnk" : Name));
    }

    // Recognize only a single absolute executable path followed by the utility's tray flag.
    internal static string TrayTarget(string command)
    {
        if (String.IsNullOrWhiteSpace(command)) return null;
        string s = command.Trim();
        if (s.Length <= 5 || !s.EndsWith("/tray", StringComparison.Ordinal) ||
            !Char.IsWhiteSpace(s[s.Length-6])) return null;
        string path = s.Substring(0, s.Length-5).TrimEnd();
        if (path.Length >= 2 && path[0] == '"' && path[path.Length-1] == '"')
            path = path.Substring(1,path.Length-2);
        else if (path.IndexOfAny(new[]{' ', '\t'}) != -1) return null;
        if (path.Length < 4 || path[1] != ':' || path[2] != '\\' ||
            path.IndexOfAny(Path.GetInvalidPathChars()) != -1 || path.IndexOf(':',2) >= 0) return null;
        return path;
    }

    static bool MissingLocalCopy(string path)
    {
        // A disconnected drive, inaccessible file or unknown command is never a cleanup candidate.
        if (path == null || path.Length < 4 || path[1] != ':' || path[2] != '\\' ||
            path.IndexOf(':',2) >= 0 || path.IndexOfAny(new[]{'*','?','/','%'}) >= 0 ||
            !path.EndsWith(@"\" + FileName, StringComparison.OrdinalIgnoreCase))
            return false;
        try {
            if (Path.GetFullPath(path) != path) return false;
            string part = Path.GetPathRoot(path);
            var drive = new DriveInfo(part);
            if (drive.DriveType != DriveType.Fixed || !drive.IsReady || !Directory.Exists(part)) return false;
            // An entire portable folder may have been removed. Walk from a
            // known local root, never through a junction or cloud placeholder.
            string[] names = path.Substring(part.Length).Split('\\');
            foreach (string name in names)
                if (name.Length == 0 || name.TrimEnd(' ','.') != name) return false;
            for (int n = 0; n < names.Length; n++) {
                part = Path.Combine(part,names[n]);
                FileAttributes attr;
                try { attr = File.GetAttributes(part); }
                catch (FileNotFoundException) { return true; }
                catch (DirectoryNotFoundException) { return true; }
                if ((attr & (FileAttributes.ReparsePoint | FileAttributes.Offline)) != 0 ||
                    (attr & FileAttributes.Directory) == 0) return false;
            }
        } catch (Exception) { return false; }
        return false;
    }

    internal StartupState Inspect()
    {
        var result = new StartupState();
        result.LinkTarget = StartupLink.TrayPath(link);
        if (result.LinkTarget != null) {
            result.Link = String.Equals(result.LinkTarget,exe,StringComparison.OrdinalIgnoreCase);
            if (result.Link == false && MissingLocalCopy(result.LinkTarget)) result.MissingLink = result.LinkTarget;
        }
        result.Command = ReadRun();
        string target = TrayTarget(result.Command);
        result.OwnRun = String.Equals(target, exe, StringComparison.OrdinalIgnoreCase);
        if (!result.OwnRun && MissingLocalCopy(target)) result.MissingTarget = target;
        result.LinkAllowed = result.Link == true ? IsAllowed(true) : false;
        result.RunAllowed = result.OwnRun ? IsAllowed(false) : false;
        result.Enabled = result.LinkAllowed == true || result.RunAllowed == true;
        result.Uncertain = !result.Enabled && (result.LinkAllowed == null || result.RunAllowed == null);
        return result;
    }

    void DeleteLink(string expected)
    {
        if (String.IsNullOrEmpty(expected) || StartupLink.TrayPath(link) != expected)
            throw new IOException(Changed);
        File.Delete(link);
    }

    // Only setup and the installed copy call this automatically. A clean
    // install stays off. An absent portable target is not consent to opt in.
    internal void Reconcile()
    {
        var state = Inspect();
        if (state.MissingTarget != null) {
            if (!MissingLocalCopy(state.MissingTarget)) throw new IOException(Changed);
            RemoveRun(state.Command);
            state = Inspect();
        }
        if (state.MissingLink != null) {
            if (!MissingLocalCopy(state.MissingLink)) throw new IOException(Changed);
            DeleteLink(state.MissingLink);
            state = Inspect();
        }
        if (!state.OwnRun || state.Uncertain || state.RunAllowed == null) return;
        if (state.Link == null && state.RunAllowed == true && IsAllowed(true) == true) {
            // Create, reopen and verify the replacement before retiring Run.
            // A failure or interruption can be safely retried at the next launch.
            if (ReadRun() != state.Command || IsAllowed(false) != true) throw new IOException(Changed);
            StartupLink.Create(link,exe,"/tray");
        }
        var current = Inspect();
        if (current.Link != true || current.LinkAllowed == null ||
            !current.OwnRun || current.Command != state.Command ||
            current.RunAllowed != state.RunAllowed) return;
        if (current.LinkAllowed == true || current.RunAllowed == false) {
            RemoveRun(current.Command);
        } else if (current.RunAllowed == true) {
            // Keep the working registry entry if Windows has blocked the shortcut.
            DeleteLink(current.LinkTarget);
        }
    }

    internal void Uninstall()
    {
        // Compare targets even if Windows has disabled startup or the installed
        // file has already gone. Never operate on another portable copy.
        string cmd = ReadRun();
        if (String.Equals(TrayTarget(cmd),exe,StringComparison.OrdinalIgnoreCase)) RemoveRun(cmd);
        string path = StartupLink.TrayPath(link);
        if (String.Equals(path,exe,StringComparison.OrdinalIgnoreCase)) DeleteLink(path);
    }

    internal void Set(bool enabled)
    {
        var state = Inspect();
        if (state.Uncertain) throw new IOException(Unknown);
        if (state.Enabled == enabled) return;
        if (enabled) {
            if (state.Configured) throw new IOException(Disabled);
            if (state.Link == false || (state.MissingTarget == null && state.Command != null))
                throw new IOException("Another startup entry uses this name. Turn off startup in the other copy first.");
            bool? allowed = IsAllowed(true);
            if (allowed != true) throw new IOException(allowed == null ? Unknown : Disabled);
            StartupLink.Create(link, exe, "/tray");
            if (state.MissingTarget != null && Inspect().CanClean) CleanObsolete(state.Command);
        } else {
            if (state.OwnRun) RemoveRun(state.Command);
            if (state.Link == true) DeleteLink(state.LinkTarget);
        }
        var actual = Inspect();
        if (actual.Uncertain) throw new IOException(Unknown);
        if (actual.Enabled != enabled) throw new IOException(actual.Configured && enabled ? Disabled : Changed);
    }

    internal void CleanObsolete(string confirmedCommand)
    {
        var state = Inspect();
        if (!state.CanClean || state.Command != confirmedCommand) throw new IOException(Changed);
        RemoveRun(state.Command);
    }
}

#if INSTALLER
// A small, embedded, per-user MSI commit action. No UI, device access,
// external command lines, arbitrary target paths or automatic elevation.
internal static class StartupMaintenance
{
    [STAThread]
    public static int Main(string[] args)
    {
        try {
            if (args.Length != 1) return 2;
            string path = StartupSettings.InstalledPath;
            var settings = new StartupSettings(path, StartupSettings.StartupFolder);
            if (args[0] == "install" && File.Exists(path)) settings.Reconcile();
            else if (args[0] == "remove") settings.Uninstall();
            else return 2;
            return 0;
        } catch (Exception) { return 1; }
    }
}
#endif
