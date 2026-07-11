🔋 Battery Info – Multi‑Language Edition

A lightweight **battery informer** that displays current charge level, charging status, remaining time, and temperature (if available).  
Supports **Linux, macOS, and Windows** – with both one‑shot and live‑monitoring modes.  
Built in **7 programming languages** – ideal for system monitoring, learning, or integration.

## ✨ Features
- **Charge level** – percentage (0‑100%).
- **Charging status** – `Charging`, `Discharging`, `Full`, `Unknown`.
- **Time remaining** – estimated minutes until full charge or empty (if available).
- **Temperature** – battery temperature in °C (if supported).
- **Live monitoring** – refresh every N seconds (configurable).
- **Cross‑platform** – works on Linux, macOS, and Windows.

## 🗂 Languages & Files
| Language          | File                 |
|-------------------|----------------------|
| Python            | `battery_info.py`    |
| Go                | `battery_info.go`    |
| JavaScript (Node) | `battery_info.js`    |
| C#                | `BatteryInfo.cs`     |
| Java              | `BatteryInfo.java`   |
| Ruby              | `battery_info.rb`    |
| Swift             | `battery_info.swift` |

## 🚀 How to Run
Each file is standalone – run it with the appropriate interpreter/compiler.  
Dependencies may be required (see per‑language notes).

| Language | Command |
|----------|---------|
| Python   | `python battery_info.py [--monitor] [--interval N]` |
| Go       | `go run battery_info.go [-monitor] [-interval N]` |
| JavaScript | `node battery_info.js [--monitor] [--interval N]` |
| C#       | `dotnet run` (or compile and run) `BatteryInfo.exe [-monitor] [-interval N]` |
| Java     | `javac BatteryInfo.java && java BatteryInfo [-monitor] [-interval N]` |
| Ruby     | `ruby battery_info.rb [--monitor] [--interval N]` |
| Swift    | `swift battery_info.swift [-monitor] [-interval N]` |

Use `--monitor` or `-m` to enable live updates, and `--interval N` to set refresh seconds (default 2).

## 📊 Example Output
🔋 Battery Status
Charge: 78.5%
Status: Discharging
Time remaining: 2h 15m
Temperature: 28.3°C

text

## 🔧 Dependencies
- **Python**: `psutil` (`pip install psutil`) – optional; falls back to system files.
- **Go**: `github.com/shirou/gopsutil/v3` (`go get`) – optional; falls back to system commands.
- **JavaScript**: `systeminformation` (`npm install systeminformation`) – required.
- **C#**: no external dependencies (uses WMI on Windows, system files on Linux/macOS).
- **Java**: no external dependencies (uses `Runtime.exec` for system commands).
- **Ruby**: no external gems (uses system commands).
- **Swift**: no external dependencies (uses IOKit on macOS, system files on Linux).

## 🤝 Contributing
Add support for more battery metrics (cycle count, health) – PRs welcome!

## 📜 License
MIT – use freely.
