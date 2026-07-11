// battery_info.js
const si = require('systeminformation');

class BatteryInfo {
    static async getBattery() {
        try {
            const data = await si.battery();
            return data;
        } catch (err) {
            console.error('Error getting battery info:', err.message);
            return null;
        }
    }

    static formatTime(seconds) {
        if (!seconds || seconds < 0) return 'N/A';
        const hours = Math.floor(seconds / 3600);
        const minutes = Math.floor((seconds % 3600) / 60);
        if (hours > 0) return `${hours}h ${minutes}m`;
        return `${minutes}m`;
    }

    static display(bat) {
        if (!bat) {
            console.log('No battery found.');
            return;
        }
        const statusIcon = bat.isCharging ? '⚡' : (bat.isDischarging ? '🔋' : '✅');
        console.log('🔋 Battery Status');
        console.log(`  Charge: ${bat.percent.toFixed(1)}%`);
        console.log(`  Status: ${statusIcon} ${bat.isCharging ? 'Charging' : bat.isDischarging ? 'Discharging' : 'Full'}`);
        if (bat.timeRemaining) {
            console.log(`  Time remaining: ${BatteryInfo.formatTime(bat.timeRemaining)}`);
        }
    }
}

async function main() {
    const args = process.argv.slice(2);
    let monitor = false;
    let interval = 2;
    for (let i = 0; i < args.length; i++) {
        if (args[i] === '--monitor' || args[i] === '-m') {
            monitor = true;
        } else if (args[i] === '--interval' && i+1 < args.length) {
            interval = parseInt(args[++i], 10);
        }
    }

    if (monitor) {
        try {
            while (true) {
                const bat = await BatteryInfo.getBattery();
                BatteryInfo.display(bat);
                await new Promise(resolve => setTimeout(resolve, interval * 1000));
                // Move cursor up 5 lines
                process.stdout.write('\033[F\033[F\033[F\033[F\033[F');
            }
        } catch (e) {
            console.log('\nGoodbye!');
        }
    } else {
        const bat = await BatteryInfo.getBattery();
        BatteryInfo.display(bat);
    }
}

main();
