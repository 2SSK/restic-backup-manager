#!/bin/bash
# ============================================
# Restic Quick Stats Script
# Shows quick backup statistics
# ============================================

set -euo pipefail

RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/restic}"
RESTIC_PASSWORD="${RESTIC_PASSWORD:-}"

# Quick check
if [[ -z "$RESTIC_PASSWORD" ]]; then
    echo "ERROR: RESTIC_PASSWORD not set"
    exit 1
fi

# Get snapshot count
snapshot_count=$(restic snapshots --json 2>/dev/null | jq 'length' 2>/dev/null || echo "0")

# Get latest snapshot time
latest_time=$(restic snapshots --latest 1 --json 2>/dev/null | jq -r '.[0].time // "Never"' 2>/dev/null || echo "Never")

# Get total size
total_size=$(du -sh "$RESTIC_REPOSITORY" 2>/dev/null | cut -f1 || echo "Unknown")

# Output JSON
cat << EOF
{
    "snapshot_count": $snapshot_count,
    "latest_snapshot": "$latest_time",
    "total_size": "$total_size",
    "timestamp": "$(date -Iseconds)"
}
EOF
