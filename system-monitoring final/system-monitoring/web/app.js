// app.js - Simple HTML/JS dashboard for system-monitoring
// Reads logs/metrics.csv and logs/alerts.log (served by nginx) and renders
// a small, modern-looking dashboard.

const METRICS_CSV_URL = "/logs/metrics.csv";
const ALERTS_LOG_URL = "/logs/alerts.log";
const REPORTS_LIST_URL = "/reports/"; // nginx serves directory index by default

function $(id) {
  return document.getElementById(id);
}

async function fetchText(url) {
  const res = await fetch(url, { cache: "no-store" });
  if (!res.ok) {
    throw new Error(`Request failed: ${res.status} ${res.statusText}`);
  }
  return res.text();
}

function parseCsvLastRow(text) {
  const lines = text.trim().split(/\r?\n/);
  if (lines.length < 2) {
    return null;
  }
  const header = lines[0].split(",").map(h => h.trim());
  const last = lines[lines.length - 1].split(",");
  const obj = {};
  header.forEach((key, idx) => {
    const value = (last[idx] || "").trim();
    obj[key] = value === "" ? "NA" : value;
  });
  return obj;
}

function classifyPercent(value) {
  const v = parseFloat(value);
  if (Number.isNaN(v)) return "badge-ok";
  if (v < 70) return "badge-ok";
  if (v < 85) return "badge-warn";
  return "badge-crit";
}

function formatValue(value, unit) {
  // Handle empty, null, undefined, or "NA" values
  if (!value || value === "NA" || String(value).trim() === "") {
    return null; // Return null to indicate missing value
  }
  
  const strValue = String(value).trim();
  
  // Try to format as number if it's numeric
  const num = parseFloat(strValue);
  if (!Number.isNaN(num) && isFinite(num)) {
    // Format with 1-2 decimal places for readability
    if (num % 1 === 0) {
      return num.toString();
    }
    // For percentages, show 1 decimal place; for others, show 2
    if (unit === "%") {
      return num.toFixed(1);
    }
    return num.toFixed(2);
  }
  return strValue;
}

function createMetricCard(label, value, unit, status, extra = "") {
  const badgeClass = status || "badge-ok";
  const formattedValue = formatValue(value, unit);
  const statusText = badgeClass.replace("badge-", "").toUpperCase();
  
  // If value is null (missing), show a placeholder but don't show "N/A" - show "Collecting..."
  const displayValue = formattedValue !== null ? formattedValue : "—";
  const displayUnit = formattedValue !== null ? unit : "";
  
  return `
    <article class="metric-card">
      <div class="metric-label">${label}</div>
      <div class="metric-value">
        ${displayValue}
        <span class="metric-unit">${displayUnit}</span>
      </div>
      <div class="metric-meta">
        <span class="badge ${badgeClass}" title="Status: ${statusText} (OK=Good, WARN=Warning, CRIT=Critical)">${statusText}</span>
        <span class="status-pill">${extra}</span>
      </div>
    </article>
  `;
}

function renderMetricsRow(row) {
  if (!row) {
    $("metricsGrid").innerHTML =
      "<p class=\"subtitle\">No metrics collected yet. Please wait for the collector to run.</p>";
    $("lastUpdated").textContent = "No data available.";
    return;
  }

  $("lastUpdated").textContent = `Last sample: ${row.timestamp || "unknown"}`;

  const cards = [];
  cards.push(
    createMetricCard(
      "CPU Usage",
      row.cpu_usage_percent,
      "%",
      classifyPercent(row.cpu_usage_percent)
    )
  );
  cards.push(
    createMetricCard(
      "CPU Temp",
      row.cpu_temp_c,
      "°C",
      classifyPercent(row.cpu_temp_c),
      "Thermals"
    )
  );
  cards.push(
    createMetricCard(
      "GPU Utilization",
      row.gpu_util_percent,
      "%",
      classifyPercent(row.gpu_util_percent),
      "If NVIDIA GPU present"
    )
  );
  cards.push(
    createMetricCard(
      "Memory Usage",
      row.mem_usage_percent,
      "%",
      classifyPercent(row.mem_usage_percent)
    )
  );
  cards.push(
    createMetricCard(
      "Root Disk Usage",
      row.disk_root_usage_percent,
      "%",
      classifyPercent(row.disk_root_usage_percent)
    )
  );
  cards.push(
    createMetricCard(
      "SMART Health",
      row.disk_smart_health || "NA",
      "",
      row.disk_smart_health && row.disk_smart_health.toLowerCase().includes("fail")
        ? "badge-crit"
        : "badge-ok"
    )
  );
  cards.push(
    createMetricCard(
      "1‑Minute Load",
      row.load1,
      "",
      classifyPercent((parseFloat(row.load1 || "0") * 25).toFixed(1)),
      "System load"
    )
  );
  // Format network bytes for readability
  const formatBytes = (bytes) => {
    if (!bytes || bytes === "NA" || bytes === "0") return "0 B";
    const b = parseInt(bytes);
    if (b < 1024) return b + " B";
    if (b < 1024 * 1024) return (b / 1024).toFixed(1) + " KB";
    if (b < 1024 * 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MB";
    return (b / (1024 * 1024 * 1024)).toFixed(1) + " GB";
  };
  
  cards.push(
    createMetricCard(
      "Network IF",
      row.net_if || "N/A",
      "",
      "badge-ok",
      `RX: ${formatBytes(row.net_rx_bytes)} • TX: ${formatBytes(row.net_tx_bytes)}`
    )
  );

  $("metricsGrid").innerHTML = cards.join("");
}

async function loadAlerts() {
  try {
    const text = await fetchText(ALERTS_LOG_URL);
    $("alertsBox").textContent = text.trim() || "No alerts recorded yet.";
  } catch (err) {
    $("alertsBox").textContent =
      "Unable to load alerts. Make sure alerts are being written and logs are exposed by the web server.";
  }
}

async function loadLatestMetrics() {
  try {
    const csv = await fetchText(METRICS_CSV_URL);
    const row = parseCsvLastRow(csv);
    renderMetricsRow(row);
  } catch (err) {
    $("metricsGrid").innerHTML =
      "<p class=\"subtitle\">Unable to load metrics. Ensure the collector is running and logs are exposed by the web server.</p>";
    $("lastUpdated").textContent = "Failed to read metrics.csv.";
  }
}

async function openLatestReport() {
  try {
    const html = await fetchText(REPORTS_LIST_URL);
    // Very simple heuristic: look for links ending with .html and take the last one.
    const matches = [...html.matchAll(/href="([^"]+\.html)"/gi)].map((m) => m[1]);
    if (!matches.length) {
      alert("No HTML reports found yet in /reports.");
      return;
    }
    const latest = matches[matches.length - 1];
    window.open(`/reports/${latest}`, "_blank");
  } catch (err) {
    alert("Could not list reports at /reports. Check the web container configuration.");
  }
}

async function refreshAll() {
  await Promise.all([loadLatestMetrics(), loadAlerts()]);
}

document.addEventListener("DOMContentLoaded", () => {
  $("refreshBtn").addEventListener("click", () => {
    refreshAll();
  });
  $("openLatestReport").addEventListener("click", () => {
    openLatestReport();
  });

  // Initial load
  refreshAll();
  // Optional auto-refresh every 30s for live demo
  setInterval(refreshAll, 30000);
});


