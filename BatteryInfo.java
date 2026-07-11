// BatteryInfo.java
import java.io.*;
import java.util.*;
import java.lang.management.*;

public class BatteryInfo {
    private double percent;
    private String status;
    private boolean powerPlugged;
    private int timeRemainingMinutes;

    public static BatteryInfo getBattery() {
        String os = System.getProperty("os.name").toLowerCase();
        if (os.contains("win"))
            return getBatteryWindows();
        else if (os.contains("linux"))
            return getBatteryLinux();
        else if (os.contains("mac"))
            return getBatteryMac();
        else
            return null;
    }

    static BatteryInfo getBatteryWindows() {
        BatteryInfo info = new BatteryInfo();
        try {
            Process p = Runtime.getRuntime().exec("wmic path Win32_Battery get EstimatedChargeRemaining,Status,EstimatedRunTime");
            BufferedReader br = new BufferedReader(new InputStreamReader(p.getInputStream()));
            String line;
            boolean header = true;
            while ((line = br.readLine()) != null) {
                if (line.trim().isEmpty()) continue;
                if (header) { header = false; continue; }
                String[] parts = line.trim().split("\\s+");
                if (parts.length >= 1) {
                    try { info.percent = Double.parseDouble(parts[0]); } catch (NumberFormatException e) {}
                }
                if (parts.length >= 2) {
                    int statusCode = Integer.parseInt(parts[1]);
                    switch (statusCode) {
                        case 1: info.status = "discharging"; break;
                        case 2: info.status = "charging"; break;
                        case 3: info.status = "full"; break;
                        default: info.status = "unknown";
                    }
                }
                if (parts.length >= 3) {
                    try { info.timeRemainingMinutes = Integer.parseInt(parts[2]); } catch (NumberFormatException e) {}
                }
            }
            info.powerPlugged = info.status.equals("charging") || info.status.equals("full");
        } catch (Exception e) {}
        return info;
    }

    static BatteryInfo getBatteryLinux() {
        BatteryInfo info = new BatteryInfo();
        String base = "/sys/class/power_supply/BAT0";
        File dir = new File(base);
        if (!dir.exists() || !dir.isDirectory()) return null;
        String readFile(String name) {
            try {
                BufferedReader br = new BufferedReader(new FileReader(new File(base, name)));
                return br.readLine();
            } catch (IOException e) { return null; }
        }
        String status = readFile("status");
        if (status != null) {
            status = status.toLowerCase();
            info.status = status;
            info.powerPlugged = status.equals("charging") || status.equals("full");
        }
        String energyNow = readFile("energy_now");
        String energyFull = readFile("energy_full");
        if (energyNow != null && energyFull != null) {
            try {
                double now = Double.parseDouble(energyNow);
                double full = Double.parseDouble(energyFull);
                if (full > 0) info.percent = (now / full) * 100;
            } catch (NumberFormatException e) {}
        } else {
            String cap = readFile("capacity");
            if (cap != null) {
                try { info.percent = Double.parseDouble(cap); } catch (NumberFormatException e) {}
            }
        }
        return info;
    }

    static BatteryInfo getBatteryMac() {
        BatteryInfo info = new BatteryInfo();
        try {
            Process p = Runtime.getRuntime().exec("pmset -g batt");
            BufferedReader br = new BufferedReader(new InputStreamReader(p.getInputStream()));
            String line;
            while ((line = br.readLine()) != null) {
                if (line.contains("InternalBattery")) {
                    String[] parts = line.split("\\s+");
                    for (int i = 0; i < parts.length; i++) {
                        if (parts[i].contains("%")) {
                            String pct = parts[i].replace("%", "");
                            try { info.percent = Double.parseDouble(pct); } catch (NumberFormatException e) {}
                        }
                        if (parts[i].equals("charging") || parts[i].equals("discharging") || parts[i].equals("full")) {
                            info.status = parts[i];
                            info.powerPlugged = info.status.equals("charging") || info.status.equals("full");
                        }
                        if (parts[i].equals("remaining") && i > 0) {
                            String timeStr = parts[i-1];
                            if (timeStr.contains(":")) {
                                String[] tm = timeStr.split(":");
                                if (tm.length == 2) {
                                    int h = Integer.parseInt(tm[0]);
                                    int m = Integer.parseInt(tm[1]);
                                    info.timeRemainingMinutes = h * 60 + m;
                                }
                            }
                        }
                    }
                }
            }
        } catch (Exception e) {}
        return info;
    }

    static String formatTime(int minutes) {
        if (minutes < 0) return "N/A";
        int h = minutes / 60;
        int m = minutes % 60;
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    static void display(BatteryInfo bat) {
        if (bat == null) {
            System.out.println("No battery found.");
            return;
        }
        String icon = bat.status.equals("charging") ? "⚡" : (bat.status.equals("discharging") ? "🔋" : "✅");
        System.out.println("🔋 Battery Status");
        System.out.printf("  Charge: %.1f%%\n", bat.percent);
        System.out.printf("  Status: %s %s\n", icon, bat.status);
        if (bat.timeRemainingMinutes > 0)
            System.out.println("  Time remaining: " + formatTime(bat.timeRemainingMinutes));
    }

    public static void main(String[] args) {
        boolean monitor = false;
        int interval = 2;
        for (String arg : args) {
            if (arg.equals("--monitor") || arg.equals("-m")) monitor = true;
            if (arg.startsWith("--interval=")) {
                String val = arg.substring("--interval=".length());
                try { interval = Integer.parseInt(val); } catch (NumberFormatException e) {}
            }
        }

        if (monitor) {
            try {
                while (true) {
                    BatteryInfo bat = getBattery();
                    display(bat);
                    Thread.sleep(interval * 1000);
                    System.out.print("\033[F\033[F\033[F\033[F\033[F");
                }
            } catch (InterruptedException e) {
                System.out.println("\nGoodbye!");
            }
        } else {
            BatteryInfo bat = getBattery();
            display(bat);
        }
    }
}
