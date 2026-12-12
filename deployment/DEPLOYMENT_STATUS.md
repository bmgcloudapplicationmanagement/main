# Dee Cycles: GCP Deployment Progress

## Date: 30 November 2026

## Infrastructure

- Google Cloud project: dbs-bike-school-project
- Compute Engine VM: bike-repair-vm
- Zone: europe-west1-b
- Operating system: Ubuntu 24.04 LTS
- Container platform: Docker and Docker Compose

## Backend Deployment

The Flask backend was cloned from the separate
backend branch and deployed using Docker Compose.

Verified:
- Docker image built successfully
- Gunicorn application running
- Docker container reported healthy
- API accessible at 127.0.0.1:5000
- GET /api/health returned HTTP 200
- POST /api/repairs returned HTTP 201
- Staff-authenticated GET /api/repairs returned HTTP 200
- Repair request ID 1 was created successfully
- SQLite record survived a Docker container restart

## Nginx Reverse Proxy

Nginx was deployed as a separate Docker container.

Configuration:
- Container name: dee-cycles-proxy
- Internal host binding: 127.0.0.1:8080
- Docker network: backend_default
- Backend target: http://api:5000
- API route: /api/

Verified:
- GET /api/health through Nginx returned HTTP 200
- Response confirmed dee-cycles-backend was healthy

## Deployment Architecture

Current request flow:

Local HTTP client
    |
Nginx reverse proxy (127.0.0.1:8080)
    |
Docker network (backend_default)
    |
Flask API / Gunicorn (port 5000)
    |
SQLite persistent Docker volume

## Security

- Backend port 5000 is bound to localhost
- Proxy port 8080 is bound to localhost
- Staff API key is stored in a private .env file
- Secrets and database files must not be committed
- Public HTTPS access is not yet configured

## Remaining Work

- Deploy and integrate the frontend
- Configure public HTTPS entry point
- Complete end-to-end application testing
- Evaluate shared database requirements
- Coordinate redundancy and failover implementation
- Complete deployment documentation and screenshots

## Important Limitations

This is currently a single-VM deployment.

SQLite persistence was verified across a container
restart, but cross-VM database availability and
disaster recovery have not been implemented.

Managed Instance Groups and load balancing are
planned, not yet deployed.

## Additional API Workflow Verification

Date: 30 November 2026

The staff repair-management workflow was tested
successfully through the Nginx reverse proxy.

Verified:
- PATCH /api/repairs/1 returned HTTP 200
- Repair status changed from Pending to In Progress
- GET /api/repairs/1 returned HTTP 200
- Updated status was retrieved successfully
- Original customer and repair details remained intact

The backend now supports the tested repair creation,
retrieval and status-update workflow.

Frontend integration and public HTTPS remain pending.

## Integrated Frontend and Backend Preview

Date: 1 December 2026

The customer-facing frontend was cloned from the
feature/frontend branch and deployed in an Nginx
container on the existing Google Cloud VM.

A separate integrated Nginx preview was configured
to serve the website and proxy API requests.

Verified:
- Frontend preview on port 8081 returned HTTP 200
- Integrated website on port 8082 returned HTTP 200
- GET /api/health through port 8082 returned HTTP 200
- Flask backend remained healthy
- Existing backend and proxy containers remained running

Architecture:
- Website: 127.0.0.1:8082/
- API: 127.0.0.1:8082/api/
- Backend: Docker service api, port 5000
- Persistent database: SQLite Docker volume

The preview is private to the VM.

Pending:
- Corrected frontend form integration
- Full customer submission testing through the website
- Staff management dashboard
- Secure staff authentication
- Public HTTPS configuration
- Redundancy and backup implementation

---

## Cloud Backup and Recovery Integration - 7 December 2026

### Cloud Storage Infrastructure

- Private bucket: dbs-bike-school-project-backups
- Region: europe-west1
- VM: bike-repair-vm
- Service account: dee-cycles-vm-backup
- Bucket access: Storage Object Creator and Object Viewer
- 30-day object lifecycle deletion rule verified
- Soft Delete enabled
- VM uploads authenticated without service account keys

### Backup Testing

Normal backup:
- Date: 7 December 2026
- Started: 12:44:10 UTC
- Completed: 12:44:17 UTC
- Records backed up: 1
- Exit code: 0
- Off-site upload: Successful

Verified object:
gs://dbs-bike-school-project-backups/bike-repair-vm/repairs-20261207-124410.db

Simulated upload failure:
- Started: 12:46:55 UTC
- Invalid bucket returned HTTP 404
- Local backup preserved
- Exit code: 2
- Result: Passed

### Automated Health Monitoring

- Cron service active and enabled
- Health monitoring scheduled every five minutes
- Database backups scheduled daily at 02:00 UTC
- First unattended backup execution still pending

Verified automatic health checks:
- 14:50:01 UTC - OK
- 14:55:01 UTC - OK
- 15:00:01 UTC - OK
- 15:05:01 UTC - OK

### Automatic Nginx Recovery

Controlled proxy failure test:

- Proxy stop initiated: 15:11:16 UTC
- Failure detected: 15:15:02 UTC
- Automatic restart initiated: 15:15:02 UTC
- Recovery confirmed: 15:15:08 UTC
- Independent health check passed: 15:15:57 UTC

Measured recovery time: approximately 3 minutes 52 seconds.

The backend remained healthy during the test.
Only the failed Nginx proxy needed restarting.

The recovery time was below the project's 15-minute
objective for this simulated proxy outage.

This does not demonstrate recovery from an entire
VM or cloud-region failure.

### SQLite Restoration Testing

Local backup restoration:
- Isolated Docker test: Passed
- SQLite integrity: OK
- Records restored: 1
- Live database unaffected

Cloud Storage backup restoration:
- Backup downloaded successfully
- Isolated Docker test: Passed
- SQLite integrity: OK
- Records restored: 1
- Live database unaffected

After testing, all three application containers
remained running and both API health checks passed.

### Remaining Work

- [x] Configure private Cloud Storage backup bucket
- [x] Verify service account upload and download access
- [x] Verify 30-day lifecycle rule
- [x] Verify manual SQLite backup and upload
- [x] Verify upload failure handling
- [x] Install automatic backup and monitoring schedule
- [x] Verify unattended health checks
- [x] Test automatic proxy recovery
- [x] Test isolated local database restore
- [x] Test isolated Cloud Storage database restore
- [x] Verify first unattended 02:00 UTC backup
- [x] Complete final customer frontend integration tests
- [x] Complete staff dashboard and authentication

Person 3 owns the GCP infrastructure and deployment.
Person 4 owns the redundancy scripts and recovery automation.
These results document their integration on the deployed VM.


---

## Final Integration Verification - 12 December 2026

### Final Customer Frontend

The latest approved frontend was extracted from
GitHub main and deployed on the GCP VM.

Active deployment directory:
~/dee-cycles/final-release/frontend

The integrated preview container serves this
directory through localhost port 8082.

Verified:
- Nginx syntax validation passed
- Customer website returned HTTP 200
- JavaScript returned HTTP 200
- CSS returned HTTP 200
- Backend API health returned HTTP 200
- Staff login returned HTTP 200
- Unauthenticated staff API returned HTTP 401
- Public-facing branding displayed Dee Cycles

### Browser-Based End-to-End Test

Using Google Cloud Shell Web Preview, the group
successfully verified:

1. Customer repair request submission
2. Backend storage of the new repair
3. Staff authentication
4. Retrieval of the newly submitted repair
5. Status change from Pending to In Progress
6. Persistence of the updated status after refresh
7. Staff logout and protected-access enforcement

Result: PASSED.

### Running Containers

- dee-cycles-integrated-preview
- dee-cycles-staff-gateway
- dee-cycles-proxy
- backend-api-1

Backend health status: Healthy.

Database persistence:
backend_dee_cycles_sqlite mounted at /app/data.

### Staff Security Verification

- Session-based staff login: PASSED
- Staff logout: PASSED
- Backend API-key isolation: VERIFIED
- CSRF enforcement: HTTP 403 without token
- Authenticated repair status update: HTTP 200
- Login rate limiting: HTTP 429 under excessive requests

### First Unattended Backup - 9 December 2026

The scheduled 02:00 UTC database backup executed
successfully without manual intervention.

- Start: 02:00:01 UTC
- Completion: 02:00:10 UTC
- Records backed up: 1
- Local backup: Successful
- Google Cloud Storage upload: Successful

Backup object:
gs://dbs-bike-school-project-backups/bike-repair-vm/repairs-20261209-020001.db

An isolated restoration verified:
- SQLite integrity: OK
- Records restored: 1
- Live database unaffected

Result: PASSED.

### Remaining Production Limitations

- Public HTTPS and secure cookies
- Full-VM failover or multi-region availability
- Final production privacy and retention policy
- Additional operational monitoring and hardening

The tested deployment demonstrates the coursework
prototype requirements. It is not a production-ready
public service.
