# Restic Backup Restore Guide

This guide covers how to restore data from your Restic backups.

## Methods

1. **Using restore scripts** (recommended)
2. **Using Docker exec**
3. **Using restic mount**

---

## Method 1: Using Restore Scripts

### Quick Restore Test

Test that your backups work:

```bash
# Make script executable
chmod +x backup-scripts/restore-test.sh

# Run restore test
./backup-scripts/restore-test.sh
```

This will:
- Find the latest snapshot
- Restore to `/tmp-for-restore`
- Verify the restore
- Clean up old test restores

### Restore Specific Snapshot

```bash
# List snapshots first
docker exec restic-backup restic snapshots

# Restore specific snapshot
./backup-scripts/restore-test.sh -s abc123def
```

### Custom Restore Location

```bash
./backup-scripts/restore-test.sh -t /custom/path
```

---

## Method 2: Using Docker Exec

### List Available Snapshots

```bash
# List all snapshots
docker exec restic-backup restic snapshots

# Show with details
docker exec restic-backup restic snapshots --json | jq
```

### Restore Latest Snapshot

```bash
# Restore to restore folder
docker exec restic-backup restic restore latest --target /tmp-for-restore

# Restore to specific location
docker exec restic-backup restic restore latest --target /path/to/restore
```

### Restore Specific Snapshot

```bash
# Get snapshot ID from list
docker exec restic-backup restic snapshots

# Restore specific snapshot
docker exec restic-backup restic restore SNAPSHOT_ID --target /tmp-for-restore
```

### Restore Individual Files

```bash
# Restore specific file
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include path/to/file.txt

# Restore directory
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include path/to/directory/
```

### Verify Restore

```bash
# Check restored files
ls -la /tmp-for-restore/

# Verify specific file
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include myfile.txt
    cat /tmp-for-restore/myfile.txt
```

---

## Method 3: Using Restic Mount

### Mount Backup as Filesystem

```bash
# Create mount point
mkdir -p /mnt/restic-snapshots

# Mount (blocks until Ctrl+C)
docker run --rm -it \
    -v restic-backups:/restic \
    -v /mnt/restic-snapshots:/mount \
    -e RESTIC_PASSWORD=your_password \
    mazzolino/restic \
    mount /mount

# Browse snapshots
ls -la /mnt/restic-snapshots/snapshots/
```

---

## Restore Scenarios

### Scenario 1: Accidental Deletion

```bash
# Find when file was deleted (check snapshots)
docker exec restic-backup restic snapshots --json | jq '.[] | .time'

# Restore from before deletion
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --exclude "**" \
    --include path/to/deleted/file
```

### Scenario 2: Corrupted Data

```bash
# Stop affected service
docker-compose stop myservice

# Restore entire volume
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore

# Copy restored files
cp -r /tmp-for-restore/* /path/to/volume/

# Restart service
docker-compose start myservice
```

### Scenario 3: Full System Recovery

1. **Reinstall Docker** on new machine

2. **Clone backup repository**:
   ```bash
   # If using NAS, mount it
   # If using cloud, configure access
   ```

3. **Deploy Restic containers**:
   ```bash
   docker-compose up -d
   ```

4. **Verify backup**:
   ```bash
   docker exec restic-backup restic snapshots
   ```

5. **Restore data**:
   ```bash
   docker exec restic-backup restic restore latest --target /tmp/restore
   ```

---

## Partial Restore

### Restore Single File

```bash
# Restore specific file
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include /data/config.yaml
```

### Restore Directory

```bash
# Restore specific directory
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include /data/important/
```

### Restore Multiple Paths

```bash
# Restore multiple paths
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore \
    --include /data/ \
    --include /config/
```

---

## Emergency Restore (Single Command)

For quick emergency restore:

```bash
# One-liner to restore latest to /tmp-emergency
docker exec restic-backup sh -c 'restic restore latest --target /tmp-emergency'
```

---

## Verification

Always verify your restores:

```bash
# Check file count
find /tmp-for-restore -type f | wc -l

# Check file integrity
docker exec restic-backup restic restore latest \
    --target /tmp-for-restore --verify

# Compare with source
diff -r /source /tmp-for-restore
```

---

## Best Practices

1. **Test restores regularly** - Use the automated test script
2. **Document important snapshots** - Use tags
3. **Keep multiple restore locations** - Test different scenarios
4. **Verify after restore** - Check file integrity
5. **Practice DR** - Do a full restore演练

---

## Troubleshooting

See [troubleshooting.md](troubleshooting.md) for common restore issues.
