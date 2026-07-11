// battery_info.go
package main

import (
	"flag"
	"fmt"
	"os"
	"os/exec"
	"runtime"
	"strconv"
	"strings"
	"time"
)

type Battery struct {
	Percent     float64
	Status      string // "charging", "discharging", "full", "unknown"
	PowerPlugged bool
	SecsLeft    int64 // -1 if unknown
}

func getBattery() (*Battery, error) {
	switch runtime.GOOS {
	case "linux":
		return getBatteryLinux()
	case "darwin":
		return getBatteryDarwin()
	case "windows":
		return getBatteryWindows()
	default:
		return nil, fmt.Errorf("unsupported OS")
	}
}

func getBatteryLinux() (*Battery, error) {
	base := "/sys/class/power_supply/BAT0"
	if _, err := os.Stat(base); os.IsNotExist(err) {
		return nil, fmt.Errorf("no battery found")
	}
	readFile := func(name string) string {
		data, err := os.ReadFile(base + "/" + name)
		if err != nil {
			return ""
		}
		return strings.TrimSpace(string(data))
	}
	status := readFile("status")
	statusMap := map[string]string{
		"Charging":   "charging",
		"Discharging": "discharging",
		"Full":       "full",
		"Unknown":    "unknown",
	}
	status = statusMap[status]
	energyNow := readFile("energy_now")
	energyFull := readFile("energy_full")
	var percent float64
	if energyNow != "" && energyFull != "" {
		now, _ := strconv.ParseFloat(energyNow, 64)
		full, _ := strconv.ParseFloat(energyFull, 64)
		if full > 0 {
			percent = (now / full) * 100
		}
	} else {
		cap := readFile("capacity")
		if cap != "" {
			p, _ := strconv.ParseFloat(cap, 64)
			percent = p
		}
	}
	powerPlugged := (status == "charging" || status == "full")
	return &Battery{
		Percent:      percent,
		Status:       status,
		PowerPlugged: powerPlugged,
		SecsLeft:     -1,
	}, nil
}

func getBatteryDarwin() (*Battery, error) {
	cmd := exec.Command("pmset", "-g", "batt")
	out, err := cmd.Output()
	if err != nil {
		return nil, err
	}
	output := string(out)
	lines := strings.Split(output, "\n")
	var percent float64
	var status string
	var secsLeft int64 = -1
	for _, line := range lines {
		line = strings.TrimSpace(line)
		if strings.Contains(line, "InternalBattery") {
			// e.g. "Now drawing from 'AC Power'  -InternalBattery-0 (id=... )  85%; discharging; 2:35 remaining"
			parts := strings.Fields(line)
			for i, p := range parts {
				if strings.Contains(p, "%") && strings.Contains(parts[i-1], "id") {
					// find percent
					percentStr := strings.TrimSuffix(p, "%")
					percent, _ = strconv.ParseFloat(percentStr, 64)
				}
				if p == "discharging" || p == "charging" || p == "full" {
					status = p
				}
				if p == "remaining" && i > 0 {
					// time format: "2:35" in previous field
					timeStr := parts[i-1]
					if strings.Contains(timeStr, ":") {
						partsTime := strings.Split(timeStr, ":")
						if len(partsTime) == 2 {
							h, _ := strconv.Atoi(partsTime[0])
							m, _ := strconv.Atoi(partsTime[1])
							secsLeft = int64(h*3600 + m*60)
						}
					}
				}
			}
		}
	}
	powerPlugged := (status == "charging" || status == "full" || status == "AC")
	if status == "" {
		status = "unknown"
	}
	return &Battery{
		Percent:      percent,
		Status:       status,
		PowerPlugged: powerPlugged,
		SecsLeft:     secsLeft,
	}, nil
}

func getBatteryWindows() (*Battery, error) {
	cmd := exec.Command("wmic", "path", "Win32_Battery", "get", "EstimatedChargeRemaining,Status,EstimatedRunTime")
	out, err := cmd.Output()
	if err != nil {
		return nil, err
	}
	lines := strings.Split(string(out), "\n")
	var percent float64
	var status int
	var runtime int64
	for i, line := range lines {
		if i == 0 || line == "" {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) >= 1 {
			percent, _ = strconv.ParseFloat(fields[0], 64)
		}
		if len(fields) >= 2 {
			status, _ = strconv.Atoi(fields[1])
		}
		if len(fields) >= 3 {
			runtime, _ = strconv.ParseInt(fields[2], 10, 64)
		}
	}
	statusMap := map[int]string{
		1: "discharging",
		2: "charging",
		3: "full",
		4: "low",
		5: "critical",
		6: "charging",
		7: "charging",
		8: "charging",
		9: "charging",
		10: "charging",
		11: "charging",
	}
	statusStr := statusMap[status]
	if statusStr == "" {
		statusStr = "unknown"
	}
	powerPlugged := (statusStr == "charging" || statusStr == "full")
	return &Battery{
		Percent:      percent,
		Status:       statusStr,
		PowerPlugged: powerPlugged,
		SecsLeft:     runtime * 60, // WMIC returns minutes
	}, nil
}

func formatTime(seconds int64) string {
	if seconds < 0 {
		return "N/A"
	}
	hours := seconds / 3600
	minutes := (seconds % 3600) / 60
	if hours > 0 {
		return fmt.Sprintf("%dh %dm", hours, minutes)
	}
	return fmt.Sprintf("%dm", minutes)
}

func display(bat *Battery) {
	if bat == nil {
		fmt.Println("No battery found.")
		return
	}
	statusIcon := "⚡"
	if bat.Status == "discharging" {
		statusIcon = "🔋"
	} else if bat.Status == "full" {
		statusIcon = "✅"
	}
	fmt.Println("🔋 Battery Status")
	fmt.Printf("  Charge: %.1f%%\n", bat.Percent)
	fmt.Printf("  Status: %s %s\n", statusIcon, bat.Status)
	if bat.SecsLeft >= 0 {
		fmt.Printf("  Time remaining: %s\n", formatTime(bat.SecsLeft))
	}
}

func main() {
	monitor := flag.Bool("monitor", false, "Monitor mode")
	interval := flag.Int("interval", 2, "Update interval in seconds")
	flag.Parse()

	if *monitor {
		for {
			bat, err := getBattery()
			if err != nil {
				fmt.Println("Error:", err)
				break
			}
			display(bat)
			time.Sleep(time.Duration(*interval) * time.Second)
			// Move cursor up 5 lines (ANSI)
			fmt.Print("\033[F\033[F\033[F\033[F\033[F")
		}
	} else {
		bat, err := getBattery()
		if err != nil {
			fmt.Println("Error:", err)
			return
		}
		display(bat)
	}
}
