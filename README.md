# Dee Cycles – Health Checks and Recovery

Shell scripts that watch the Dee Cycles API, restart it automatically when it stops answering, and keep daily backups of the repair database that can be restored with one command. They run on the Google Cloud VM `bike-repair-vm` alongside the backend (`backend` branch) and the Nginx proxy (`feature/gcp-deployment` branch). This is an academic coursework prototype: use fictional customer data only.

## Requirements

- The backend and Nginx proxy already running on the VM (see the `backend` and `feature/gcp-deployment` branches)
- SSH access to the VM, with `sudo`
- Bash, `curl` and Docker (already on the VM)

No extra installation is needed: the scripts use only tools the VM already has.

## Project files

- `check.sh` – Level 1. Asks the API, through Nginx, whether it is healthy and prints `HEALTHY` or `NOT HEALTHY` with the time.
- `health-check.sh` – checks the API directly (port 5000) **and** through Nginx (port 8080), so a failure shows which layer broke. Exit code 0 = all passed, 1 = something failed.
- `auto-heal.sh` – runs `health-check.sh`; if it fails, restarts the API and Nginx containers, waits 30 seconds, checks again and logs the outcome.
- `backup.sh` – makes a safe copy of the repair database while the API is running, checks the copy is not damaged, and keeps the newest 7.
- `restore.sh` – puts a backup back. It backs up the current data first and will not run without `--yes`.
- `setup-schedule.sh` – one-time setup of the timer (cron): `auto-heal.sh` every 5 minutes and `backup.sh` daily at 02:00 UTC.

`auto-heal.sh` and `restore.sh` call `health-check.sh` and `backup.sh` by name, so keep those file names. The scripts find each other through the folder they sit in, so the folder can live anywhere on the VM.

## Get the scripts onto the VM

```bash
git clone --branch redundancy https://github.com/bmgcloudapplicationmanagement/main.git ~/redundancy
cd ~/redundancy/health-log
chmod +x *.sh
```

## Run a health check (Level 1)

```bash
./check.sh
```

Expected output: `2026-12-07 10:15:02 HEALTHY`.
`NOT HEALTHY` means the API did not answer through Nginx within 5 seconds.

To run it every 5 minutes and keep a history in `~/health.log`:

```bash
(crontab -l 2>/dev/null; echo "*/5 * * * * $HOME/redundancy/health-log/check.sh >> $HOME/health.log 2>&1") | crontab -
crontab -l
```

## Turn on automatic recovery and backups (Level 2)

```bash
sudo ./setup-schedule.sh
```

Expected output: `Installed. Running a first health check now:` followed by `PASS  API direct` and `PASS  API through Nginx`.
From then on `auto-heal.sh` runs every 5 minutes and `backup.sh` runs daily at 02:00 UTC. Level 2 replaces the Level 1 schedule, so the Level 1 cron line is no longer needed.

## Test that it heals itself

```bash
sudo docker stop dee-cycles-proxy
# wait up to 5 minutes for the next scheduled check, then:
sudo tail /var/log/dee-health.log
```

The log should show a `FAILED` line naming `API through Nginx`, then `Restarting API and Nginx containers`, then `RECOVERED after restart`.
`STILL FAILING after restart` means the problem needs a person to look at it.

## Back up and restore the database

```bash
sudo ./backup.sh                 # back up now
sudo ./restore.sh                # list the backups, newest first
sudo ./restore.sh /opt/dee-backups/repairs-YYYYMMDD-HHMMSS.db --yes
```

`backup.sh` prints `rows backed up: N` and `Backup saved: /opt/dee-backups/repairs-…db`.
`restore.sh` takes a fresh backup first, restores the chosen file, prints `rows restored: N` and runs a health check.

**A restore replaces every current repair request with the contents of the backup. Requests created after that backup are lost, apart from the safety copy taken just before the restore.**

## Files created on the VM

| Path | Created by | Contents |
| --- | --- | --- |
| `/etc/cron.d/dee-cycles-basic` | `setup-schedule.sh` | The Level 2 schedule |
| `/var/log/dee-health.log` | `auto-heal.sh` | `OK`, `FAILED`, `RECOVERED` and `STILL FAILING` history with times |
| `/opt/dee-backups/repairs-*.db` | `backup.sh` | Backup copies of the database; the newest 7 are kept |
| `/var/log/dee-backup.log` | the daily backup job | Backup results and any errors |
| `~/health.log` | the Level 1 cron line | `HEALTHY` / `NOT HEALTHY` history |

These files stay on the VM. Backups contain customer data, so they must never be committed to GitHub (`.db` files are already ignored by the backend's `.gitignore`).

## Settings

| Setting | Where it is set | Value | Purpose |
| --- | --- | --- | --- |
| Check interval | `setup-schedule.sh` | Every 5 minutes | How often `auto-heal.sh` checks the API |
| Backup time | `setup-schedule.sh` | 02:00 UTC daily | When `backup.sh` runs |
| Backups kept | `backup.sh` (`KEEP`) | 7 | Older backups are deleted |
| API address | `health-check.sh` | `127.0.0.1:5000` | The API container, checked directly |
| Proxy address | `check.sh`, `health-check.sh` | `127.0.0.1:8080` | The Nginx proxy, the route users take |
| Proxy container | `auto-heal.sh` | `dee-cycles-proxy` | Restarted when a check fails |
| API container | `auto-heal.sh`, `backup.sh`, `restore.sh` | Compose project `backend`, service `api` | Found automatically by its Docker labels |

If the ports or container names change on the VM, update them in these files.

## Recovery targets

- **RTO** (time to get the service back): 15 minutes. A failure is detected within 5 minutes and a restart takes under a minute.
- **RPO** (data that could be lost): up to 24 hours, because backups run daily.

## Testing

| Test | Status |
| --- | --- |
| `check.sh` against a simulated health endpoint on a local machine: `HEALTHY` when up, `NOT HEALTHY` when down | Done |
| Backup and restore logic on a test SQLite database: a request added after the backup was gone after the restore | Done |
| Shell syntax check of every script | Done |
| On `bike-repair-vm`: stop the proxy and confirm `FAILED` then `RECOVERED` in the log | Planned for the deployment demo (needs VM access) |
| On `bike-repair-vm`: back up, add a test request, restore, confirm the request is gone | Planned for the deployment demo (needs VM access) |

## Notes and limitations

- Do not commit backups, logs or the backend `.env` file to GitHub.
- One VM only: if the VM itself fails, nothing detects or replaces it.
- Backups are stored on the same VM disk, so they are lost if that disk is lost. Copy them to Cloud Storage or turn on disk snapshots before relying on them.
- `/api/health` confirms the API is running, not that its database works. A separate readiness check in the backend would close this gap.
- Docker's own restart policy only restarts a container that crashes, not one that hangs; `auto-heal.sh` covers that case.
- For higher availability, run several VMs across zones behind a load balancer with a shared database.
