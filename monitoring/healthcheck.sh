#!/bin/bash
# ============================================
# Healthcheck Script for Restic Containers
# Used by Docker healthcheck directive
# ============================================

set -euo pipefail

# Check if restic command exists
if ! command -v restic &> /dev/null; then
    echo "ERROR: restic not found"
    exit 1
fi

# Check repository exists and is accessible
if [[ ! -d "/restic" ]]; then
    echo "ERROR: /restic directory not found"
    exit 1
fi

# Try to run restic version to verify it's working
if restic version &> /dev/null; then
    echo "OK: Restic is healthy"
    exit 0
else
    echo "ERROR: Restic check failed"
    exit 1
fi
