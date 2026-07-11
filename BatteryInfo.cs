// BatteryInfo.cs
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.IO;
using System.Linq;

class BatteryInfo
{
    public double Percent { get; set; }
    public string Status { get; set; }
    public bool PowerPlugged { get; set; }
    public int TimeRemainingMinutes { get; set; }

    public static BatteryInfo GetBattery()
    {
        if (RuntimeInformation.IsOSPlatform(OSPlatform.Windows))
            return GetBatteryWindows();
        else if (RuntimeInformation.IsOSPlatform(OSPlatform.Linux))
            return GetBatteryLinux();
        else if (RuntimeInformation.IsOSPlatform(OSPlatform.OSX))
            return GetBatteryMac();
        else
            return null;
    }

    static BatteryInfo GetBatteryWindows()
    {
        var info = new BatteryInfo();
        try
        {
            var psi = new ProcessStartInfo
            {
                FileName = "wmic",
                Arguments = "path Win32_Battery get EstimatedChargeRemaining,Status,EstimatedRunTime",
                RedirectStandardOutput = true,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (var p = Process.Start(psi))
            {
                p.WaitForExit();
                var output = p.StandardOutput.ReadToEnd();
                var lines = output.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
                foreach (var line in lines.Skip(1))
                {
                    var parts = line.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                    if (parts.Length >= 1)
                        double.TryParse(parts[0], out info.Percent);
                    if (parts.Length >= 2)
                    {
                        int statusCode;
                        if (int.TryParse(parts[1], out statusCode))
                        {
                            info.Status = statusCode switch
                            {
                                1 => "discharging",
                                2 => "charging",
                                3 => "full",
                                _ => "unknown"
                            };
                        }
                    }
                    if (parts.Length >= 3)
                    {
                        int minutes;
                        if (int.TryParse(parts[2], out minutes))
                            info.TimeRemainingMinutes = minutes;
                    }
                }
                info.PowerPlugged = info.Status == "charging" || info.Status == "full";
            }
        }
        catch { }
        return info;
    }

    static BatteryInfo GetBatteryLinux()
    {
        var info = new BatteryInfo();
        string basePath = "/sys/class/power_supply/BAT0";
        if (!Directory.Exists(basePath))
            return null;
        string ReadFile(string name)
        {
            try { return File.ReadAllText(Path.Combine(basePath, name)).Trim(); }
            catch { return null; }
        }
        var status = ReadFile("status")?.ToLower();
        info.Status = status;
        info.PowerPlugged = status == "charging" || status == "full";
        var energyNow = ReadFile("energy_now");
        var energyFull = ReadFile("energy_full");
        if (energyNow != null && energyFull != null)
        {
            if (double.TryParse(energyNow, out var now) && double.TryParse(energyFull, out var full) && full > 0)
                info.Percent = (now / full) * 100;
        }
        else
        {
            var cap = ReadFile("capacity");
            if (cap != null)
                double.TryParse(cap, out info.Percent);
        }
        return info;
    }

    static BatteryInfo GetBatteryMac()
    {
        var info = new BatteryInfo();
        try
        {
            var psi = new ProcessStartInfo
            {
                FileName = "pmset",
                Arguments = "-g batt",
                RedirectStandardOutput = true,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (var p = Process.Start(psi))
            {
                p.WaitForExit();
                var output = p.StandardOutput.ReadToEnd();
                foreach (var line in output.Split('\n'))
                {
                    if (line.Contains("InternalBattery"))
                    {
                        // parse percent, status, time
                        var parts = line.Split(' ');
                        for (int i = 0; i < parts.Length; i++)
                        {
                            if (parts[i].Contains('%'))
                            {
                                var pct = parts[i].TrimEnd('%');
                                double.TryParse(pct, out info.Percent);
                            }
                            if (parts[i] == "charging" || parts[i] == "discharging" || parts[i] == "full")
                            {
                                info.Status = parts[i];
                                info.PowerPlugged = info.Status == "charging" || info.Status == "full";
                            }
                            if (parts[i] == "remaining" && i > 0)
                            {
                                var timeStr = parts[i - 1];
                                if (timeStr.Contains(':'))
                                {
                                    var timeParts = timeStr.Split(':');
                                    if (timeParts.Length == 2)
                                    {
                                        int h = 0, m = 0;
                                        int.TryParse(timeParts[0], out h);
                                        int.TryParse(timeParts[1], out m);
                                        info.TimeRemainingMinutes = h * 60 + m;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        catch { }
        return info;
    }

    static string FormatTime(int minutes)
    {
        if (minutes < 0) return "N/A";
        int hours = minutes / 60;
        int mins = minutes % 60;
        if (hours > 0) return $"{hours}h {mins}m";
        return $"{mins}m";
    }

    static void Display(BatteryInfo bat)
    {
        if (bat == null)
        {
            Console.WriteLine("No battery found.");
            return;
        }
        string icon = bat.Status == "charging" ? "⚡" : (bat.Status == "discharging" ? "🔋" : "✅");
        Console.WriteLine("🔋 Battery Status");
        Console.WriteLine($"  Charge: {bat.Percent:F1}%");
        Console.WriteLine($"  Status: {icon} {bat.Status}");
        if (bat.TimeRemainingMinutes > 0)
            Console.WriteLine($"  Time remaining: {FormatTime(bat.TimeRemainingMinutes)}");
    }

    static void Main(string[] args)
    {
        bool monitor = false;
        int interval = 2;
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "-monitor" || args[i] == "--monitor") monitor = true;
            else if (args[i] == "-interval" && i + 1 < args.Length)
                int.TryParse(args[++i], out interval);
        }

        if (monitor)
        {
            try
            {
                while (true)
                {
                    var bat = GetBattery();
                    Display(bat);
                    System.Threading.Thread.Sleep(interval * 1000);
                    Console.SetCursorPosition(0, Console.CursorTop - 5);
                }
            }
            catch { Console.WriteLine("\nGoodbye!"); }
        }
        else
        {
            var bat = GetBattery();
            Display(bat);
        }
    }
}
