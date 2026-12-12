# Dee Cycles: Redundancy README

Bicycle repair request system built for Cloud Application Management. This is an academic coursework prototype; use fictional customer data only.

## Contents

1. [Frontend (customer website)](#frontend)
2. [Backend (Flask API and database)](#backend)
3. [Google Cloud deployment](#deployment)
4. [Staff dashboard](#staff-dashboard)
5. [Staff authentication gateway](#staff-gateway)
6. [Health checks, monitoring and backup](#monitoring)

---

<a id="frontend"></a>
## Dee Cycles Frontend

The `frontend` directory contains the customer-facing Dee Cycles bicycle repair website.

### Files

- `index.html` - Page structure, navigation, service information and repair request form.
- `style.css` - Forest-green and ivory visual design, responsive layout and accessibility styles.
- `script.js` - Form validation, mobile navigation, image fallbacks and Flask API submission logic.

### Running the frontend

The frontend is static and can be served by any web server. From the project root, it can be previewed with a local static server, for example:

```powershell
python -m http.server 8000 --directory frontend
```

Open `http://localhost:8000` in a browser. The repair form requires the Flask backend to be running at the same origin or to be provided through the deployment reverse proxy.

### Backend integration

The form sends a `POST` request to:

```text
/api/repairs
```

The JSON payload contains exactly these backend-supported fields:

```json
{
  "customer_name": "Customer Name",
  "email": "customer@example.com",
  "bicycle_type": "Road Bicycle",
  "service_type": "Basic",
  "description": "The bicycle has a brake problem."
}
```

Accepted service values are:

- `Basic`
- `Standard`
- `Deluxe`
- `Other`

The frontend expects a successful repair creation response to use HTTP `201` and to include a repair `id`. The returned reference number is shown to the customer. The frontend also handles validation errors, network failures, timeouts, unsuccessful HTTP responses and invalid JSON responses.

### Frontend behaviour

- Required fields are validated on input and blur.
- Validation errors remain visible until the relevant field becomes valid.
- Invalid forms cannot be submitted.
- Duplicate submissions are prevented while a request is active.
- Requests time out after ten seconds.
- The mobile menu closes after a navigation link is selected.
- Failed external images use fallback handling.
- Form controls and navigation support keyboard use and accessible feedback.

### Testing checklist

Before release, verify:

- JavaScript syntax with `node --check frontend/script.js`.
- Valid and invalid form submissions.
- Simultaneous display of validation errors.
- Error removal after fields become valid.
- Duplicate-submission prevention.
- Invalid JSON, HTTP failure, network failure and timeout handling.
- Successful HTTP 201 response and displayed repair reference number.
- Navigation links and mobile navigation.
- Browser console errors.
- Layouts at 375px, 768px, 1024px and 1440px widths.

Live API behaviour must be tested against the running Flask deployment before it is described as live integration testing.

---

<a id="backend"></a>
## Dee Cycles – Backend

Python Flask API with SQLite for bicycle repair requests, run in a Docker container. This is an academic coursework prototype: use fictional customer data only.

### Requirements

- Docker Desktop, running
- PowerShell (Windows)

No Python installation is needed: the container includes everything.

All commands in this README are run from the `backend/` folder of the repository.

### Project files

- `Dockerfile` – Linux container (Python 3.12) running the API with Gunicorn on port 5000, as a non-root user.
- `compose.yaml` – API container with the persistent named volume `dee_cycles_sqlite`.
- `.env.example` – template for the private staff key; copy to `.env`.
- `api_examples/` – request JSON files and the expected health response.
- `dee_cycles_api/`, `run.py`, `requirements.txt` – the Flask backend that is built into the image.
- `scripts/inspect_database.py` – prints the 20 newest repair rows from a copy of the SQLite database (see "Inspect the database").
- `.github/workflows/ci.yml` – automatic checks on GitHub (see "Automated check" below).

### Start the API

```powershell
cd backend
Copy-Item .env.example .env
notepad .env
# Set STAFF_API_KEY to your own long random secret; save.
# If you set STAFF_API_KEY earlier in this terminal, clear it so .env is used:
Remove-Item Env:STAFF_API_KEY -ErrorAction SilentlyContinue
docker compose up --build -d
docker compose ps
Invoke-RestMethod http://127.0.0.1:5000/api/health
```

Expected health JSON: `{"status":"healthy","service":"dee-cycles-backend"}`.
The Dockerfile contains a container health check; `docker compose ps` should report `healthy` after startup (allow up to about 40 seconds).

If port 5000 is already in use, stop whatever is using it first.

### Create a repair and verify it survives container replacement

```powershell
$created = Invoke-RestMethod -Method POST `
  -Uri http://127.0.0.1:5000/api/repairs `
  -ContentType 'application/json' `
  -InFile .\api_examples\create_repair.json
$created
$id = $created.id

# Enter the STAFF_API_KEY value you saved in .env; do not put it in frontend code.
$headers = @{ 'X-Staff-Key' = '<your-actual-secret>' }
Invoke-RestMethod -Method GET -Headers $headers `
  -Uri "http://127.0.0.1:5000/api/repairs/$id"

Invoke-RestMethod -Method PATCH -Headers $headers `
  -Uri "http://127.0.0.1:5000/api/repairs/$id" `
  -ContentType 'application/json' `
  -InFile .\api_examples\update_status.json

docker compose up -d --force-recreate
docker compose ps
# Wait until the API reports healthy before the next request.
Invoke-RestMethod -Method GET -Headers $headers `
  -Uri "http://127.0.0.1:5000/api/repairs/$id"
```

The final GET should return the same ID with `status` = `In Progress`.
The file `/app/data/repairs.db` is stored on the Docker named volume, not in the replaceable container.

### Inspect the database (optional)

The database file lives inside the Docker volume, so copy it out of the running container first, then read it with the script. This needs Python 3.12+ on your computer; the script uses only the standard library, so no `pip install` is required.

```powershell
New-Item -ItemType Directory -Force data | Out-Null
docker compose cp api:/app/data/repairs.db .\data\repairs.db
python scripts/inspect_database.py
```

The script reads `data/repairs.db` by default (override with `$env:DATABASE_PATH`) and prints `id, customer_name, bicycle_type, service_type, status, created_at` for the 20 newest requests. The copy is a snapshot: repeat the `docker compose cp` command to refresh it. The `data/` folder is ignored by Git, so the copy is not committed. Use fictional data only and do not publish the output.

### Stop, restart and logs

```powershell
docker compose logs api        # view the API log
docker compose stop            # stop; data is kept
docker compose start           # start again
docker compose down            # remove the container; data is kept in the volume
```

**Do not run `docker compose down -v`: this deletes the named SQLite volume and all saved requests.**

### Environment variables

| Variable | Where it is set | Value | Purpose |
| --- | --- | --- | --- |
| `STAFF_API_KEY` | Your private `.env` file | Your own long random secret | Required for the GET and PATCH repair routes (header `X-Staff-Key`). Compose refuses to start if it is missing. |
| `DATABASE_PATH` | `compose.yaml` and `Dockerfile` | `/app/data/repairs.db` | SQLite location inside the mounted volume. |
| `PORT` | `compose.yaml` and `Dockerfile` | `5000` | Port the API listens on in the container. |

Only `STAFF_API_KEY` needs to be set in `.env`; the other two are fixed by the Docker files. The `.env` file must not be committed to GitHub. Do not use `secret123` or any demo key for deployment.

### API endpoints and JSON

| Method | Endpoint | Purpose | Request body | Staff key |
| --- | --- | --- | --- | --- |
| GET | `/api/health` | Check server health | None | No |
| POST | `/api/repairs` | Create a repair request | `api_examples/create_repair.json` | No |
| GET | `/api/repairs` | List requests | None | Yes |
| GET | `/api/repairs/{id}` | Get one request | None | Yes |
| PATCH | `/api/repairs/{id}` | Update status | `api_examples/update_status.json` | Yes |

Staff-only requests require the header `X-Staff-Key` with the configured key.

- POST fields: `customer_name`, `email`, `bicycle_type`, `service_type`, `description`.
- Accepted service types: `Basic`, `Standard`, `Deluxe`, `Other`.
- Accepted status values: `Pending`, `In Progress`, `Completed`.
- `POST` returns HTTP 201 with `id`, `message`, `status`, and `created_at`.
- `GET /api/repairs/{id}` returns all stored fields; `GET /api/repairs` returns an array.
- `PATCH` returns `id`, `message`, `status`. Invalid JSON or values return HTTP 400.

### Automated check (GitHub Actions)

On every push, `.github/workflows/ci.yml` runs the tests, builds the Docker image, starts the container, checks `/api/health`, creates and reads back a repair request, then replaces the container and confirms the data is still there. A green tick on GitHub means all of these passed. The tests are not inside the image, so they run only in this automated check.

### Notes and limitations

- Do not commit the database, `.env` file or secret keys to GitHub.
- The container uses **Gunicorn** (`run:app`), not Flask's development server.
- The port is published on `127.0.0.1` only, so the API is reachable from the machine running Docker. Put a reverse proxy with HTTPS in front before exposing it publicly.
- The SQLite volume supports single-VM coursework persistence but is not a backup or a production multi-node database.
- Protect private endpoints behind proper authentication and HTTPS before any public production use.

### Customer frontend

The customer-facing Dee Cycles website is located in `frontend/`. It provides the responsive repair-request interface and connects to the Flask API through the `/api/repairs` endpoint.

#### Frontend files

- `frontend/index.html` - Page structure, navigation, service information and repair request form.
- `frontend/style.css` - Forest-green and ivory design, responsive layout and accessibility styles.
- `frontend/script.js` - Validation, mobile navigation, image fallbacks and API submission logic.
- `frontend/README.md` - Frontend setup, integration and testing notes.

#### Frontend features

- Responsive customer website for mobile, tablet and desktop screens.
- Client-side validation on input and blur.
- Field-level validation feedback and keyboard accessibility.
- Duplicate-submission protection and a ten-second request timeout.
- Network, HTTP and invalid-JSON error handling.
- Success confirmation only after HTTP 201 from the backend.
- Display of the returned repair reference number.
- Mobile navigation and external image fallback handling.

The frontend submits exactly five backend-supported JSON fields: `customer_name`, `email`, `bicycle_type`, `service_type` and `description`. Accepted service values are `Basic`, `Standard`, `Deluxe` and `Other`.

To preview the static frontend locally from the project root:

```powershell
python -m http.server 8000 --directory frontend
```

Open `http://localhost:8000` in a browser. Live API behaviour must be tested against the running Flask deployment before being described as live integration testing. See [`frontend/README.md`](frontend/README.md) for the complete frontend checklist.

---

<a id="deployment"></a>
## Google Cloud Infrastructure and Deployment

### Project Overview
This directory contains the infrastructure configuration, 
deployment scripts and documentation for the cloud-based 
bicycle repair tracking system.

### Objectives
- Provision cloud infrastructure on Google Cloud Platform.
- Configure a Compute Engine virtual machine.
- Install Docker and Docker Compose.
- Deploy the frontend and backend applications.
- Configure network access.
- Verify successful application deployment.

### Technologies
- Google Cloud Platform (GCP)
- Google Compute Engine
- Ubuntu Linux
- Docker
- Docker Compose
- Nginx
- GitHub

### Deployment Progress
- [x] Create individual GitHub branch
- [x] Create Google Cloud project
- [x] Configure billing and budget alerts
- [x] Provision virtual machine
- [x] Configure firewall rules
- [x] Install Docker and Docker Compose
- [x] Deploy test application
- [x] Deploy backend API
- [x] Configure internal Nginx reverse proxy
- [x] Deploy frontend
- [x] Complete backend API and persistence tests
- [x] Verify Nginx reverse proxy routing
- [x] Complete frontend and end-to-end testing
- [x] Finalise deployment documentation
### Google Cloud Project Configuration

- Project name: DBS Bike school project
- Project ID: dbs-bike-school-project
- Cloud provider: Google Cloud Platform
- Deployment model: Infrastructure as a Service (IaaS)
- Planned compute service: Google Compute Engine
### Docker Installation Verification

- Docker Engine version: 29.1.3
- Docker Compose version: 2.40.3
- Installation test: hello-world container
- Test result: Successful
- Date tested: 19 November 2026

The successful execution of the hello-world container
confirmed that the virtual machine supports containerised
application deployment and can retrieve images from Docker Hub.


### Backend and Reverse Proxy Deployment

The backend is maintained in the separate `backend`
Git branch and checked out alongside this repository.

The infrastructure branch provides:

- Nginx reverse proxy configuration
- Reusable backend and proxy deployment script
- Deployment status and verification evidence

See `DEPLOYMENT_STATUS.md` for completed tests.

On a configured VM with the backend checkout and
its private `.env` file available, run:

```bash
./deployment/deploy-backend-and-proxy.sh
```

Run the command above from this repository's root.

The API proxy is accessible locally at:

`http://127.0.0.1:8080/api/health`

Public HTTPS and multi-VM redundancy remain pending.

### Cloud Storage Backup Configuration

- [x] Configure private Cloud Storage backup bucket
- [x] Verify VM service account can upload to Cloud Storage
- [x] Integrate scheduled database backups
- [x] Verify off-site database recovery

### Integrated Frontend and API Preview

- [x] Deploy static frontend to GCP
- [x] Configure integrated Nginx preview
- [x] Verify frontend returns HTTP 200
- [x] Verify API health through integrated Nginx
- [x] Verify customer form submissions end to end
- [x] Build staff management dashboard
- [x] Implement secure staff authentication
- [ ] Configure public HTTPS

Configuration:
`deployment/nginx/integrated-preview.conf`

The frontend source is maintained separately in
the feature/frontend branch.

Local preview URL:
`http://127.0.0.1:8082/`

API health URL:
`http://127.0.0.1:8082/api/health`

See DEPLOYMENT_STATUS.md for verification results.

### Final Integrated Application Deployment

The Dee Cycles prototype runs on Google Compute Engine
using Docker, Flask, Nginx and persistent SQLite storage.

#### Application Architecture

Customer browser
    |
    v
Nginx integrated preview (127.0.0.1:8082)
    |
    +-- /           -> Dee Cycles customer frontend
    |
    +-- /api/       -> Flask backend (Docker service api:5000)
    |
    +-- /staff/     -> Staff dashboard via authentication gateway
    |
    +-- /staff-api/ -> Authenticated staff API gateway
    |
    +-- /staff/login -> Staff authentication gateway

Backend SQLite storage:
- Docker Compose project: backend
- Persistent volume: backend_dee_cycles_sqlite
- Container mount: /app/data

#### Running Application Containers

- dee-cycles-integrated-preview: port 8082
- dee-cycles-staff-gateway: port 5050
- dee-cycles-proxy: port 8080
- backend-api-1: port 5000

All published ports are bound to 127.0.0.1 on the VM.

#### Frontend Deployment Source

The final frontend was extracted from the approved
GitHub main branch into:

~/dee-cycles/final-release/frontend

The integrated Nginx preview mounts this directory
read-only at /usr/share/nginx/html.

The original frontend checkout is not the active
deployment source.

#### Verified End-to-End Workflow

The following workflow was completed successfully
using Google Cloud Shell Web Preview:

1. Open the Dee Cycles customer website.
2. Submit a fictional repair request.
3. Authenticate through the staff login.
4. Locate the submitted repair in the dashboard.
5. Update its status from Pending to In Progress.
6. Refresh and verify that the update persists.
7. Log out and confirm that protected access ends.

Additional verification:
- Customer website: HTTP 200
- Backend health endpoint: HTTP 200
- Staff login: HTTP 200
- Unauthenticated staff API: HTTP 401
- Nginx configuration validation: Successful
- Final frontend branding: Dee Cycles

#### Staff Security

The Flask staff gateway implements session-based
authentication, password-hash verification,
server-side backend API-key forwarding and CSRF
protection for state-changing requests.

Nginx rate limiting is configured for /staff/login.

Previously verified:
- Missing CSRF token: HTTP 403
- Excessive login attempts: HTTP 429
- Logout invalidates the staff session

#### Known Limitations

This remains a single-VM coursework prototype.

Public HTTPS is not configured. Secure-cookie
enforcement must be enabled before public deployment.

The prototype does not implement cloud payment
processing or automated customer notifications.
Workshop staff can continue to use telephone calls
and business-approved cash or transfer payments.

Full-VM failover and regional disaster recovery
have not been implemented.

---

<a id="staff-dashboard"></a>
## Dee Cycles Staff Management Dashboard

### Owner
Person 3 - GCP Deployment and Staff Interface

### Features
- Repair request overview
- Pending, In Progress and Completed counters
- Repair search and status filtering
- Individual repair details
- Repair status updates
- Responsive HTML/CSS interface

### Backend Integration
The dashboard expects the following protected endpoints:

- GET /staff-api/repairs
- GET /staff-api/repairs/{id}
- PATCH /staff-api/repairs/{id}

The protected gateway must forward requests to Person 2's
existing Flask API and attach the X-Staff-Key server-side.

### Security
The dashboard does not store or expose STAFF_API_KEY.

A secure server-side gateway and staff authentication
must be implemented before live staff operations.

The dashboard must not be publicly exposed without
authentication and HTTPS.

### Current Status
HTML, CSS and JavaScript implementation prepared.

Gateway integration, authentication, deployment and
end-to-end testing remain pending.

---

<a id="staff-gateway"></a>
## Dee Cycles Staff Authentication Gateway

### Owner
Person 3 - GCP Deployment and Staff Dashboard

### Overview
A Flask authentication gateway providing secure staff
access to the Dee Cycles repair management system.

### Architecture
Staff Browser
    |
Nginx Reverse Proxy
    |
Flask Staff Gateway
    |
Flask Backend API
    |
SQLite Database

### Features
- Staff password authentication
- Session-based access control
- CSRF protection for status updates
- Protected repair management endpoints
- Secure server-side API key forwarding
- Staff logout

### Routes
- GET /staff/login
- POST /staff/login
- GET /staff/
- GET /staff-api/session
- POST /staff-api/logout
- GET /staff-api/repairs
- GET /staff-api/repairs/{id}
- PATCH /staff-api/repairs/{id}
- GET /staff-api/health

### Deployment
The gateway runs in a separate Docker container
connected to the backend_default network.

The integrated Nginx preview serves the customer
website and routes staff requests to the gateway.

### Verified Tests
- Successful staff login
- Authenticated repair retrieval
- Repair status update through browser
- Missing CSRF token rejected: HTTP 403
- Unauthenticated API access rejected: HTTP 401
- Successful logout
- Access after logout rejected: HTTP 401

### Security
Credentials are stored in a private, Git-ignored
environment file.

The backend staff API key is never exposed in
client-side JavaScript.

Public HTTPS deployment and login rate limiting
remain outstanding.

### Project Status
Working prototype. Not production-ready.

---

<a id="monitoring"></a>
## Dee Cycles – Health Checks and Recovery

Shell scripts that monitor the Dee Cycles API, restart it automatically when it stops responding, and keep daily backups of the repair database that can be restored with a single command. They run on the Google Cloud VM `bike-repair-vm` alongside the backend and the gcp-deployment branch.

### Status

| Level | Scope | State |
| --- | --- | --- |
| 1 | Manual and scheduled health check (`check.sh`) | Implemented; health checks verified on `bike-repair-vm` (7 Dec 2026) |
| 2 | Automatic restart, daily backup and guarded restore | Implemented; backup, off-site upload and failed-upload handling verified on the VM (7 Dec 2026) |
| VM verification | Automatic recovery, isolated restore and scheduled backup on `bike-repair-vm` | Pending joint test with Person 3 |

### How it works

```
cron (every 5 min) ──> auto-heal.sh ──> health-check.sh ──┬─> API directly      127.0.0.1:5000/api/health
                                                          └─> API through Nginx 127.0.0.1:8080/api/health
                         │
                         └─ on failure: restart only the failed container (API or Nginx), re-check, log the outcome

cron (daily 02:00, VM time) ──> backup.sh ──┬─> /opt/dee-backups/repairs-<timestamp>.db        (local, newest 7 kept)
                                            └─> gs://dbs-bike-school-project-backups/<vm-name>/ (off-site)
```

Checking through Nginx as well as directly shows which layer has failed: if the proxy stops, the API can still report itself healthy while users receive an error.

### Requirements

- The backend and Nginx proxy running on the VM (see the `backend` and `feature/gcp-deployment` branches)
- SSH access to the VM with `sudo`
- Bash, `curl`, Docker, `gcloud` and `flock`, which are already installed on the VM
- VM access to the private bucket `dbs-bike-school-project-backups` (configured by Person 3)

`schedule.sh` checks these prerequisites before installing anything.

### Project files

All scripts are in the `health-log/` folder.

- `check.sh` – Level 1. Requests the health endpoint through Nginx and prints `HEALTHY` (exit code 0) or `NOT HEALTHY` (exit code 1) with a timestamp.
- `health-check.sh` – checks the API directly (port 5000) and through Nginx (port 8080), reporting `PASS` or `FAIL` for each. Exit code 0 means all checks passed; 1 means at least one failed.
- `auto-heal.sh` – runs `health-check.sh`; on failure, restarts only the failed container (the API, or just the Nginx proxy), re-checks every 5 seconds for up to 60 seconds and logs the outcome. Missing containers and failed restarts are logged as errors, and an unsuccessful recovery returns exit code 1. Only one run at a time.
- `backup.sh` – takes a consistent copy of the repair database while the API is running, verifies its integrity, saves it locally and uploads it to the private Cloud Storage bucket. Every failure is logged as an error; older local backups are pruned (newest 7 kept) only after a successful upload. Only one backup at a time.
- `restore.sh` – `--test` restores a backup into a separate throwaway copy and checks it without touching the live database; `--yes` restores into the live database after taking a safety backup.
- `schedule.sh` – one-time setup of the cron schedule: `auto-heal.sh` every 5 minutes and `backup.sh` daily at 02:00 in the VM's timezone. Checks prerequisites, sets the search path cron needs to find `gcloud`, and prints the timezone.

`auto-heal.sh` and `restore.sh` call `health-check.sh` and `backup.sh` by name, so these file names must not change. The scripts locate each other through their own folder, so `health-log/` can be placed anywhere on the VM.

### Installation

```bash
git clone --branch redundancy https://github.com/bmgcloudapplicationmanagement/main.git ~/redundancy
cd ~/redundancy/health-log
chmod +x *.sh
```

### Level 1: health check

```bash
./check.sh
```

Expected output: `2026-12-07 10:15:02 HEALTHY`. `NOT HEALTHY` means the API did not respond through Nginx within 5 seconds.

To run the check every 5 minutes and record the results in `~/health.log`:

```bash
(crontab -l 2>/dev/null; echo "*/5 * * * * $HOME/redundancy/health-log/check.sh >> $HOME/health.log 2>&1") | crontab -
crontab -l
```

### Level 2: automatic recovery and backups

```bash
sudo ./schedule.sh
```

Expected output: `Installed. Cron uses the VM's timezone: …`, then `PASS  API direct` and `PASS  API through Nginx`.

From this point `auto-heal.sh` runs every 5 minutes and `backup.sh` runs daily at 02:00 VM time. Level 2 supersedes the Level 1 schedule, which can then be removed with `crontab -e`.

#### Verify self-healing

```bash
sudo docker stop dee-cycles-proxy
# wait up to 5 minutes for the next scheduled check
sudo tail /var/log/dee-health.log
```

The log should record `FAILED` (naming `API through Nginx`), then `Restarting proxy container (dee-cycles-proxy)`, then `RECOVERED after restarting the proxy`. Only the proxy is restarted, because the API still answers directly. `STILL FAILING after recovery attempt` or an `ERROR` line indicates a fault that requires manual investigation.

#### Back up and restore

```bash
sudo ./backup.sh                 # take a backup now
sudo ./restore.sh                # list backups, newest first
sudo ./restore.sh /opt/dee-backups/repairs-YYYYMMDD-HHMMSS.db --test   # isolated test, live data untouched
sudo ./restore.sh /opt/dee-backups/repairs-YYYYMMDD-HHMMSS.db --yes    # live restore
```

`backup.sh` uses SQLite's online backup API, so the copy is consistent while the API is running, and checks the copy's integrity before keeping it. Each run logs timestamped lines (`Backup started`, `Backup saved locally`, `Off-site upload OK`, `Backup finished`) and uploads the backup to `gs://dbs-bike-school-project-backups/<vm-name>/`.

| Exit code | Meaning |
| --- | --- |
| 0 | Local and off-site backup succeeded |
| 1 | Local backup failed; no backup taken |
| 2 | Local backup saved, but the off-site upload failed (logged as `ERROR`); older local backups are kept |

`restore.sh --test` runs a throwaway container from the API's image, with no network, restores the backup into a separate SQLite file, checks its integrity and prints the row count and the latest record IDs. It prints `TEST PASSED` without changing the live database. Run it before any live restore.

`restore.sh --yes` takes a safety backup, restores the selected file into the live database, reports `rows restored: N` and runs a health check. If only the off-site upload of the safety backup fails, it warns and continues; if the safety backup itself fails, it cancels without changing anything.

> **Warning:** a live restore (`--yes`) replaces all current repair requests with the contents of the backup. Requests created after that backup are lost, except in the safety copy taken immediately before the restore. Only run it once the team has agreed and a verified safety copy exists.

### Files created on the VM

| Path | Created by | Contents |
| --- | --- | --- |
| `/etc/cron.d/dee-cycles-basic` | `schedule.sh` | Level 2 schedule |
| `/var/log/dee-health.log` | `auto-heal.sh` | `OK`, `FAILED`, `RECOVERED`, `ERROR` and `STILL FAILING` entries with timestamps |
| `/opt/dee-backups/repairs-*.db` | `backup.sh` | Database backups (newest 7 retained) |
| `/var/log/dee-backup.log` | daily backup job | Timestamped record of every scheduled backup, including off-site upload results and errors |
| `gs://dbs-bike-school-project-backups/<vm-name>/` | `backup.sh` | Off-site copies of each backup |
| `~/health.log` | Level 1 cron entry | `HEALTHY` / `NOT HEALTHY` history |

Apart from the off-site copies, these files remain on the VM. Backups contain customer data and must never be committed to GitHub; `.db` files are already excluded by the backend's `.gitignore`.

### Configuration

| Setting | Location | Value | Purpose |
| --- | --- | --- | --- |
| Check interval | `schedule.sh` | Every 5 minutes | Frequency of `auto-heal.sh` |
| Backup time | `schedule.sh` | 02:00 daily, VM timezone (check with `timedatectl`) | When `backup.sh` runs |
| Recovery wait | `auto-heal.sh` (`WAIT_SECS`) | 60 seconds | How long to wait for recovery after a restart |
| Backups retained | `backup.sh` (`KEEP`) | 7 | Older local backups are deleted after a successful upload |
| Off-site bucket | `backup.sh` (`BACKUP_BUCKET`) | `dbs-bike-school-project-backups` | Private Cloud Storage bucket (europe-west1) for off-site copies |
| API address | `health-check.sh` | `127.0.0.1:5000` | API container, checked directly |
| Proxy address | `check.sh`, `health-check.sh` | `127.0.0.1:8080` | Nginx proxy, the route users take |
| Proxy container | `auto-heal.sh` | `dee-cycles-proxy` | Restarted when only the proxy fails |
| API container | `auto-heal.sh`, `backup.sh`, `restore.sh` | Compose project `backend`, service `api` | Located by its Docker labels |

Update these files if ports or container names change on the VM.

### Recovery objectives

These are design objectives, not yet measured. They will be confirmed or revised by a recovery test on `bike-repair-vm`.

| Objective | Target | Basis | Measured |
| --- | --- | --- | --- |
| Recovery time (RTO) | 15 minutes | Failure detected within 5 minutes; container restart completes in under a minute | Pending |
| Recovery point (RPO) | 24 hours | Backups run once a day | Pending |

A proxy or API failure test measures recovery from a service interruption on the VM. It does not demonstrate recovery from the loss of the whole VM.

### Testing

| Test | Result |
| --- | --- |
| `bike-repair-vm` (7 Dec 2026): `health-check.sh`, API direct and through Nginx | Passed |
| `bike-repair-vm` (7 Dec 2026): `backup.sh` – local backup and upload to `gs://dbs-bike-school-project-backups/bike-repair-vm/`, exit code 0, completed in 7 seconds | Passed |
| `bike-repair-vm` (7 Dec 2026): forced off-site upload failure – exit code 2, local backup kept | Passed |
| `bike-repair-vm` (7 Dec 2026): cron service active | Passed |
| `auto-heal.sh` with simulated failures (local machine): proxy-only failure restarts only the proxy; API failure restarts the API (and the proxy if still needed); missing container, failed restart, no recovery and Docker not responding each return exit code 1 with an `ERROR` or `STILL FAILING` entry | Passed |
| `backup.sh` with simulated failures (local machine): failed `docker cp` and empty copy return exit code 1; failed upload returns exit code 2 without pruning; temporary copy always removed | Passed |
| `restore.sh --test` on a test SQLite database (local machine): restored into a separate file, original unchanged | Passed |
| `check.sh` (local machine): exit code 0 when healthy, 1 when not | Passed |
| Shell syntax check of all scripts | Passed |
| `bike-repair-vm`: stop the proxy and confirm `FAILED` then `RECOVERED` in the log | Pending (joint test) |
| `bike-repair-vm`: `restore.sh --test` on a real backup | Pending (joint test) |
| `bike-repair-vm`: scheduled 02:00 backup recorded in `/var/log/dee-backup.log` | Pending (joint test) |

### Limitations and next steps

| Limitation | Recommended next step |
| --- | --- |
| Single VM: a VM failure is neither detected nor recovered | Several VMs across zones behind a load balancer, with a shared database |
| Recovery objectives are not yet measured | Complete the joint recovery tests and record the measured times |
| `/api/health` confirms the API is running, not that the database is usable | A readiness endpoint in the backend that queries the database |
| No one is notified of an outage | Cloud Monitoring uptime check with email alerts |

Docker's restart policy restarts containers that crash but not those that hang; `auto-heal.sh` covers that case. Do not commit backups, logs or the backend `.env` file to GitHub.
