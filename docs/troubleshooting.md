# Restic Backup Troubleshooting Guide

Common issues and solutions for the Restic Backup Manager.

## Table of Contents

1. [Container Issues](#container-issues)
2. [Backup Failures](#backup-failures)
3. [Restore Problems](#restore-problems)
4. [Performance Issues](#performance-issues)
5. [Network/Storage Issues](#networkstorage-issues)

---

## Healthcheck Issues

### Healthchecks.io Not Working

**Solutions**:

```bash
# Verify URL is correct
echo $HEALTHCHECK_URL_BACKUP

# Test manually
curl -s $HEALTHCHECK_URL_BACKUP

# Check container can reach internet
docker exec restic-backup ping healthchecks.io
```

---

## Monitoring Issues

Notification webhook support (Discord/Slack) was removed from this distribution.
If you added custom webhook support, test your webhook endpoints directly and
verify the corresponding environment variables are set in your `.env` file.

---

## Emergency Procedures

### Complete Repository Reset

⚠️ **WARNING**: This deletes all backups!

```bash
# 1. Stop containers
docker-compose down

# 2. Delete backup volume
rm -rf ./backups/*

# 3. Start fresh
docker-compose up -d

# 4. Initialize new repository
docker exec restic-backup restic init
```

### Recover from Lost Password

⚠️ **WARNING**: Cannot be done! Password is unrecoverable.

If password is lost, backups are unrecoverable. This is by design for security.

### Export/Import Repository

```bash
# Export (backup the backup)
restic -r /path/to/repo export --export-file export.tar.gz

# Import to new location
restic -r new-repo import export.tar.gz
```

---

## Getting Help

### Enable Debug Logging

```bash
# Add to docker-compose.yml
environment:
  DEBUG: "true"
  RESTIC_BACKUP_ARGS: "--verbose --verbose"
```

### Gather Debug Info

```bash
# Container status
docker-compose ps

# Container logs
docker-compose logs > debug.log

# Restic version
docker exec restic-backup restic version

# Repository info
docker exec restic-backup restic stats

# Save this output when asking for help
```

---

## Preventive Measures

1. **Regular testing** - Run restore tests monthly
2. **Monitor disk space** - Keep >20% free
3. **Test notifications** - Verify alerts work
4. **Check logs** - Review weekly
5. **Update regularly** - Keep images current
