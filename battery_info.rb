# battery_info.rb
require 'optparse'

class BatteryInfo
  def self.get_battery
    case RUBY_PLATFORM
    when /darwin/
      get_battery_mac
    when /linux/
      get_battery_linux
    when /mswin|mingw|windows/
      get_battery_windows
    else
      nil
    end
  end

  def self.get_battery_linux
    base = '/sys/class/power_supply/BAT0'
    return nil unless Dir.exist?(base)
    def read_file(name)
      File.read(File.join(base, name)).strip rescue nil
    end
    status = read_file('status')&.downcase
    info = { status: status || 'unknown' }
    info[:power_plugged] = status == 'charging' || status == 'full'
    energy_now = read_file('energy_now')&.to_f
    energy_full = read_file('energy_full')&.to_f
    if energy_now && energy_full && energy_full > 0
      info[:percent] = (energy_now / energy_full) * 100
    else
      cap = read_file('capacity')&.to_f
      info[:percent] = cap if cap
    end
    info[:time_remaining] = nil
    info
  end

  def self.get_battery_mac
    output = `pmset -g batt`
    info = { status: 'unknown', percent: 0, power_plugged: false, time_remaining: nil }
    output.each_line do |line|
      next unless line.include?('InternalBattery')
      line.scan(/\d+%/) do |match|
        info[:percent] = match.to_i
      end
      if line.include?('charging')
        info[:status] = 'charging'
        info[:power_plugged] = true
      elsif line.include?('discharging')
        info[:status] = 'discharging'
      elsif line.include?('full')
        info[:status] = 'full'
        info[:power_plugged] = true
      end
      if line =~ /(\d+):(\d+)\s+remaining/
        h = $1.to_i
        m = $2.to_i
        info[:time_remaining] = h * 60 + m
      end
    end
    info
  end

  def self.get_battery_windows
    output = `wmic path Win32_Battery get EstimatedChargeRemaining,Status,EstimatedRunTime`
    info = { status: 'unknown', percent: 0, power_plugged: false, time_remaining: nil }
    output.each_line do |line|
      next if line.strip.empty? || line.include?('EstimatedChargeRemaining')
      parts = line.strip.split
      if parts.size >= 1
        info[:percent] = parts[0].to_f
      end
      if parts.size >= 2
        status_code = parts[1].to_i
        case status_code
        when 1 then info[:status] = 'discharging'
        when 2 then info[:status] = 'charging'
        when 3 then info[:status] = 'full'
        end
        info[:power_plugged] = info[:status] == 'charging' || info[:status] == 'full'
      end
      if parts.size >= 3
        info[:time_remaining] = parts[2].to_i
      end
    end
    info
  end

  def self.format_time(minutes)
    return 'N/A' unless minutes && minutes > 0
    h = minutes / 60
    m = minutes % 60
    h > 0 ? "#{h}h #{m}m" : "#{m}m"
  end

  def self.display(info)
    if info.nil?
      puts 'No battery found.'
      return
    end
    icon = info[:status] == 'charging' ? '⚡' : (info[:status] == 'discharging' ? '🔋' : '✅')
    puts '🔋 Battery Status'
    puts "  Charge: #{info[:percent].round(1)}%"
    puts "  Status: #{icon} #{info[:status]}"
    if info[:time_remaining]
      puts "  Time remaining: #{format_time(info[:time_remaining])}"
    end
  end
end

options = { monitor: false, interval: 2 }
OptionParser.new do |opts|
  opts.on('-m', '--monitor', 'Monitor mode') { options[:monitor] = true }
  opts.on('-i INTERVAL', '--interval INTERVAL', Integer, 'Update interval (s)') { |v| options[:interval] = v }
end.parse!

if options[:monitor]
  begin
    loop do
      info = BatteryInfo.get_battery
      BatteryInfo.display(info)
      sleep options[:interval]
      print "\033[F" * 5
    end
  rescue Interrupt
    puts "\nGoodbye!"
  end
else
  info = BatteryInfo.get_battery
  BatteryInfo.display(info)
end
