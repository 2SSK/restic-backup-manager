# Restic Backup Manager - Setup Guide

A production-ready Docker-based backup system using Restic with Nginx reverse proxy.

## Prerequisites

- Docker installed
- Docker Compose installed
- Access to a storage location (local path or NAS mount)

## Quick Start

### 1. Clone and Setup

```bash
# Clone the repository
git clone https://github.com/yourusername/restic-backup-manager.git
cd restic-backup-manager

# Copy environment template
cp .env.example .env
```

### 2. Configure Environment

Edit the `.env` file with your settings:

```bash
# Required: Set a strong password
RESTIC_PASSWORD=your_secure_password_here

# Configure source data to backup
SOURCE_VOLUME=/var/lib/docker/volumes

# Configure backup storage location
BACKUP_VOLUME=./backups
```

### 3. Deploy

```bash
# Start all services
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f backup
```

### 4. Verify

```bash
# Check backup status
docker exec restic-backup restic snapshots

# View backup container logs
docker logs restic-backup
```

## Configuration

### Backup Schedule

Modify cron expressions in `.env`:

```bash
# Backup every 12 hours
BACKUP_CRON="0 */12 * * *"

# Prune weekly (Sunday 4am)
PRUNE_CRON="0 0 4 * * 0"

# Check monthly (1st of month)
CHECK_CRON="0 15 5 1 * *"
```

### Retention Policy

```bash
KEEP_LAST=10      # Keep last 10 backups
KEEP_DAILY=7      # Keep daily backups for 7 days
KEEP_WEEKLY=5     # Keep weekly backups for 5 weeks
KEEP_MONTHLY=12   # Keep monthly backups for 12 months
```

### Backup Sources

To backup different directories, modify `RESTIC_BACKUP_SOURCES` in `.env`:

```bash
# Multiple paths (colon-separated inside container)
RESTIC_BACKUP_SOURCES=/mnt/volumes:/etc/config
```

## Scripts

### Backup Status

```bash
# View backup status
./backup-scripts/backup-status.sh

# Quick stats (JSON output)
./backup-scripts/quick-stats.sh
```

### Restore Test

```bash
# Test restore to verify backups work
./backup-scripts/restore-test.sh

# Restore specific snapshot
./backup-scripts/restore-test.sh -s abc123
```

### Verification

```bash
# Quick integrity check
./backup-scripts/verify-backup.sh -t quick

# Full check with data verification
./backup-scripts/verify-backup.sh -t read-data
```

## Monitoring

### Healthchecks.io

1. Create account at https://healthchecks.io
2. Create 3 ping checks (backup, prune, check)
3. Add URLs to `.env`:

```bash
HEALTHCHECK_URL_BACKUP=https://hc-ping.com/your-uuid-1
HEALTHCHECK_URL_PRUNE=https://hc-ping.com/your-uuid-2
HEALTHCHECK_URL_CHECK=https://hc-ping.com/your-uuid-3
```

Notification webhooks (Discord/Slack) were removed from this distribution.
If you want notification support, add your own webhook scripts and update the
verification/monitoring scripts to call them.

## Cloud Backups

### Backblaze B2

```bash
RESTIC_BACKEND_TYPE=b2
B2_ACCOUNT_ID=your_account_id
B2_ACCOUNT_KEY=your_key
B2_BUCKET_NAME=your_bucket
```

### AWS S3

```bash
RESTIC_BACKEND_TYPE=s3
AWS_ACCESS_KEY_ID=your_key
AWS_SECRET_ACCESS_KEY=your_secret
S3_BUCKET_NAME=your_bucket
```

## Maintenance

### View Backups

```bash
# List all snapshots
docker exec restic-backup restic snapshots

# Show backup stats
docker exec restic-backup restic stats
```

### Manual Operations

```bash
# Trigger manual backup
docker exec restic-backup restic backup /mnt/volumes

# Run prune manually
docker exec restic-prune restic forget --prune

# Verify repository
docker exec restic-check restic check
```

### Update

```bash
# Pull latest images
docker-compose pull

# Restart services
docker-compose up -d
```

## Security

- All containers run with `no-new-privileges:true`
- Source volumes mounted read-only
- Strong password required
- Nginx configured with security headers
- Rate limiting enabled

## Troubleshooting

See [troubleshooting.md](troubleshooting.md) for common issues.

## Architecture

```
┌─────────────────────────────────────────────┐
│           Docker Host                        │
│                                             │
│  ┌──────────────┐    ┌─────────────────┐   │
│  │   Restic     │    │     Nginx       │   │
│  │  Container   │    │   Reverse Proxy │   │
│  └──────────────┘    └─────────────────┘   │
│         │                                     │
│  ┌──────┴──────┐                             │
│  │   Volumes   │                             │
│  │  - backups  │◄─── Restic repository       │
│  │  - restore  │◄─── Restore location        │
│  │  - source   │◄─── Data to backup          │
│  └─────────────┘                             │
└─────────────────────────────────────────────┘
         │
         ▼
   NAS / Cloud Storage
```

## License

MIT License - See LICENSE file.
