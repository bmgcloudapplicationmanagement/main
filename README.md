# health-log: health checks and recovery

**Owner:** Eno (Person 4, backup and recovery)

Watches the Dee Cycles app so a failure is noticed and fixed quickly, and
keeps daily copies of the repair data so it can be restored. Built on
Ramya's backend (`backend` branch) and Oladipo's deployment
(`feature/gcp-deployment` branch) on the Google Cloud VM `bike-repair-vm`.

```
Request path checked:  VM -> Nginx proxy (127.0.0.1:8080) -> API (127.0.0.1:5000) /api/health
```

## Files

| File | Level | What it does |
|---|---|---|
| `check.sh` | 1 | Asks the app through Nginx if it is healthy; prints `HEALTHY` or `NOT HEALTHY` with the time |
| `health-check.sh` | 2 | Checks the API directly **and** through Nginx, so it shows which layer failed; exit code 0 = pass, 1 = fail |
| `auto-heal.sh` | 2 | Runs `health-check.sh`; if it fails, restarts the API and Nginx containers, waits 30 s, checks again and logs the result |
| `backup.sh` | 2 | Safe copy of the repair database while the app runs (SQLite backup), checks the copy is not damaged, keeps the newest 7 |
| `restore.sh` | 2 | Puts a backup back; backs up the current data first and needs `--yes` |
| `setup-schedule.sh` | 2 | One-time setup of the timer (cron): `auto-heal.sh` every 5 minutes, `backup.sh` daily at 02:00 UTC |

`auto-heal.sh` and `restore.sh` call `health-check.sh` and `backup.sh` by
name, so keep those names. All scripts find each other through the folder
they are in, so the folder can live anywhere on the VM.

## Get the files onto the VM

```bash
git clone --branch redundancy https://github.com/bmgcloudapplicationmanagement/main.git ~/redundancy
cd ~/redundancy/health-log
chmod +x *.sh
```

## Level 1: basic health check

```bash
./check.sh
# every 5 minutes, results in health.log:
(crontab -l 2>/dev/null; echo "*/5 * * * * $HOME/redundancy/health-log/check.sh >> $HOME/health.log 2>&1") | crontab -
```

## Level 2: automatic restart, backup and restore

```bash
sudo ./setup-schedule.sh          # schedules auto-heal + daily backup, runs a first check
```

Use Level 1 **or** Level 2: Level 2's `auto-heal.sh` already runs the
health check every 5 minutes, so the Level 1 schedule is not needed once
Level 2 is set up.

Useful commands:

| Task | Command |
|---|---|
| Check now | `sudo ./health-check.sh` |
| See health history | `sudo tail /var/log/dee-health.log` |
| Back up now | `sudo ./backup.sh` |
| List backups | `sudo ./restore.sh` |
| Restore one | `sudo ./restore.sh /opt/dee-backups/repairs-YYYYMMDD-HHMMSS.db --yes` |

### Files created on the VM when it runs (never committed)

| Path | Created by |
|---|---|
| `/etc/cron.d/dee-cycles-basic` | `setup-schedule.sh` (the schedule) |
| `/var/log/dee-health.log` | `auto-heal.sh` (OK / FAILED / RECOVERED history) |
| `/opt/dee-backups/repairs-*.db` | `backup.sh` (newest 7 kept) |
| `/var/log/dee-backup.log` | the daily backup job |

Backups contain customer data, so they stay on the VM and are never
added to GitHub (`.db` files are ignored by the backend's `.gitignore`).

## Targets

- **RTO** (time to recover): 15 minutes
- **RPO** (data that could be lost): up to 24 hours (daily backup)

## Testing

| Test | Status |
|---|---|
| `check.sh` against a simulated health endpoint on a local machine: `HEALTHY` when up, `NOT HEALTHY` when down | Done |
| Backup and restore logic on a test SQLite database: data added after the backup was gone after restore | Done |
| All scripts pass a shell syntax check | Done |
| On `bike-repair-vm`: stop the Nginx proxy, watch `auto-heal.sh` log FAILED then RECOVERED | Planned for the deployment demo (needs VM access) |
| On `bike-repair-vm`: back up, add a test repair, restore, confirm it is gone | Planned for the deployment demo (needs VM access) |

## Limits

- One VM: if the VM itself fails, nothing notices or recovers it.
- Backups sit on the same VM disk, so they are lost if that disk is lost.
- `/api/health` confirms the app is running, not that its database works.

## Next steps

- Database "ready" check (`/api/health/ready`) in the backend (Ramya).
- Copy backups off the VM to Cloud Storage and add daily disk snapshots.
- Email alert through a Cloud Monitoring uptime check.
- Later: several VMs across zones behind a load balancer, with a shared
  database, so one failed VM does not take the app down.
