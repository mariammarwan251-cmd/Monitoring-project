# Quick Start Guide - System Monitoring Project

## Step-by-Step Instructions

### Prerequisites
- Docker installed and running
- Docker Compose installed
- Ubuntu/WSL terminal (if on Windows)

### Step 1: Navigate to Project Directory

Open your Ubuntu terminal (WSL) and navigate to the project:

```bash
cd /mnt/c/Users/Mariam/OneDrive/Desktop/system-monitoring\ final/system-monitoring
```

**OR** if you've copied it to your Linux home directory:
```bash
cd ~/system-monitoring
```

### Step 2: Make Scripts Executable

```bash
chmod +x scripts/*.sh dashboard/*.sh reporting/*.sh
```

### Step 3: Verify Docker is Running

```bash
docker --version
docker ps
```

If Docker isn't running, start it:
```bash
sudo service docker start
```

### Step 4: Build and Start All Services

```bash
docker compose up -d --build
```

This will:
- Build a custom nginx image with proper directory structure
- Start the **collector** service (collects metrics every 30 seconds)
- Start the **reporter** service (generates reports every 5 minutes)
- Start the **web** service (serves dashboard on port 8080)

### Step 5: Check Container Status

```bash
docker compose ps
```

You should see all three containers running:
- `sysmon-collector`
- `sysmon-reporter`
- `sysmon-web`

### Step 6: View Logs (Optional)

```bash
# View all logs
docker compose logs -f

# View specific service logs
docker compose logs -f collector
docker compose logs -f web
```

### Step 7: Open the Dashboard

Open your web browser and navigate to:

```
http://localhost:8080
```

You should see:
- **Latest Metrics** cards (CPU, GPU, Memory, Disk, Network, Load)
- **Recent Alerts** panel
- **Reports** section with button to open latest HTML report

### Step 8: Wait for Data Collection

The dashboard needs data to display. Wait 1-2 minutes for:
- Metrics to be collected (every 30 seconds)
- Reports to be generated (every 5 minutes)

Then refresh the page or click the "Refresh" button.

---

## Troubleshooting

### Port 8080 Already in Use

Edit `docker-compose.yml` and change the port:
```yaml
ports:
  - "8081:80"  # Use 8081 instead
```

Then access: `http://localhost:8081`

### Containers Keep Restarting

Check logs:
```bash
docker compose logs collector
docker compose logs reporter
docker compose logs web
```

### Permission Denied Errors

Make sure scripts are executable:
```bash
chmod +x scripts/*.sh dashboard/*.sh reporting/*.sh
```

### Dashboard Shows "No metrics collected yet"

This is normal! Wait 1-2 minutes for the collector to gather data, then refresh.

### Stop All Services

```bash
docker compose down
```

### Restart Services

```bash
docker compose restart
```

---

## Project Structure

```
system-monitoring/
├── scripts/           # Bash monitoring scripts
│   ├── collect_metrics.sh
│   └── check_alerts.sh
├── web/              # HTML/CSS/JS Dashboard (Member 3)
│   ├── index.html
│   ├── styles.css
│   └── app.js
├── reporting/        # Report generation scripts
│   ├── generate_report.sh
│   └── analyze_metrics.py
├── logs/            # Generated logs (metrics.csv, alerts.log)
├── reports/         # Generated HTML/Markdown reports
├── docker-compose.yml
├── Dockerfile.nginx  # Custom nginx image
└── nginx.conf       # Nginx configuration
```

---

## Manual Testing (Without Docker)

If you want to test scripts manually:

1. **Collect metrics once:**
   ```bash
   ./scripts/collect_metrics.sh
   ./scripts/check_alerts.sh
   ```

2. **Generate a report:**
   ```bash
   ./reporting/generate_report.sh
   ```

3. **View dashboard locally:**
   ```bash
   # Using Python
   python3 -m http.server 8080 --directory web
   
   # Then open http://localhost:8080
   ```

---

## Need Help?

Check the logs:
```bash
docker compose logs -f
```

Check container status:
```bash
docker compose ps
```

View files:
```bash
ls -la logs/
ls -la reports/
```

