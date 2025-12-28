# Troubleshooting: localhost:8080 Not Opening

## Quick Checks

### 1. Check if containers are running
```bash
docker compose ps
```

All three containers should show "Up" status. If `sysmon-web` is not running, continue to step 2.

### 2. Check web container logs
```bash
docker compose logs web
```

Look for errors like:
- "port already in use" → Port 8080 is taken by another service
- "nginx: [emerg]" → nginx configuration error
- "permission denied" → File permission issues

### 3. Check if port 8080 is available
```bash
# Check what's using port 8080
sudo netstat -tulpn | grep 8080
# OR
sudo lsof -i :8080
```

If something else is using port 8080, change it in docker-compose.yml:
```yaml
ports:
  - "8081:80"  # Use 8081 instead
```

### 4. Check if web container is actually listening
```bash
# Check if container is running and port is bound
docker ps | grep sysmon-web

# Test if nginx is responding inside container
docker compose exec web wget -O- http://localhost
```

### 5. Check nginx configuration
```bash
# Test nginx config inside container
docker compose exec web nginx -t
```

### 6. Restart web container
```bash
docker compose restart web
docker compose logs -f web
```

### 7. Try accessing from container's IP
```bash
# Get container IP
docker inspect sysmon-web | grep IPAddress

# Then try accessing that IP:8080 in browser
```

## Common Solutions

### Solution 1: Port conflict
If port 8080 is in use, change it:
1. Edit `docker-compose.yml`
2. Change `"8080:80"` to `"8081:80"`
3. Run `docker compose up -d`
4. Access `http://localhost:8081`

### Solution 2: Container crashed
If web container keeps restarting:
```bash
docker compose logs web
# Look for the error and fix it
```

### Solution 3: nginx config error
If nginx.conf has errors:
```bash
docker compose exec web nginx -t
# Fix any errors shown
docker compose restart web
```

### Solution 4: Files not mounted correctly
Check if web files exist:
```bash
ls -la web/
docker compose exec web ls -la /var/www/html
```

