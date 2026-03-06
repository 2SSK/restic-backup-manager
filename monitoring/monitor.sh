#!/bin/bash
# ============================================
# Restic Monitoring Script
# Monitors backup health and sends alerts
# ============================================

set -euo pipefail

# Configuration
RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/restic}"
RESTIC_PASSWORD="${RESTIC_PASSWORD:-}"
LOG_FILE="${LOG_FILE:-/var/log/restic-monitor.log}"

# Thresholds
MAX_BACKUP_AGE_HOURS="${MAX_BACKUP_AGE_HOURS:-48}"
MIN_SNAPSHOTS="${MIN_SNAPSHOTS:-5}"

# ============================================
# Functions
# ============================================

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Check if backup is working
check_backup_health() {
    local issues=0
    
    log "Checking backup health..."
    
    # Check for snapshots
    local snapshot_count
    snapshot_count=$(restic snapshots --json 2>/dev/null | jq 'length' 2>/dev/null || echo "0")
    
    if [[ "$snapshot_count" -lt "$MIN_SNAPSHOTS" ]]; then
        log "WARNING: Low snapshot count: $snapshot_count (minimum: $MIN_SNAPSHOTS)"
        ((issues++))
    fi
    
    # Check last backup time
    if [[ "$snapshot_count" -gt 0 ]]; then
        local last_time
        last_time=$(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].time // empty')
        
        if [[ -n "$last_time" ]]; then
            local age_hours
            age_hours=$(( $(date +%s) - $(date -d "$last_time" +%s) ) / 3600)
            
            if [[ "$age_hours" -gt "$MAX_BACKUP_AGE_HOURS" ]]; then
                log "ERROR: Last backup is $age_hours hours old (max: $MAX_BACKUP_AGE_HOURS)"
                ((issues++))
            else
                log "OK: Last backup $age_hours hours ago"
            fi
        fi
    else
        log "ERROR: No snapshots found!"
        ((issues++))
    fi
    
    # Check repository integrity (quick)
    if restic check --read-data=false &> /dev/null; then
        log "OK: Repository integrity check passed"
    else
        log "ERROR: Repository integrity check failed"
        ((issues++))
    fi
    
    return $issues
}

# Get backup statistics
get_stats() {
    log "Backup Statistics:"
    log "  Snapshots: $(restic snapshots --json 2>/dev/null | jq 'length' || echo 0)"
    log "  Size: $(du -sh "$RESTIC_REPOSITORY" 2>/dev/null | cut -f1)"
    log "  Last backup: $(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].time // "Never"')"
}

# Send alert (for crontab)
send_alert() {
    local message="$1"
    local severity="${2:-WARNING}"
    
    log "ALERT [$severity]: $message"
    
    # Notifications disabled - webhook support removed
    : # no-op
}

# Main
main() {
    log "===== Starting Restic Health Check ====="
    
    if [[ -z "$RESTIC_PASSWORD" ]]; then
        log "ERROR: RESTIC_PASSWORD not set"
        exit 1
    fi
    
    if check_backup_health; then
        log "All health checks passed"
        get_stats
        exit 0
    else
        send_alert "Backup health check failed - review logs"
        exit 1
    fi
}

main "$@"
