# Restic Backup Manager

<p align="center">
  <img src="https://img.shields.io/badge/Docker-Backup-blue" alt="Docker Backup">
  <img src="https://img.shields.io/badge/Restic-Encrypted-orange" alt="Restic Encrypted">
  <img src="https://img.shields.io/badge/License-MIT-yellow" alt="License">
</p>

A production-ready, Docker-based backup system using Restic. Features automated backups, retention policies, integrity checking, and monitoring.

## Features

- **Automated Backups** - Scheduled incremental/differential backups
- **Encryption** - AES-256 encrypted backups
- **Deduplication** - Efficient storage with content-based deduplication
- **Retention Policies** - Automatic cleanup of old backups
- **Integrity Verification** - Regular data integrity checks
- **Monitoring** - Healthchecks.io integration
- **Notifications** - Discord/Slack webhook alerts
- **Cloud Support** - Backblaze B2, AWS S3, MinIO, SFTP

## Quick Start

```bash
# Clone repository
git clone https://github.com/yourusername/restic-backup-manager.git
cd restic-backup-manager

# Copy environment template
cp .env.example .env

# Edit configuration
nano .env

# Deploy
docker-compose up -d

# Check status
docker-compose ps
```

## Architecture

```
┌─────────────────────────────────────────────────────┐
│              Restic Backup Manager                  │
├─────────────────────────────────────────────────────┤
│                                                     │
│  ┌─────────────┐  ┌─────────────┐  ┌───────────┐    │
│  │   Backup    │  │   Prune     │  │   Check   │    │
│  │  Container  │  │  Container  │  │ Container │    │
│  └──────┬──────┘  └──────┬──────┘  └─────┬─────┘    │
│         │                │               │          │
│         └────────────────┼───────────────┘          │
│                          │                          │
│         ┌────────────────┼────────────────┐         │
│         │                │                │         │
│    ┌────▼────┐    ┌──────▼─────┐    ┌─────▼────┐    │
│    │ backups │    │  restore   │    │  source  │    │
│    │ (repo)  │    │ (temp)     │    │  data    │    │
│    └─────────┘    └────────────┘    └──────────┘    │
│                                                     │
└─────────────────────────────────────────────────────┘
```

## Project Structure

```
restic-backup-manager/
├── docker-compose.yml       # Main orchestration
├── .env.example              # Environment template
├── backup-scripts/
│   ├── backup-status.sh    # Status dashboard
│   ├── restore-test.sh     # Test restore
│   ├── verify-backup.sh    # Integrity check
│   └── quick-stats.sh      # Quick stats
├── monitoring/
│   ├── healthcheck.sh      # Health check
│   └── monitor.sh           # Monitoring script
├── notifications/          # Optional notification scripts (removed)
└── docs/
    ├── setup.md            # Setup guide
    ├── restore-guide.md   # Restore instructions
    └── troubleshooting.md # Common issues
```

## Configuration

### Environment Variables

| Variable          | Description          | Default        |
| ----------------- | -------------------- | -------------- |
| `RESTIC_PASSWORD` | Encryption password  | (required)     |
| `BACKUP_CRON`     | Backup schedule      | `0 */12 * * *` |
| `KEEP_LAST`       | Keep last N backups  | 10             |
| `KEEP_DAILY`      | Keep daily backups   | 7              |
| `KEEP_WEEKLY`     | Keep weekly backups  | 5              |
| `KEEP_MONTHLY`    | Keep monthly backups | 12             |

### Backup Schedule Examples

```bash
# Every 6 hours
BACKUP_CRON="0 */6 * * *"

# Daily at midnight
BACKUP_CRON="0 0 * * *"

# Weekly on Sunday
BACKUP_CRON="0 0 * * 0"
```

## Usage

### View Backup Status

```bash
# Using script
./backup-scripts/backup-status.sh

# Or direct Docker
docker exec restic-backup restic snapshots
docker exec restic-backup restic stats
```

### Test Restore

```bash
# Run restore test
./backup-scripts/restore-test.sh

# Restore specific snapshot
./backup-scripts/restore-test.sh -s abc123
```

### Verify Backups

```bash
# Quick check
./backup-scripts/verify-backup.sh -t quick

# Full verification
./backup-scripts/verify-backup.sh -t read-data
```

## Monitoring

### Healthchecks.io

Add to `.env`:

```bash
HEALTHCHECK_URL_BACKUP=https://hc-ping.com/your-uuid
```

Notification webhooks (Discord/Slack) were removed from this distribution. If
you want notification support, add your own webhook scripts and update the
monitoring/verification scripts to call them.

## Cloud Storage

### Backblaze B2

```bash
RESTIC_BACKEND_TYPE=b2
B2_ACCOUNT_ID=your_id
B2_ACCOUNT_KEY=your_key
B2_BUCKET_NAME=bucket
```

### AWS S3

```bash
RESTIC_BACKEND_TYPE=s3
AWS_ACCESS_KEY_ID=key
AWS_SECRET_ACCESS_KEY=secret
S3_BUCKET_NAME=bucket
```

## Scripts

| Script             | Description                       |
| ------------------ | --------------------------------- |
| `backup-status.sh` | View backup status and statistics |
| `restore-test.sh`  | Test restore functionality        |
| `verify-backup.sh` | Verify backup integrity           |
| `quick-stats.sh`   | Quick JSON statistics             |

## Maintenance

### Update Images

```bash
docker-compose pull
docker-compose up -d
```

### Manual Operations

```bash
# Manual backup
docker exec restic-backup restic backup /mnt/volumes

# Manual prune
docker exec restic-prune restic forget --prune

# Manual check
docker exec restic-check restic check
```

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common issues.

## Reference

- [Restic Documentation](https://restic.readthedocs.io/)
- [Docker Compose](https://docs.docker.com/compose/)

## License

MIT License - See LICENSE file.

## Contributing

Contributions welcome! Please open an issue or PR.
