#!/usr/bin/env bash
# dashboard.sh - Interactive dashboard using dialog/whiptail to view metrics, alerts, and generate reports.

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$BASE_DIR/logs"
METRICS_LOG="$LOG_DIR/metrics.csv"
ALERT_LOG="$LOG_DIR/alerts.log"

DIALOG_BIN=""

choose_dialog() {
  if command -v dialog >/dev/null 2>&1; then
    DIALOG_BIN="dialog"
  elif command -v whiptail >/dev/null 2>&1; then
    DIALOG_BIN="whiptail"
  else
    echo "dialog/whiptail not installed. Please install one of them." >&2
    exit 1
  fi
}

latest_metrics_text() {
  if [ ! -f "$METRICS_LOG" ]; then
    echo "No metrics collected yet. Run collect_metrics.sh first."
    return
  fi
  local last
  last="$(tail -n 1 "$METRICS_LOG")"
  IFS=',' read -r ts cpu cpu_temp gpu mem disk smart net_rx net_tx net_if load1 <<< "$last"

  cat << MET
Timestamp:           $ts
CPU usage:           ${cpu}%
CPU temperature:     ${cpu_temp}C
GPU utilization:     ${gpu}%
Memory usage:        ${mem}%
Root disk usage:     ${disk}%
Disk SMART health:   ${smart}
Network interface:   ${net_if}
RX/TX bytes:         ${net_rx} / ${net_tx}
Load (1m):           ${load1}
MET
}

show_latest_metrics() {
  local text
  text="$(latest_metrics_text)"
  $DIALOG_BIN --backtitle "System Monitoring Dashboard" --title "Latest Metrics" --msgbox "$(printf '%s' "$text")" 20 80
}

show_alerts() {
  local text
  if [ -f "$ALERT_LOG" ]; then
    text="$(tail -n 50 "$ALERT_LOG")"
  else
    text="No alerts recorded yet."
  fi
  $DIALOG_BIN --backtitle "System Monitoring Dashboard" --title "Recent Alerts" --msgbox "$(printf '%s' "$text")" 20 80
}

run_collection_once() {
  "$BASE_DIR/scripts/collect_metrics.sh" || true
  "$BASE_DIR/scripts/check_alerts.sh" || true
}

generate_report() {
  local out
  out="$("$BASE_DIR/reporting/generate_report.sh" 2>&1)" || true
  $DIALOG_BIN --backtitle "System Monitoring Dashboard" --title "Report Generation" --msgbox "$(printf '%s' "$out")" 20 80
}

main_menu() {
  while true; do
    CHOICE=$($DIALOG_BIN --backtitle "System Monitoring Dashboard" \
      --title "Main Menu" \
      --menu "Select an option:" 20 70 10 \
      1 "Show latest metrics" \
      2 "Show recent alerts" \
      3 "Collect metrics now" \
      4 "Generate report (Markdown & HTML)" \
      5 "Exit" 3>&1 1>&2 2>&3 || true)

    case "$CHOICE" in
      1) show_latest_metrics ;;
      2) show_alerts ;;
      3) run_collection_once ;;
      4) generate_report ;;
      5|"" ) break ;;
    esac
  done
}

choose_dialog
main_menu
