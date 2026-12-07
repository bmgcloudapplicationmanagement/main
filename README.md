# Dee Cycles – Health Checks and Recovery

Shell scripts that monitor the Dee Cycles API, restart it automatically when it stops responding, and keep daily backups of the repair database that can be restored with a single command. They run on the Google Cloud VM `bike-repair-vm` alongside the backend and the gcp-deployment branch.

## Status

| Level | Scope | State |
| --- | --- | --- |
| 1 | Manual and scheduled health check (`check.sh`) | Implemented; logic tested locally |
| 2 | Automatic restart, daily backup and guarded restore | Implemented; logic tested locally |
| VM verification | Failure and restore tests on `bike-repair-vm` | Planned for the deployment demonstration |

## How it works

```
cron (every 5 min) ──> auto-heal.sh ──> health-check.sh ──┬─> API directly      127.0.0.1:5000/api/health
                                                          └─> API through Nginx 127.0.0.1:8080/api/health
                         │
                         └─ on failure: restart API + Nginx containers, re-check, log the outcome

cron (daily 02:00 UTC) ──> backup.sh ──┬─> /opt/dee-backups/repairs-<timestamp>.db        (local, newest 7 kept)
                                       └─> gs://dbs-bike-school-project-backups/<vm-name>/ (off-site)
```

Checking through Nginx as well as directly shows which layer has failed: if the proxy stops, the API can still report itself healthy while users receive an error.

## Requirements

- The backend and Nginx proxy running on the VM (see the `backend` and `feature/gcp-deployment` branches)
- SSH access to the VM with `sudo`
- Bash, `curl` and Docker, which are already installed on the VM

No additional software is required.

## Project files

All scripts are in the `health-log/` folder.

- `check.sh` – Level 1. Requests the health endpoint through Nginx and prints `HEALTHY` or `NOT HEALTHY` with a timestamp.
- `health-check.sh` – checks the API directly (port 5000) and through Nginx (port 8080), reporting `PASS` or `FAIL` for each. Exit code 0 means all checks passed; 1 means at least one failed.
- `auto-heal.sh` – runs `health-check.sh`; on failure, restarts the API and Nginx containers, waits 30 seconds, re-checks and logs the outcome.
- `backup.sh` – takes a consistent copy of the repair database while the API is running, verifies its integrity, retains the newest 7 copies locally and uploads each one to the private Cloud Storage bucket. Upload failures are logged as errors.
- `restore.sh` – restores a chosen backup. It first backs up the current data and requires `--yes` to proceed.
- `schedule.sh` – one-time setup of the cron schedule: `auto-heal.sh` every 5 minutes and `backup.sh` daily at 02:00 UTC.

`auto-heal.sh` and `restore.sh` call `health-check.sh` and `backup.sh` by name, so these file names must not change. The scripts locate each other through their own folder, so `health-log/` can be placed anywhere on the VM.

## Installation

```bash
git clone --branch redundancy https://github.com/bmgcloudapplicationmanagement/main.git ~/redundancy
cd ~/redundancy/health-log
chmod +x *.sh
```

## Level 1: health check

```bash
./check.sh
```

Expected output: `2026-12-07 10:15:02 HEALTHY`. `NOT HEALTHY` means the API did not respond through Nginx within 5 seconds.

To run the check every 5 minutes and record the results in `~/health.log`:

```bash
(crontab -l 2>/dev/null; echo "*/5 * * * * $HOME/redundancy/health-log/check.sh >> $HOME/health.log 2>&1") | crontab -
crontab -l
```

## Level 2: automatic recovery and backups

```bash
sudo ./schedule.sh
```

Expected output: `Installed. Running a first health check now:`, followed by `PASS  API direct` and `PASS  API through Nginx`.

From this point `auto-heal.sh` runs every 5 minutes and `backup.sh` runs daily at 02:00 UTC. Level 2 supersedes the Level 1 schedule, which can then be removed with `crontab -e`.

### Verify self-healing

```bash
sudo docker stop dee-cycles-proxy
# wait up to 5 minutes for the next scheduled check
sudo tail /var/log/dee-health.log
```

The log should record `FAILED` (naming `API through Nginx`), then `Restarting API and Nginx containers`, then `RECOVERED after restart`. `STILL FAILING after restart` indicates a fault that requires manual investigation.

### Back up and restore

```bash
sudo ./backup.sh                 # take a backup now
sudo ./restore.sh                # list backups, newest first
sudo ./restore.sh /opt/dee-backups/repairs-YYYYMMDD-HHMMSS.db --yes
```

`backup.sh` uses SQLite's online backup API, so the copy is consistent while the API is running, and checks the copy's integrity before keeping it. Each run logs timestamped lines (`Backup started`, `Backup saved locally`, `Off-site upload OK`, `Backup finished`) and uploads the backup to `gs://dbs-bike-school-project-backups/<vm-name>/`.

| Exit code | Meaning |
| --- | --- |
| 0 | Local and off-site backup succeeded |
| 1 | Local backup failed; no backup taken |
| 2 | Local backup saved, but the off-site upload failed (logged as `ERROR`) |

`restore.sh` takes a safety backup, restores the selected file, reports `rows restored: N` and runs a health check. If only the off-site upload of the safety backup fails, it warns and continues; if the safety backup itself fails, it cancels without changing anything.

> **Warning:** a restore replaces all current repair requests with the contents of the backup. Requests created after that backup are lost, except in the safety copy taken immediately before the restore.

## Files created on the VM

| Path | Created by | Contents |
| --- | --- | --- |
| `/etc/cron.d/dee-cycles-basic` | `schedule.sh` | Level 2 schedule |
| `/var/log/dee-health.log` | `auto-heal.sh` | `OK`, `FAILED`, `RECOVERED` and `STILL FAILING` entries with timestamps |
| `/opt/dee-backups/repairs-*.db` | `backup.sh` | Database backups (newest 7 retained) |
| `/var/log/dee-backup.log` | daily backup job | Timestamped record of every scheduled backup, including off-site upload results and errors |
| `gs://dbs-bike-school-project-backups/<vm-name>/` | `backup.sh` | Off-site copies of each backup |
| `~/health.log` | Level 1 cron entry | `HEALTHY` / `NOT HEALTHY` history |

Apart from the off-site copies, these files remain on the VM. Backups contain customer data and must never be committed to GitHub; `.db` files are already excluded by the backend's `.gitignore`.

## Configuration

| Setting | Location | Value | Purpose |
| --- | --- | --- | --- |
| Check interval | `schedule.sh` | Every 5 minutes | Frequency of `auto-heal.sh` |
| Backup time | `schedule.sh` | 02:00 UTC daily | When `backup.sh` runs |
| Backups retained | `backup.sh` (`KEEP`) | 7 | Older local backups are deleted |
| Off-site bucket | `backup.sh` (`BACKUP_BUCKET`) | `dbs-bike-school-project-backups` | Private Cloud Storage bucket (europe-west1) for off-site copies |
| API address | `health-check.sh` | `127.0.0.1:5000` | API container, checked directly |
| Proxy address | `check.sh`, `health-check.sh` | `127.0.0.1:8080` | Nginx proxy, the route users take |
| Proxy container | `auto-heal.sh` | `dee-cycles-proxy` | Restarted when a check fails |
| API container | `auto-heal.sh`, `backup.sh`, `restore.sh` | Compose project `backend`, service `api` | Located by its Docker labels |

Update these files if ports or container names change on the VM.

## Recovery objectives

These are design objectives, not yet measured. They will be confirmed or revised by a recovery test on `bike-repair-vm`.

| Objective | Target | Basis | Measured |
| --- | --- | --- | --- |
| Recovery time (RTO) | 15 minutes | Failure detected within 5 minutes; container restart completes in under a minute | Pending |
| Recovery point (RPO) | 24 hours | Backups run once a day | Pending |

## Testing

| Test | Result |
| --- | --- |
| `check.sh` against a simulated health endpoint (local machine): `HEALTHY` when available, `NOT HEALTHY` when stopped | Passed |
| Backup and restore logic on a test SQLite database: a record added after the backup was absent after restore | Passed |
| `backup.sh` and `restore.sh` with simulated failures (local machine): off-site upload failure reported as `ERROR` with exit code 2, missing API container and failed copy with exit code 1; restore continues on exit 2 and cancels otherwise | Passed |
| Shell syntax check of all scripts | Passed |
| `bike-repair-vm`: stop the proxy and confirm `FAILED` then `RECOVERED` in the log | Planned (deployment demonstration; requires VM access) |
| `bike-repair-vm`: back up, add a test record, restore and confirm the record is removed | Planned (deployment demonstration; requires VM access) |

## Limitations and next steps

| Limitation | Recommended next step |
| --- | --- |
| Single VM: a VM failure is neither detected nor recovered | Several VMs across zones behind a load balancer, with a shared database |
| Off-site copies depend on the bucket and VM permissions being in place | Bucket `dbs-bike-school-project-backups` and VM write access being configured by Person 3; verify with a first scheduled run |
| `/api/health` confirms the API is running, not that the database is usable | A readiness endpoint in the backend that queries the database |
| No one is notified of an outage | Cloud Monitoring uptime check with email alerts |

Docker's restart policy restarts containers that crash but not those that hang; `auto-heal.sh` covers that case. Do not commit backups, logs or the backend `.env` file to GitHub.
