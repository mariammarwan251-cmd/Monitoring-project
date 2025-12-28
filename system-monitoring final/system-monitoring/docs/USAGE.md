## Usage

### Overview

This system monitoring project collects metrics, evaluates alerts, provides a text-based dashboard, and generates Markdown and HTML reports.

Key components:

- `scripts/collect_metrics.sh` – Collects one snapshot of metrics and appends to `logs/metrics.csv`.
- `scripts/check_alerts.sh` – Evaluates the latest row in `metrics.csv` against thresholds and appends alerts to `logs/alerts.log`.
- `dashboard/dashboard.sh` – Interactive dashboard using `dialog`/`whiptail`.
- `reporting/generate_report.sh` – Generates timestamped Markdown and HTML reports in `reports/`.

### Running Manually

#### 1. Collect metrics periodically

You can add a cron job (example every 1 minute):

```bash
* * * * * cd ~/system-monitoring && ./scripts/collect_metrics.sh && ./scripts/check_alerts.sh >> ~/system-monitoring/logs/cron.log 2>&1
```

This will continually grow `logs/metrics.csv` and log alerts.

#### 2. Use the dashboard

```bash
cd ~/system-monitoring
./dashboard/dashboard.sh
```

Menu options:

- **Show latest metrics**: Displays the most recent snapshot.
- **Show recent alerts**: Shows last ~50 alert lines.
- **Collect metrics now**: Runs a one-off metrics collection and alert check.
- **Generate report**: Produces a new Markdown and HTML report.

#### 3. Generate reports manually

```bash
cd ~/system-monitoring
./reporting/generate_report.sh
```

This creates files like:

- `reports/report-YYYYMMDD-HHMMSS.md`
- `reports/report-YYYYMMDD-HHMMSS.html`

### Docker-Based Workflow

When using `docker-compose.yml`:

- `collector` service periodically runs `collect_metrics.sh` and `check_alerts.sh`.
- `reporter` service periodically runs `generate_report.sh`.
- `web` service (nginx) serves the generated HTML reports.

After `docker-compose up -d`, open your browser at `http://localhost:8080` to see the latest HTML report (it will update over time as new reports are generated).

### Extending the System

- **Add more metrics**: Extend `scripts/collect_metrics.sh` with new columns and update `generate_report.sh` to display them.
- **Tune thresholds**: Edit the variables at the top of `scripts/check_alerts.sh`.
- **Send notifications**: In `check_alerts.sh`, modify `log_alert` to also call `mail`, `notify-send`, or a custom webhook.
- **Integrate InfluxDB**: Add a new script or container that reads `metrics.csv` and writes to InfluxDB using line protocol, then connect a visualization tool like Grafana.
