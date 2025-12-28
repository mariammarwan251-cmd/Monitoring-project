## Installation

### Prerequisites

- Bash (>= 4 recommended)
- `dialog` or `whiptail` for the text UI
- (Optional) `docker` and `docker-compose` for containerized deployment
- (Optional) `smartctl` (from `smartmontools`) and `sensors` (from `lm-sensors`) for more detailed hardware metrics

### Manual (non-Docker) Setup

1. **Clone or copy the project**
   - Ensure the project directory is placed at `~/system-monitoring` (or adjust paths accordingly).

2. **Make scripts executable**

   ```bash
   cd ~/system-monitoring
   chmod +x scripts/*.sh dashboard/*.sh reporting/*.sh
   ```

3. **Test metrics collection once**

   ```bash
   cd ~/system-monitoring
   ./scripts/collect_metrics.sh
   ./scripts/check_alerts.sh
   ```

   This should create `logs/metrics.csv` and (when thresholds are exceeded) `logs/alerts.log`.

4. **Run the dashboard**

   ```bash
   cd ~/system-monitoring
   ./dashboard/dashboard.sh
   ```

### Docker-based Setup (Optional)

1. Ensure Docker and Docker Compose are installed and running.

2. From the project root:

   ```bash
   cd ~/system-monitoring
   docker-compose up -d
   ```

3. After some time for data collection and report generation, open a browser to:

   - `http://localhost:8080` to view the latest generated HTML reports.

4. To stop the stack:

   ```bash
   cd ~/system-monitoring
   docker-compose down
   ```
