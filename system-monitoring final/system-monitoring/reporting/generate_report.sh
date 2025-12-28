#!/usr/bin/env bash
# generate_report.sh - Generate Markdown and HTML reports from metrics log.

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$BASE_DIR/logs"
OUT_DIR="$BASE_DIR/reports"
METRICS_LOG="$LOG_DIR/metrics.csv"
ALERT_LOG="$LOG_DIR/alerts.log"

mkdir -p "$OUT_DIR"

TS="$(date +"%Y%m%d-%H%M%S")"
MD_REPORT="$OUT_DIR/report-$TS.md"
HTML_REPORT="$OUT_DIR/report-$TS.html"

summary_section() {
  local last
  last="$(tail -n 1 "$METRICS_LOG" 2>/dev/null || echo "")"
  if [ -z "$last" ]; then
    echo "No data collected yet." && return
  fi
  IFS=',' read -r ts cpu cpu_temp gpu mem disk smart net_rx net_tx net_if load1 <<< "$last"

  cat << SUMMARY
- **Timestamp**: $ts
- **CPU usage**: ${cpu}%
- **CPU temperature**: ${cpu_temp}C
- **GPU utilization**: ${gpu}%
- **Memory usage**: ${mem}%
- **Root disk usage**: ${disk}%
- **Disk SMART health**: ${smart}
- **Network interface**: ${net_if} (RX=${net_rx} bytes, TX=${net_tx} bytes)
- **Load (1m)**: ${load1}
SUMMARY
}

alerts_section() {
  if [ ! -f "$ALERT_LOG" ]; then
    echo "No alerts recorded yet."
  else
    tail -n 50 "$ALERT_LOG"
  fi
}

main() {
  if [ ! -f "$METRICS_LOG" ]; then
    echo "Metrics log not found: $METRICS_LOG" >&2
    exit 1
  fi

  {
    echo "# System Monitoring Report"
    echo
    echo "Generated at: $(date)"
    echo
    echo "## Latest Metrics Summary"
    echo
    summary_section
    echo
    echo "## Recent Alerts (last 50 lines)"
    echo
    alerts_section | sed 's/^/    /'
    echo
    echo "## Raw Metrics (tail 100)"
    echo
    echo '```'
    tail -n 100 "$METRICS_LOG"
    echo '```'
  } > "$MD_REPORT"

  # Simple Markdown-to-HTML conversion (headings + code blocks), portable awk
  {
    echo "<!DOCTYPE html>"
    echo "<html><head><meta charset=\"utf-8\"><title>System Monitoring Report</title>"
    echo "<style>body{font-family:Arial, sans-serif; margin:20px;} pre{background:#f5f5f5;padding:10px;border-radius:4px;overflow-x:auto;} h1,h2{color:#333;} ul{line-height:1.6;}</style>"
    echo "</head><body>"
    echo "<h1>System Monitoring Report</h1>"
    echo "<p>Generated at: $(date)</p>"

    echo "<h2>Latest Metrics Summary</h2>"
    # Convert the bullet markdown to basic HTML list (avoid GNU-awk-only regex)
    summary_section | awk '
      BEGIN { print "<ul>" }
      {
        if (substr($0,1,4) == "- **") {
          line = $0
          sub(/^- \*\*/, "", line)
          # Now line looks like "Timestamp**: value"; split around "**: "
          n = split(line, a, "\\*\\*: ")
          gsub(/\*\*/, "", a[1])
          printf "<li><strong>%s:</strong> %s</li>\n", a[1], a[2]
        }
      }
      END { print "</ul>" }
    '

    echo "<h2>Recent Alerts (last 50 lines)</h2>"
    echo "<pre>"
    alerts_section | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
    echo "</pre>"

    echo "<h2>Raw Metrics (tail 100)</h2>"
    echo "<pre>"
    tail -n 100 "$METRICS_LOG" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
    echo "</pre>"

    echo "</body></html>"
  } > "$HTML_REPORT"

  echo "Markdown report: $MD_REPORT"
  echo "HTML report:     $HTML_REPORT"
}

main "$@"
