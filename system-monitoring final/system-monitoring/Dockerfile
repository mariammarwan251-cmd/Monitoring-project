FROM python:3.11-slim

LABEL maintainer="system-monitoring" \
      description="Bash-based system monitoring stack (collector, alerts, reporting)"

# Avoid interactive prompts during install
ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    TZ=UTC

WORKDIR /app

# Install system utilities used by the monitoring scripts
# - procps, sysstat: top, free, mpstat, etc.
# - iproute2, net-tools: ip / route
# - smartmontools, lm-sensors: smartctl / sensors
# - curl: handy for future integrations
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      bash \
      procps \
      sysstat \
      iproute2 \
      net-tools \
      smartmontools \
      lm-sensors \
      curl && \
    rm -rf /var/lib/apt/lists/*

# Copy the entire project into the image
COPY . /app

# Ensure scripts are executable inside the container
RUN chmod +x \
      scripts/*.sh \
      dashboard/*.sh \
      reporting/*.sh || true

# Default directories (these are already used by the scripts)
VOLUME ["/app/logs", "/app/reports"]

# Default command: do nothing by default so docker-compose or `docker run` can
# override with the desired loop, e.g.:
#   docker run --rm system-monitoring \
#     bash -c "while true; do ./scripts/collect_metrics.sh && ./scripts/check_alerts.sh; sleep 30; done"
CMD ["bash"]


