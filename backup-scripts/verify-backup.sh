#!/bin/bash
# ============================================
# Restic Backup Verification Script
# Verifies backup integrity and sends alerts
# ============================================

set -euo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/restic}"
RESTIC_PASSWORD="${RESTIC_PASSWORD:-}"
CHECK_TYPE="${CHECK_TYPE:-quick}"  # quick, full, read-data
LOG_FILE="${LOG_FILE:-/var/log/restic-verify.log}"
ALERT_ON_FAILURE="${ALERT_ON_FAILURE:-true}"

# ============================================
# Functions
# ============================================

print_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
    log "SUCCESS: $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
    log "WARNING: $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
    log "ERROR: $1"
}

print_info() {
    echo -e "${CYAN}ℹ${NC} $1"
    log "INFO: $1"
}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Check prerequisites
check_prereqs() {
    print_header "Pre-Flight Checks"
    
    # Check restic
    if ! command -v restic &> /dev/null; then
        print_error "Restic is not installed"
        exit 1
    fi
    print_success "Restic binary: $(restic version)"
    
    # Check password
    if [[ -z "$RESTIC_PASSWORD" ]]; then
        print_error "RESTIC_PASSWORD is not set"
        exit 1
    fi
    print_success "Password configured"
    
    # Check repository
    if [[ ! -d "$RESTIC_REPOSITORY" ]]; then
        print_error "Repository not found"
        exit 1
    fi
    print_success "Repository accessible"
}

# Check for recent snapshots
check_snapshots() {
    print_header "Snapshot Verification"
    
    local snapshot_count
    snapshot_count=$(restic snapshots --json 2>/dev/null | jq 'length' || echo "0")
    
    print_info "Total snapshots: $snapshot_count"
    
    if [[ "$snapshot_count" -eq 0 ]]; then
        print_error "NO SNAPSHOTS FOUND - Backup may not be working!"
        return 1
    fi
    
    if [[ "$snapshot_count" -lt 5 ]]; then
        print_warning "Low snapshot count ($snapshot_count) - check backup schedule"
    fi
    
    # Check for recent snapshots
    local last_snapshot_time
    last_snapshot_time=$(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].time // empty')
    
    if [[ -n "$last_snapshot_time" ]]; then
        print_info "Last snapshot: $last_snapshot_time"
        
        # Calculate age
        local snapshot_age
        snapshot_age=$(date -d "$last_snapshot_time" +%s 2>/dev/null || echo "0")
        local now
        now=$(date +%s)
        local age_hours=$(( (now - snapshot_age) / 3600 ))
        
        print_info "Snapshot age: $age_hours hours"
        
        if [[ "$age_hours" -gt 48 ]]; then
            print_warning "Last backup is over 48 hours old!"
        else
            print_success "Recent backup found"
        fi
    fi
}

# Check repository integrity
check_integrity() {
    print_header "Repository Integrity Check"
    
    print_info "Running $CHECK_TYPE integrity check..."
    
    case "$CHECK_TYPE" in
        quick)
            if restic check --read-data=false 2>&1 | tee -a "$LOG_FILE"; then
                print_success "Quick check passed"
            else
                print_error "Quick check failed"
                return 1
            fi
            ;;
        full)
            if restic check 2>&1 | tee -a "$LOG_FILE"; then
                print_success "Full check passed"
            else
                print_error "Full check failed"
                return 1
            fi
            ;;
        read-data)
            if restic check --read-data 2>&1 | tee -a "$LOG_FILE"; then
                print_success "Read-data check passed"
            else
                print_error "Read-data check failed"
                return 1
            fi
            ;;
        *)
            print_error "Unknown check type: $CHECK_TYPE"
            return 1
            ;;
    esac
}

# Check storage usage
check_storage() {
    print_header "Storage Usage"
    
    if [[ -d "$RESTIC_REPOSITORY" ]]; then
        local total_size
        total_size=$(du -sh "$RESTIC_REPOSITORY" 2>/dev/null | cut -f1 || echo "Unknown")
        print_info "Total repository size: $total_size"
        
        # Show breakdown
        echo -e "\n${CYAN}Repository contents:${NC}"
        du -h --max-depth=1 "$RESTIC_REPOSITORY" 2>/dev/null | sort -hr | head -10
    fi
    
    # Get stats from restic
    print_info "Restic statistics:"
    restic stats 2>/dev/null || print_warning "Unable to get stats"
}

# Check retention policy
check_retention() {
    print_header "Retention Policy Check"
    
    print_info "Checking if old snapshots are being cleaned..."
    
    # This is informational - actual pruning happens in prune container
    local daily_count weekly_count monthly_count
    
    daily_count=$(restic snapshots --json 2>/dev/null | \
        jq '[.[] | select(.time > now - 86400)] | length' || echo "0")
    weekly_count=$(restic snapshots --json 2>/dev/null | \
        jq '[.[] | select(.time > now - 604800)] | length' || echo "0")
    monthly_count=$(restic snapshots --json 2>/dev/null | \
        jq '[.[] | select(.time > now - 2592000)] | length' || echo "0")
    
    print_info "Snapshots in last 24h: $daily_count"
    print_info "Snapshots in last 7d: $weekly_count"
    print_info "Snapshots in last 30d: $monthly_count"
}

# Send notification
send_notification() {
    local status="$1"
    local message="$2"
    
    local webhook_url=""
    local notification_sent=false
    
    # Discord
    if [[ -n "${DISCORD_WEBHOOK_URL:-}" ]]; then
        webhook_url="$DISCORD_WEBHOOK_URL"
        curl -s -X POST "$webhook_url" \
            -H "Content-Type: application/json" \
            -d "{
                \"content\": null,
                \"embeds\": [{
                    \"title\": \"Restic Backup Verification\",
                    \"color\": $([[ "$status" == "SUCCESS" ]] && echo "65280" || echo "16711680"),
                    \"fields\": [
                        {\"name\": \"Status\", \"value\": \"$status\"},
                        {\"name\": \"Message\", \"value\": \"$message\"},
                        {\"name\": \"Time\", \"value\": \"$(date)\"}
                    ]
                }]
            }" > /dev/null 2>&1
        notification_sent=true
        print_info "Discord notification sent"
    fi
    
    # Slack
    if [[ -n "${SLACK_WEBHOOK_URL:-}" ]]; then
        webhook_url="$SLACK_WEBHOOK_URL"
        curl -s -X POST "$webhook_url" \
            -H "Content-Type: application/json" \
            -d "{
                \"text\": \"Restic Backup Verification: $status - $message\",
                \"attachments\": [{
                    \"color\": $([[ "$status" == "SUCCESS" ]] && echo "\"good\"" || echo "\"danger\""),
                    \"fields\": [
                        {\"title\": \"Status\", \"value\": \"$status\", \"short\": true},
                        {\"title\": \"Time\", \"value\": \"$(date)\", \"short\": true}
                    ]
                }]
            }" > /dev/null 2>&1
        notification_sent=true
        print_info "Slack notification sent"
    fi
    
    # Email (basic sendmail)
    if [[ "${EMAIL_NOTIFICATIONS:-false}" == "true" ]] && command -v sendmail &> /dev/null; then
        echo -e "Subject: Restic Backup Verification: $status\n\n$message" | \
            sendmail "${EMAIL_TO:-root@localhost}"
        notification_sent=true
        print_info "Email notification sent"
    fi
    
    if [[ "$notification_sent" == "false" ]]; then
        print_info "No notification webhooks configured"
    fi
}

# Generate report
generate_report() {
    print_header "Verification Report"
    
    cat << EOF

===== Restic Backup Verification Report =====
Date: $(date)
Repository: $RESTIC_REPOSITORY
Check Type: $CHECK_TYPE

Summary:
- Snapshots: $(restic snapshots --json 2>/dev/null | jq 'length' || echo "N/A")
- Last Snapshot: $(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].time // "N/A"')
- Repository Size: $(du -sh "$RESTIC_REPOSITORY" 2>/dev/null | cut -f1 || echo "N/A")

Status: $1

==============================================

EOF
}

# Usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Restic Backup Verification Script
Verifies backup integrity and sends alerts

OPTIONS:
    -t, --type TYPE       Check type: quick, full, read-data (default: quick)
    -r, --repo PATH       Repository path (default: /restic)
    -l, --log FILE        Log file path
    -n, --no-alert        Don't send notifications on failure
    -h, --help            Show this help

EXAMPLES:
    $0                           # Quick verification
    $0 -t full                   # Full integrity check
    $0 -t read-data              # Read all data and verify
    $0 -t quick --no-alert       # No notifications

EOF
}

# ============================================
# Main
# ============================================

main() {
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -t|--type)
                CHECK_TYPE="$2"
                shift 2
                ;;
            -r|--repo)
                RESTIC_REPOSITORY="$2"
                shift 2
                ;;
            -l|--log)
                LOG_FILE="$2"
                shift 2
                ;;
            -n|--no-alert)
                ALERT_ON_FAILURE="false"
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    echo -e "${BLUE}"
    echo "╔════════════════════════════════════════╗"
    echo "║   Restic Backup Verification Tool     ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    
    log "===== Starting backup verification ====="
    
    local exit_code=0
    
    # Run checks
    check_prereqs || exit_code=1
    check_snapshots || exit_code=1
    check_integrity || exit_code=1
    check_storage || exit_code=1
    check_retention
    
    # Final report
    if [[ "$exit_code" -eq 0 ]]; then
        print_header "Verification Complete"
        print_success "All checks passed!"
        generate_report "SUCCESS" | tee -a "$LOG_FILE"
        
        [[ "$ALERT_ON_FAILURE" == "true" ]] && \
            send_notification "SUCCESS" "All backup checks passed"
    else
        print_header "Verification Complete"
        print_error "Some checks failed!"
        generate_report "FAILED" | tee -a "$LOG_FILE"
        
        [[ "$ALERT_ON_FAILURE" == "true" ]] && \
            send_notification "FAILED" "Some backup checks failed - see logs"
    fi
    
    log "===== Verification complete with exit code: $exit_code ====="
    
    exit "$exit_code"
}

# Run main
main "$@"
