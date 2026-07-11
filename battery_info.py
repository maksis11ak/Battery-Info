# battery_info.py
import sys
import time
import argparse
import platform

try:
    import psutil
    HAS_PSUTIL = True
except ImportError:
    HAS_PSUTIL = False

class BatteryInfo:
    @staticmethod
    def get_battery():
        if HAS_PSUTIL:
            return psutil.sensors_battery()
        else:
            # Fallback: read system files (Linux) or use commands
            return BatteryInfo._fallback_battery()

    @staticmethod
    def _fallback_battery():
        # Simple fallback for Linux via /sys/class/power_supply/BAT0
        import os
        import re
        base = '/sys/class/power_supply/BAT0'
        if not os.path.exists(base):
            return None
        def read_file(f):
            try:
                with open(os.path.join(base, f), 'r') as fp:
                    return fp.read().strip()
            except:
                return None
        status_map = {'Charging': 'charging', 'Discharging': 'discharging', 'Full': 'full', 'Unknown': 'unknown'}
        status = read_file('status')
        status = status_map.get(status, 'unknown')
        energy_now = read_file('energy_now')
        energy_full = read_file('energy_full')
        if energy_now and energy_full:
            percent = (int(energy_now) / int(energy_full)) * 100
        else:
            percent = read_file('capacity')
            percent = int(percent) if percent else 0
        # Create a simple object with attributes
        class Battery:
            pass
        bat = Battery()
        bat.percent = percent
        bat.power_plugged = (status == 'charging' or status == 'full')
        bat.status = status
        # time remaining not easily available; we'll skip
        return bat

    @staticmethod
    def format_time(seconds):
        if not seconds or seconds < 0:
            return "N/A"
        hours = int(seconds // 3600)
        minutes = int((seconds % 3600) // 60)
        if hours > 0:
            return f"{hours}h {minutes}m"
        else:
            return f"{minutes}m"

    @staticmethod
    def display(bat, monitor=False):
        if bat is None:
            print("No battery found.")
            return
        status = bat.status if hasattr(bat, 'status') else ('Charging' if bat.power_plugged else 'Discharging')
        if status == 'charging':
            status_icon = "⚡"
        elif status == 'discharging':
            status_icon = "🔋"
        else:
            status_icon = "✅"
        print(f"🔋 Battery Status")
        print(f"  Charge: {bat.percent:.1f}%")
        print(f"  Status: {status_icon} {status.capitalize()}")
        # Time remaining (if available)
        if hasattr(bat, 'secsleft') and bat.secsleft != -1:
            time_str = BatteryInfo.format_time(bat.secsleft)
            print(f"  Time remaining: {time_str}")
        # Temperature (not available in psutil)
        # could read from system, skip for now

def main():
    parser = argparse.ArgumentParser(description='Battery Info')
    parser.add_argument('-m', '--monitor', action='store_true', help='Monitor mode (live updates)')
    parser.add_argument('-i', '--interval', type=int, default=2, help='Update interval in seconds (default: 2)')
    args = parser.parse_args()

    if args.monitor:
        try:
            while True:
                bat = BatteryInfo.get_battery()
                BatteryInfo.display(bat, monitor=True)
                time.sleep(args.interval)
                # Clear screen (optional)
                sys.stdout.write("\033[F" * 5)  # move cursor up 5 lines
        except KeyboardInterrupt:
            print("\nGoodbye!")
    else:
        bat = BatteryInfo.get_battery()
        BatteryInfo.display(bat)

if __name__ == '__main__':
    main()
