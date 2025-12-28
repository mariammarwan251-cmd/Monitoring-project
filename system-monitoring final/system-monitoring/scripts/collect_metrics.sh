#!/usr/bin/env bash
# collect_metrics.sh - Collect system metrics and append to CSV log files.

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$BASE_DIR/logs"
METRICS_LOG="$LOG_DIR/metrics.csv"

mkdir -p "$LOG_DIR"

timestamp() {
  date +"%Y-%m-%d %H:%M:%S"
}

# Get CPU usage (average over 1 second) and temperature (if available)
get_cpu_usage() {
  if command -v mpstat >/dev/null 2>&1; then
    mpstat 1 1 | awk '/Average:/ && $12 ~ /[0-9.]+/ { print 100 - $12 }'
  elif [ "$(uname)" = "Darwin" ]; then
    ps -A -o %cpu | awk 'NR>1 {s+=$1} END {print s}'
  elif [ -f /proc/stat ]; then
    # Use /proc/stat for CPU calculation (works in Docker containers)
    # This method reads CPU stats twice with 1 second interval
    local prev_line curr_line prev_idle prev_total curr_idle curr_total total_diff idle_diff cpu_usage
    
    if ! command -v awk >/dev/null 2>&1; then
      echo "NA"
      return 1
    fi
    
    prev_line=$(head -n1 /proc/stat 2>/dev/null)
    if [ -z "$prev_line" ]; then
      echo "NA"
      return 1
    fi
    
    sleep 1
    
    curr_line=$(head -n1 /proc/stat 2>/dev/null)
    if [ -z "$curr_line" ]; then
      echo "NA"
      return 1
    fi
    
    # Parse: cpu user nice system idle iowait irq softirq steal guest guest_nice
    prev_idle=$(echo "$prev_line" | awk '{print $5+$6}' 2>/dev/null)
    prev_total=$(echo "$prev_line" | awk '{sum=0; for(i=2;i<=NF;i++) sum+=$i; print sum}' 2>/dev/null)
    curr_idle=$(echo "$curr_line" | awk '{print $5+$6}' 2>/dev/null)
    curr_total=$(echo "$curr_line" | awk '{sum=0; for(i=2;i<=NF;i++) sum+=$i; print sum}' 2>/dev/null)
    
    # Validate we got numbers
    if [ -z "$prev_idle" ] || [ -z "$prev_total" ] || [ -z "$curr_idle" ] || [ -z "$curr_total" ]; then
      echo "NA"
      return 1
    fi
    
    total_diff=$((curr_total - prev_total))
    idle_diff=$((curr_idle - prev_idle))
    
    if [ "$total_diff" -gt 0 ] 2>/dev/null; then
      # Calculate percentage: (total - idle) / total * 100
      cpu_usage=$(awk "BEGIN {printf \"%.1f\", ($total_diff - $idle_diff) * 100 / $total_diff}" 2>/dev/null)
      if [ -n "$cpu_usage" ]; then
        echo "$cpu_usage"
      else
        echo "NA"
      fi
    else
      echo "0.0"
    fi
  elif command -v top >/dev/null 2>&1; then
    # Fallback using top (Linux)
    top -bn1 | awk '/Cpu\(s\)/ {print 100 - $8}'
  else
    echo "NA"
  fi
}

get_cpu_temp() {
  if command -v sensors >/dev/null 2>&1; then
    sensors 2>/dev/null | awk '/^Package id 0:/ {gsub(/\+/,"",$4); gsub("°C","",$4); print $4; exit}'
  elif [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    awk '{ printf "%.1f\n", $1/1000 }' /sys/class/thermal/thermal_zone0/temp
  else
    echo "NA"
  fi
}

# GPU utilization (NVIDIA if available)
get_gpu_util() {
  if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1
  else
    echo "NA"
  fi
}

# Memory usage percentage
get_mem_usage() {
  if command -v free >/dev/null 2>&1; then
    free | awk '/Mem:/ {printf "%.1f", $3/$2*100}'
  elif [ "$(uname)" = "Darwin" ]; then
    vm_stat | awk 'BEGIN{pagesize=4096} /Pages active/ {active=$3} /Pages wired down/ {wired=$4} /Pages speculative/ {spec=$3} /Pages free/ {free=$3} END {gsub(".","",active); gsub(".","",wired); gsub(".","",spec); gsub(".","",free); used=(active+wired+spec)*pagesize; total=(active+wired+spec+free)*pagesize; printf "%.1f", used/total*100}'
  else
    echo "NA"
  fi
}

# Disk usage percent on root filesystem
get_disk_usage_root() {
  df -P / | awk 'NR==2 {gsub("%","",$5); print $5}'
}

# SMART overall health (requires smartctl)
get_disk_smart_health() {
  if command -v smartctl >/dev/null 2>&1; then
    # Try first disk
    if smartctl -H /dev/sda >/dev/null 2>&1; then
      smartctl -H /dev/sda 2>/dev/null | awk -F: '/SMART overall-health/ {gsub(" ","",$2); print $2}'
    else
      echo "NA"
    fi
  else
    echo "NA"
  fi
}

# Network RX/TX bytes on primary interface
get_net_if() {
  if command -v ip >/dev/null 2>&1; then
    ip route get 1.1.1.1 2>/dev/null | awk '/dev/ {for(i=1;i<=NF;i++) if($i=="dev") print $(i+1); exit}'
  elif command -v route >/dev/null 2>&1; then
    route get default 2>/dev/null | awk '/interface:/ {print $2; exit}'
  else
    echo "eth0"
  fi
}

get_net_stats() {
  local ifc
  ifc="$(get_net_if)"
  if [ -f "/sys/class/net/$ifc/statistics/rx_bytes" ]; then
    local rx tx
    rx=$(cat "/sys/class/net/$ifc/statistics/rx_bytes" 2>/dev/null || echo 0)
    tx=$(cat "/sys/class/net/$ifc/statistics/tx_bytes" 2>/dev/null || echo 0)
    echo "$rx,$tx,$ifc"
  else
    echo "0,0,NA"
  fi
}

# System load (1-minute)
get_load1() {
  awk '{print $1}' /proc/loadavg 2>/dev/null || sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}'
}

write_header_if_needed() {
  if [ ! -f "$METRICS_LOG" ]; then
    echo "timestamp,cpu_usage_percent,cpu_temp_c,gpu_util_percent,mem_usage_percent,disk_root_usage_percent,disk_smart_health,net_rx_bytes,net_tx_bytes,net_if,load1" > "$METRICS_LOG"
  fi
}

main() {
  write_header_if_needed

  local ts cpu cpu_temp gpu mem disk smart net_raw net_rx net_tx net_if load1

  ts="$(timestamp)"
  
  # Collect metrics with error handling
  cpu="$(get_cpu_usage 2>/dev/null || echo NA)"
  cpu_temp="$(get_cpu_temp 2>/dev/null || echo NA)"
  gpu="$(get_gpu_util 2>/dev/null || echo NA)"
  mem="$(get_mem_usage 2>/dev/null || echo NA)"
  disk="$(get_disk_usage_root 2>/dev/null || echo NA)"
  smart="$(get_disk_smart_health 2>/dev/null || echo NA)"
  net_raw="$(get_net_stats 2>/dev/null || echo "0,0,NA")"
  net_rx="${net_raw%%,*}"
  net_tx="${net_raw#*,}"
  net_if="${net_tx#*,}"
  net_tx="${net_tx%%,*}"
  load1="$(get_load1 2>/dev/null || echo NA)"

  # Ensure all values are set (no empty strings)
  cpu="${cpu:-NA}"
  cpu_temp="${cpu_temp:-NA}"
  gpu="${gpu:-NA}"
  mem="${mem:-NA}"
  disk="${disk:-NA}"
  smart="${smart:-NA}"
  load1="${load1:-NA}"

  echo "$ts,$cpu,$cpu_temp,$gpu,$mem,$disk,$smart,$net_rx,$net_tx,$net_if,$load1" >> "$METRICS_LOG"
}

main "$@"
