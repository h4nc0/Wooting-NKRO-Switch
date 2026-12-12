// Runs the same Startup.cs as the MSI and app. All shortcuts are confined
// to a temporary directory. The registry and Windows overrides are simulated.
using System;
using System.IO;
using System.Text;

internal sealed class StartupTests
{
    int count, removals;
    string command;
    bool? allowRun = true, allowLink = true;
    void Check(bool valid, string message)
    {
        if (!valid) throw new Exception(message);
        ++count;
    }

    void Run(string folder)
    {
        string file = Path.Combine(folder,StartupSettings.FileName);
        string otherDir = Path.Combine(folder,"Old 2.1 portable");
        string other = Path.Combine(otherDir,StartupSettings.FileName);
        string slot = Path.Combine(folder, StartupSettings.Name + ".lnk");
        string mine = "\"" + file.ToUpperInvariant() + "\"  /tray";
        string old = "\"" + other + "\" /tray";
        File.WriteAllText(file,"installed file");
        var settings = new StartupSettings(file,folder) {
            ReadRun = () => command,
            IsAllowed = link => link ? allowLink : allowRun,
            RemoveRun = expected => {
                if (command != expected) throw new IOException("Unexpected Run value");
                command = null;
                removals++;
            }
        };
        Func<string> bytes = () => Convert.ToBase64String(File.ReadAllBytes(slot));
        Action checkOff = () => Check(!File.Exists(slot) && command == null &&
            !settings.Inspect().Enabled,"Off setting lost");
        Action checkOn = () => Check(StartupLink.Matches(slot,file) == true &&
            Directory.GetFiles(folder,"*.lnk").Length == 1 && command == null &&
            settings.Inspect().Enabled,"Expected exactly one enabled shortcut");

        for (int i=0; i<4; i++) { settings.Reconcile(); checkOff(); }
        command = old;
        settings.Reconcile();
        checkOff(); // A missing portable directory alone cannot opt in.
        Directory.CreateDirectory(otherDir);
        settings.Set(true);
        string original = bytes();
        command = old;
        Check(settings.Inspect().CanClean && command == old,"Inspect modified the orphan");
        settings.Reconcile();
        checkOn();
        Check(original == bytes(),"Replaced existing shortcut during cleanup");
        command = mine;
        settings.Reconcile();
        checkOn();
        int changes = removals;
        for (int i=0; i<12; i++) {
            File.WriteAllText(file, "next release " + i);
            settings.Reconcile();
            checkOn();
            Check(bytes() == original && removals == changes,"Non-idempotent upgrade");
        }
        settings.Set(false);
        settings.Reconcile();
        checkOff();

        command = mine;
        settings.Reconcile();
        checkOn();
        settings.Uninstall();
        checkOff();
        settings.Uninstall();
        checkOff();

        // Respect overrides, including an override for a currently absent link.
        command = mine;
        allowRun = false;
        settings.Reconcile();
        Check(command == mine && !File.Exists(slot) && !settings.Inspect().Enabled,"Re-enabled disabled Run");
        allowRun = null;
        settings.Reconcile();
        Check(command == mine && settings.Inspect().Uncertain,"Changed unknown Run state");
        allowRun = true;
        allowLink = false;
        settings.Reconcile();
        Check(command == mine && !File.Exists(slot) && settings.Inspect().Enabled,"Lost working Run");
        StartupLink.Create(slot,file,"/tray");
        settings.Reconcile();
        Check(command == mine && !File.Exists(slot),"Retired the only enabled registration");
        allowLink = true;
        settings.Reconcile();
        checkOn();
        allowLink = false;
        original = bytes();
        settings.Reconcile();
        Check(bytes() == original && !settings.Inspect().Enabled && command == null,"Disabled shortcut changed");
        command = mine;
        allowRun = false;
        settings.Reconcile();
        Check(bytes() == original && !settings.Inspect().Enabled && command == null,"Disabled duplicate survived");
        allowLink = null;
        allowRun = true;
        command = mine;
        settings.Reconcile();
        Check(bytes() == original && command == mine,"Deleted ambiguous registration");
        allowLink = true;
        settings.Uninstall();
        checkOff();

        // Old .lnk targets, vanished version folders and a working legacy Run.
        StartupLink.Create(slot,other,"/tray");
        command = mine;
        settings.Reconcile();
        checkOn();
        settings.Uninstall();
        StartupLink.Create(slot,other,"/tray");
        command = old;
        Directory.Delete(otherDir);
        settings.Reconcile();
        checkOff();

        // Leave a real second copy, other executables, modified arguments,
        // unexpected formats and network paths alone, including on removal.
        Directory.CreateDirectory(otherDir);
        File.WriteAllText(other,"working portable");
        StartupLink.Create(slot,other,"/tray");
        original = bytes();
        command = old;
        settings.Reconcile();
        settings.Uninstall();
        Check(bytes() == original && command == old && File.Exists(other),"Took over another live installation");
        File.Delete(slot);
        File.Delete(other);
        Directory.Delete(otherDir);
        StartupLink.Create(slot,file,"/tray /extra");
        original = bytes();
        foreach (string foreign in new[] { mine + " /extra", old + " /extra", old.Replace("/tray","/other"),
            old.Replace(StartupSettings.FileName,"Unrelated.exe"), "unknown", "relative.exe /tray",
            @"""\\server\share\Wooting-NKRO-Switch.exe"" /tray", old.Replace("Old 2.1 portable",@"X\..\Old"),
            old.Replace("Old 2.1 portable","%Unknown%"), old.Replace("Old 2.1 portable","A*") }) {
            command = foreign;
            settings.Reconcile();
            settings.Uninstall();
            Check(bytes() == original && command == foreign,"Changed unknown launcher");
        }
        File.Delete(slot);
        File.WriteAllText(slot,"not a shell link",Encoding.UTF8);
        original = bytes();
        command = null;
        settings.Reconcile();
        settings.Uninstall();
        Check(bytes() == original,"Removed a corrupted or unsupported link");
        File.Delete(slot);

        // A conflicting update between inspection and deletion is never overwritten.
        command = mine;
        settings.RemoveRun = expected => { command = "changed concurrently"; throw new IOException("Changed"); };
        bool refused = false;
        try { settings.Reconcile(); } catch (IOException) { refused = true; }
        Check(refused && command == "changed concurrently" && StartupLink.Matches(slot,file) == true,
              "Failed migration lost the verified replacement or overwrote another entry");
        settings.Uninstall();
        Check(command == "changed concurrently" && !File.Exists(slot),"Uninstall removed another entry");
        File.Delete(file);
        Console.WriteLine("{0} isolated migration checks passed.",count);
    }

    [STAThread]
    public static int Main()
    {
        string folder = Path.Combine(Path.GetTempPath(),"NKRO upgrade " + Guid.NewGuid().ToString("N"));
        if (Directory.Exists(folder)) return 2;
        try {
            Directory.CreateDirectory(folder);
            new StartupTests().Run(folder);
            Directory.Delete(folder,false);
            return 0;
        } catch (Exception e) {
            Console.Error.WriteLine(e);
            return 1;
        }
    }
}
