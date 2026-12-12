# Dee Cycles – Backend

Python Flask API with SQLite for bicycle repair requests, run in a Docker container. This is an academic coursework prototype: use fictional customer data only.

## Requirements

- Docker Desktop, running
- PowerShell (Windows)

No Python installation is needed: the container includes everything.

All commands in this README are run from the `backend/` folder of the repository.

## Project files

- `Dockerfile` – Linux container (Python 3.12) running the API with Gunicorn on port 5000, as a non-root user.
- `compose.yaml` – API container with the persistent named volume `dee_cycles_sqlite`.
- `.env.example` – template for the private staff key; copy to `.env`.
- `api_examples/` – request JSON files and the expected health response.
- `dee_cycles_api/`, `run.py`, `requirements.txt` – the Flask backend that is built into the image.
- `scripts/inspect_database.py` – prints the 20 newest repair rows from a copy of the SQLite database (see "Inspect the database").
- `.github/workflows/ci.yml` – automatic checks on GitHub (see "Automated check" below).

## Start the API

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

## Create a repair and verify it survives container replacement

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

## Inspect the database (optional)

The database file lives inside the Docker volume, so copy it out of the running container first, then read it with the script. This needs Python 3.12+ on your computer; the script uses only the standard library, so no `pip install` is required.

```powershell
New-Item -ItemType Directory -Force data | Out-Null
docker compose cp api:/app/data/repairs.db .\data\repairs.db
python scripts/inspect_database.py
```

The script reads `data/repairs.db` by default (override with `$env:DATABASE_PATH`) and prints `id, customer_name, bicycle_type, service_type, status, created_at` for the 20 newest requests. The copy is a snapshot: repeat the `docker compose cp` command to refresh it. The `data/` folder is ignored by Git, so the copy is not committed. Use fictional data only and do not publish the output.

## Stop, restart and logs

```powershell
docker compose logs api        # view the API log
docker compose stop            # stop; data is kept
docker compose start           # start again
docker compose down            # remove the container; data is kept in the volume
```

**Do not run `docker compose down -v`: this deletes the named SQLite volume and all saved requests.**

## Environment variables

| Variable | Where it is set | Value | Purpose |
| --- | --- | --- | --- |
| `STAFF_API_KEY` | Your private `.env` file | Your own long random secret | Required for the GET and PATCH repair routes (header `X-Staff-Key`). Compose refuses to start if it is missing. |
| `DATABASE_PATH` | `compose.yaml` and `Dockerfile` | `/app/data/repairs.db` | SQLite location inside the mounted volume. |
| `PORT` | `compose.yaml` and `Dockerfile` | `5000` | Port the API listens on in the container. |

Only `STAFF_API_KEY` needs to be set in `.env`; the other two are fixed by the Docker files. The `.env` file must not be committed to GitHub. Do not use `secret123` or any demo key for deployment.

## API endpoints and JSON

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

## Automated check (GitHub Actions)

On every push, `.github/workflows/ci.yml` runs the tests, builds the Docker image, starts the container, checks `/api/health`, creates and reads back a repair request, then replaces the container and confirms the data is still there. A green tick on GitHub means all of these passed. The tests are not inside the image, so they run only in this automated check.

## Notes and limitations

- Do not commit the database, `.env` file or secret keys to GitHub.
- The container uses **Gunicorn** (`run:app`), not Flask's development server.
- The port is published on `127.0.0.1` only, so the API is reachable from the machine running Docker. Put a reverse proxy with HTTPS in front before exposing it publicly.
- The SQLite volume supports single-VM coursework persistence but is not a backup or a production multi-node database.
- Protect private endpoints behind proper authentication and HTTPS before any public production use.

## Customer frontend

The customer-facing Dee Cycles website is located in `frontend/`. It provides the responsive repair-request interface and connects to the Flask API through the `/api/repairs` endpoint.

### Frontend files

- `frontend/index.html` - Page structure, navigation, service information and repair request form.
- `frontend/style.css` - Forest-green and ivory design, responsive layout and accessibility styles.
- `frontend/script.js` - Validation, mobile navigation, image fallbacks and API submission logic.
- `frontend/README.md` - Frontend setup, integration and testing notes.

### Frontend features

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
