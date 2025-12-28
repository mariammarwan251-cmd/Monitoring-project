#!/usr/bin/env bash
# check_alerts.sh - Evaluate latest metrics against thresholds and record alerts.

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$BASE_DIR/logs"
METRICS_LOG="$LOG_DIR/metrics.csv"
ALERT_LOG="$LOG_DIR/alerts.log"

mkdir -p "$LOG_DIR"

# Thresholds (can be tuned or made configurable)
CPU_MAX=85        # percent
MEM_MAX=90        # percent
DISK_MAX=90       # percent
LOAD_MULTIPLIER=2 # alert if load1 > LOAD_MULTIPLIER * CPU cores

CPU_TEMP_MAX=85   # Celsius

timestamp() {
  date +"%Y-%m-%d %H:%M:%S"
}

get_last_line() {
  if [ -f "$METRICS_LOG" ]; then
    tail -n 1 "$METRICS_LOG"
  else
    echo ""
  fi
}

log_alert() {
  local level="$1" msg="$2"
  echo "$(timestamp) [$level] $msg" | tee -a "$ALERT_LOG" >&2
}

main() {
  local line
  line="$(get_last_line)"
  [ -z "$line" ] && exit 0

  # shellcheck disable=SC2206
  IFS=',' read -r ts cpu cpu_temp gpu mem disk smart net_rx net_tx net_if load1 <<< "$line"

  local cores
  cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)

  # Numeric checks only if not NA - use bc or awk for safe comparison
  if [[ "$cpu" != "NA" ]] && [[ -n "$cpu" ]]; then
    cpu_num=$(echo "$cpu" | awk '{print int($1)}' 2>/dev/null || echo "0")
    if [ "$cpu_num" -gt "$CPU_MAX" ] 2>/dev/null; then
      log_alert "CRITICAL" "High CPU usage: ${cpu}% at $ts"
    fi
  fi

  if [[ "$mem" != "NA" ]] && [[ -n "$mem" ]]; then
    mem_num=$(echo "$mem" | awk '{print int($1)}' 2>/dev/null || echo "0")
    if [ "$mem_num" -gt "$MEM_MAX" ] 2>/dev/null; then
      log_alert "CRITICAL" "High memory usage: ${mem}% at $ts"
    fi
  fi

  if [[ "$disk" != "NA" ]] && [[ -n "$disk" ]]; then
    disk_num=$(echo "$disk" | awk '{print int($1)}' 2>/dev/null || echo "0")
    if [ "$disk_num" -gt "$DISK_MAX" ] 2>/dev/null; then
      log_alert "WARNING" "High root disk usage: ${disk}% at $ts"
    fi
  fi

  if [[ "$cpu_temp" != "NA" ]] && [[ -n "$cpu_temp" ]]; then
    temp_num=$(echo "$cpu_temp" | awk '{print int($1)}' 2>/dev/null || echo "0")
    if [ "$temp_num" -gt "$CPU_TEMP_MAX" ] 2>/dev/null; then
      log_alert "CRITICAL" "High CPU temperature: ${cpu_temp}C at $ts"
    fi
  fi

  if [[ "$load1" != "NA" ]] && [[ -n "$load1" ]]; then
    # Compare integer part of load to cores * multiplier
    load_num=$(echo "$load1" | awk '{print int($1)}' 2>/dev/null || echo "0")
    load_threshold=$((cores * LOAD_MULTIPLIER))
    if [ "$load_num" -gt "$load_threshold" ] 2>/dev/null; then
      log_alert "WARNING" "High system load: load1=${load1} (cores=${cores}) at $ts"
    fi
  fi
}

main "$@"
