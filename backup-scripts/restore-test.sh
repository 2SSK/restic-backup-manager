#!/bin/bash
# ============================================
# Restic Restore Test Script
# Tests restore functionality without affecting production data
# ============================================

set -euo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Default configuration
RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/restic}"
RESTIC_PASSWORD="${RESTIC_PASSWORD:-}"
RESTORE_TARGET="${RESTORE_TARGET:-/tmp-for-restore}"
SNAPSHOT_ID="${SNAPSHOT_ID:-latest}"
LOG_FILE="${LOG_FILE:-/var/log/restic-restore-test.log}"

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
    print_header "Checking Prerequisites"
    
    # Check restic
    if ! command -v restic &> /dev/null; then
        print_error "Restic is not installed"
        exit 1
    fi
    print_success "Restic found: $(restic version)"
    
    # Check password
    if [[ -z "$RESTIC_PASSWORD" ]]; then
        print_error "RESTIC_PASSWORD is not set"
        exit 1
    fi
    print_success "RESTIC_PASSWORD is set"
    
    # Check repository
    if [[ ! -d "$RESTIC_REPOSITORY" ]]; then
        print_error "Repository not found at $RESTIC_REPOSITORY"
        exit 1
    fi
    print_success "Repository accessible: $RESTIC_REPOSITORY"
    
    # Check restore target
    if [[ ! -d "$RESTORE_TARGET" ]]; then
        print_info "Creating restore target directory"
        mkdir -p "$RESTORE_TARGET"
    fi
}

# List available snapshots
list_snapshots() {
    print_header "Available Snapshots"
    
    echo "Recent snapshots:"
    restic snapshots --json 2>/dev/null | jq -r '.[] | 
        "ID: \(.id[:8]) | Time: \(.time[:19]) | Files: \(.stats.file_count) | Size: \(.stats.total_size)"' | \
        column -t -s '|' || \
    restic snapshots 2>/dev/null || print_warning "No snapshots found"
}

# Get latest snapshot ID
get_latest_snapshot() {
    if [[ "$SNAPSHOT_ID" == "latest" ]]; then
        SNAPSHOT_ID=$(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].id // empty')
        if [[ -z "$SNAPSHOT_ID" ]]; then
            print_error "No snapshots found"
            exit 1
        fi
        print_info "Using latest snapshot: $SNAPSHOT_ID"
    fi
}

# Perform restore
do_restore() {
    print_header "Restoring Snapshot: $SNAPSHOT_ID"
    
    local restore_dir="$RESTORE_TARGET/restore-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$restore_dir"
    
    print_info "Restoring to: $restore_dir"
    
    # Run restore
    if restic restore "$SNAPSHOT_ID" \
        --target "$restore_dir" \
        --verify \
        2>&1 | tee -a "$LOG_FILE"; then
        print_success "Restore completed successfully"
    else
        print_error "Restore failed"
        return 1
    fi
    
    # Verify restore
    print_header "Verifying Restore"
    
    local file_count
    file_count=$(find "$restore_dir" -type f | wc -l)
    print_info "Restored $file_count files"
    
    if [[ "$file_count" -gt 0 ]]; then
        print_success "Restore verification passed"
        
        # Show sample of restored files
        echo -e "\n${CYAN}Sample of restored files:${NC}"
        find "$restore_dir" -type f | head -20 | while read -r file; do
            echo "  $file"
        done
    else
        print_warning "No files restored - snapshot may be empty"
    fi
    
    # Return path for further testing
    echo "$restore_dir"
}

# Verify restored data integrity
verify_restore() {
    local restore_dir="$1"
    
    print_header "Data Integrity Verification"
    
    # Check for common issues
    local issues=0
    
    # Check for zero-byte files
    local zero_byte
    zero_byte=$(find "$restore_dir" -type f -size 0 | wc -l)
    if [[ "$zero_byte" -gt 0 ]]; then
        print_warning "Found $zero_byte zero-byte files"
        ((issues++))
    fi
    
    # Check for readable files
    local unreadable
    unreadable=$(find "$restore_dir" -type f ! -readable | wc -l)
    if [[ "$unreadable" -gt 0 ]]; then
        print_warning "Found $unreadable unreadable files"
        ((issues++))
    fi
    
    if [[ "$issues" -eq 0 ]]; then
        print_success "All integrity checks passed"
    else
        print_warning "$issues potential issues found"
    fi
}

# Cleanup old test restores
cleanup_old_restores() {
    print_info "Cleaning up old test restores (keeping last 5)"
    
    # Keep last 5 restore directories
    cd "$RESTORE_TARGET" || return
    ls -dt restore-* 2>/dev/null | tail -n +6 | xargs -r rm -rf
    
    print_success "Cleanup complete"
}

# Send notification (optional)
send_notification() {
    local status="$1"
    local message="$2"
    
    # Notifications disabled: remove Discord/Slack webhook support to avoid accidental posting
    : # no-op
}

# Usage information
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Restic Restore Test Script
Tests restore functionality without affecting production data

OPTIONS:
    -s, --snapshot SNAPSHOT_ID   Snapshot ID to restore (default: latest)
    -t, --target DIRECTORY       Restore target directory (default: /tmp-for-restore)
    -r, --repo REPOSITORY        Restic repository path (default: /restic)
    -l, --log FILE               Log file path (default: /var/log/restic-restore-test.log)
    -h, --help                   Show this help message

EXAMPLES:
    $0                                    # Restore latest snapshot
    $0 -s abc123                          # Restore specific snapshot
    $0 --snapshot latest --target /custom # Custom restore location

EOF
}

# ============================================
# Main
# ============================================

main() {
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -s|--snapshot)
                SNAPSHOT_ID="$2"
                shift 2
                ;;
            -t|--target)
                RESTORE_TARGET="$2"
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
    echo "║   Restic Restore Test Runner          ║"
    echo "╚════════════════════════════════════════╝"
    echo -e "${NC}"
    
    log "===== Starting restore test ====="
    
    # Run tests
    check_prereqs
    list_snapshots
    get_latest_snapshot
    
    local restore_path
    restore_path=$(do_restore) || {
        print_error "Restore test failed"
        send_notification "FAILED" "Restore test failed for snapshot $SNAPSHOT_ID"
        exit 1
    }
    
    verify_restore "$restore_path"
    cleanup_old_restores
    
    print_header "Restore Test Complete"
    echo "Restored files location: $restore_path"
    echo "Log file: $LOG_FILE"
    
    log "===== Restore test completed successfully ====="
    send_notification "SUCCESS" "Restore test passed for snapshot $SNAPSHOT_ID"
    
    print_success "All tests completed successfully!"
}

# Run main
main "$@"
