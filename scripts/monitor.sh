#!/usr/bin/env bash
# ------------------------------------------------------------------
# monitor.sh - Company Infrastructure Management health monitor
# Checks: timestamp, disk, memory, CPU and application /health.
# Logs to /var/log/company-app/monitor.log
# Exit codes: 0 = all OK, 1 = warning or error found, 2 = setup error
# ------------------------------------------------------------------
set -u
set -o pipefail

# ---- Settings (can be overridden with environment variables) ----
THRESHOLD="${THRESHOLD:-80}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:5000/health}"
LOG_DIR="${LOG_DIR:-/var/log/company-app}"
LOG_FILE="${LOG_DIR}/monitor.log"
WARNING_COUNT=0

# ---- Safety checks before doing anything ----
case "$THRESHOLD" in
  ''|*[!0-9]*)
    echo "ERROR: THRESHOLD must be a whole number, got '${THRESHOLD}'" >&2
    exit 2
    ;;
esac

if ! command -v curl >/dev/null 2>&1; then
  echo "ERROR: curl is not installed (sudo apt install -y curl)" >&2
  exit 2
fi

if [ ! -d "$LOG_DIR" ] || [ ! -w "$LOG_DIR" ]; then
  echo "ERROR: log directory ${LOG_DIR} is missing or not writable" >&2
  exit 2
fi

if [ -e "$LOG_FILE" ] && [ ! -w "$LOG_FILE" ]; then
  echo "ERROR: log file ${LOG_FILE} exists but is not writable by $(id -un)" >&2
  exit 2
fi

# ---- Helper: print a line and also save it in the log file ----
log() {
  local level="$1"
  shift
  local line
  line="$(date '+%Y-%m-%d %H:%M:%S') [${level}] $*"
  echo "$line"
  echo "$line" >> "$LOG_FILE"
}

# ---- Helper: compare a usage value with the threshold ----
check_usage() {
  local label="$1"
  local value="$2"
  if [ "$value" -ge "$THRESHOLD" ]; then
    log "WARNING" "${label} usage is ${value}% (threshold ${THRESHOLD}%)"
    WARNING_COUNT=$((WARNING_COUNT + 1))
  else
    log "INFO" "${label} usage is ${value}% (OK, threshold ${THRESHOLD}%)"
  fi
}

# ---- Measurement: disk usage of / in percent ----
get_disk_usage() {
  df --output=pcent / 2>/dev/null | tail -n 1 | tr -dc '0-9'
}

# ---- Measurement: memory usage in percent (from /proc/meminfo) ----
get_memory_usage() {
  local total available
  total="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
  available="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)"
  if [ -z "$total" ] || [ -z "$available" ] || [ "$total" -eq 0 ]; then
    return 1
  fi
  echo $(( (total - available) * 100 / total ))
}

# ---- Measurement: CPU usage in percent (two samples, 1 second apart) ----
get_cpu_usage() {
  local user1 nice1 system1 idle1 iowait1 irq1 softirq1 steal1
  local user2 nice2 system2 idle2 iowait2 irq2 softirq2 steal2
  local total1 total2 idle_all1 idle_all2 total_diff idle_diff

  read -r _ user1 nice1 system1 idle1 iowait1 irq1 softirq1 steal1 _ < /proc/stat || return 1
  sleep 1
  read -r _ user2 nice2 system2 idle2 iowait2 irq2 softirq2 steal2 _ < /proc/stat || return 1

  total1=$((user1 + nice1 + system1 + idle1 + iowait1 + irq1 + softirq1 + steal1))
  total2=$((user2 + nice2 + system2 + idle2 + iowait2 + irq2 + softirq2 + steal2))
  idle_all1=$((idle1 + iowait1))
  idle_all2=$((idle2 + iowait2))

  total_diff=$((total2 - total1))
  idle_diff=$((idle_all2 - idle_all1))
  if [ "$total_diff" -le 0 ]; then
    return 1
  fi
  echo $(( (total_diff - idle_diff) * 100 / total_diff ))
}

# ---- Check: application /health endpoint ----
check_health() {
  local http_code
  http_code="$(curl -s -o /dev/null -m 5 -w '%{http_code}' "$HEALTH_URL" 2>/dev/null)" || true
  if [ "$http_code" = "200" ]; then
    log "INFO" "Application health check OK (HTTP 200 from ${HEALTH_URL})"
  else
    log "ERROR" "Application health check FAILED (HTTP ${http_code:-000} from ${HEALTH_URL})"
    WARNING_COUNT=$((WARNING_COUNT + 1))
  fi
}

# ------------------------------------------------------------------
# MAIN
# ------------------------------------------------------------------
log "INFO" "===== Monitoring run started on $(hostname) ====="

if DISK_USAGE="$(get_disk_usage)" && [ -n "$DISK_USAGE" ]; then
  check_usage "Disk (/)" "$DISK_USAGE"
else
  log "ERROR" "Could not read disk usage"
  WARNING_COUNT=$((WARNING_COUNT + 1))
fi

if MEMORY_USAGE="$(get_memory_usage)"; then
  check_usage "Memory" "$MEMORY_USAGE"
else
  log "ERROR" "Could not read memory usage"
  WARNING_COUNT=$((WARNING_COUNT + 1))
fi

if CPU_USAGE="$(get_cpu_usage)"; then
  check_usage "CPU" "$CPU_USAGE"
else
  log "ERROR" "Could not read CPU usage"
  WARNING_COUNT=$((WARNING_COUNT + 1))
fi

check_health

if [ "$WARNING_COUNT" -gt 0 ]; then
  log "WARNING" "Monitoring run finished with ${WARNING_COUNT} issue(s)"
  exit 1
fi

log "INFO" "Monitoring run finished: all checks OK"
exit 0
