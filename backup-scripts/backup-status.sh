#!/bin/bash
# ============================================
# Restic Backup Status Script
# Shows current backup status and statistics
# ============================================

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/restic}"
RESTIC_PASSWORD="${RESTIC_PASSWORD:-}"

# Print colored output
print_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Check if restic is available
check_restic() {
    if ! command -v restic &> /dev/null; then
        print_error "Restic is not installed or not in PATH"
        echo "Install with: curl -sL https://github.com/restic/restic/releases/download/v0.16.4/restic-v0.16.4-linux-amd64.tar.gz | tar xz -C /usr/local/bin"
        exit 1
    fi
}

# Check environment variables
check_env() {
    if [[ -z "$RESTIC_PASSWORD" ]]; then
        print_error "RESTIC_PASSWORD environment variable is not set"
        exit 1
    fi
}

# Show repository stats
show_stats() {
    print_header "Repository Statistics"
    
    if restic stats "$RESTIC_REPOSITORY" 2>/dev/null; then
        print_success "Stats retrieved successfully"
    else
        print_error "Failed to retrieve stats"
    fi
}

# List snapshots
list_snapshots() {
    print_header "Recent Snapshots"
    
    echo -e "${YELLOW}Last 10 snapshots:${NC}\n"
    restic snapshots --latest 10 --json 2>/dev/null | jq -r '.[] | "\(.id[:8]) | \(.time[:19]) | Tags: \((.tags // []) | join(",")) | Files: \(.stats.file_count)"' 2>/dev/null || \
    restic snapshots --latest 10 2>/dev/null || \
    print_warning "No snapshots found or unable to list"
}

# Show backup sizes
show_sizes() {
    print_header "Backup Sizes"
    
    local total_size
    total_size=$(du -sh "$RESTIC_REPOSITORY" 2>/dev/null | cut -f1 || echo "Unknown")
    echo -e "Total backup size: ${GREEN}$total_size${NC}\n"
    
    echo "Backup directory contents:"
    ls -lah "$RESTIC_REPOSITORY" 2>/dev/null || print_warning "Repository not accessible"
}

# Check repository integrity
check_integrity() {
    print_header "Repository Integrity Check"
    
    echo "Running quick check..."
    if restic check --read-data=false 2>/dev/null; then
        print_success "Repository check passed"
    else
        print_error "Repository check failed"
    fi
}

# Show configuration
show_config() {
    print_header "Configuration"
    
    echo "Repository: $RESTIC_REPOSITORY"
    echo "Password set: $([ -n "$RESTIC_PASSWORD" ] && echo "Yes" || echo "No")"
    echo "Hostname: ${HOSTNAME:-$(hostname)}"
}

# Main function
main() {
    echo -e "${BLUE}"
    echo "╔═══════════════════════════════════════╗"
    echo "║   Restic Backup Status Dashboard     ║"
    echo "╚═══════════════════════════════════════╝"
    echo -e "${NC}"
    
    check_restic
    check_env
    
    show_config
    show_stats
    list_snapshots
    show_sizes
    check_integrity
    
    print_header "Next Scheduled Operations"
    echo "Backup: ${BACKUP_CRON:-Every 12 hours}"
    echo "Prune:  ${PRUNE_CRON:-Weekly (Sunday 4am)}"
    echo "Check:  ${CHECK_CRON:-Monthly (1st of month)}"
}

# Run main function
main "$@"
