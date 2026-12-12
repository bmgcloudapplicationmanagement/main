# Google Cloud Infrastructure and Deployment

## Project Overview
This directory contains the infrastructure configuration, 
deployment scripts and documentation for the cloud-based 
bicycle repair tracking system.

## Objectives
- Provision cloud infrastructure on Google Cloud Platform.
- Configure a Compute Engine virtual machine.
- Install Docker and Docker Compose.
- Deploy the frontend and backend applications.
- Configure network access.
- Verify successful application deployment.

## Technologies
- Google Cloud Platform (GCP)
- Google Compute Engine
- Ubuntu Linux
- Docker
- Docker Compose
- Nginx
- GitHub

## Deployment Progress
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
## Google Cloud Project Configuration

- Project name: DBS Bike school project
- Project ID: dbs-bike-school-project
- Cloud provider: Google Cloud Platform
- Deployment model: Infrastructure as a Service (IaaS)
- Planned compute service: Google Compute Engine
## Docker Installation Verification

- Docker Engine version: 29.1.3
- Docker Compose version: 2.40.3
- Installation test: hello-world container
- Test result: Successful
- Date tested: 19 November 2026

The successful execution of the hello-world container
confirmed that the virtual machine supports containerised
application deployment and can retrieve images from Docker Hub.


## Backend and Reverse Proxy Deployment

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

## Cloud Storage Backup Configuration

- [x] Configure private Cloud Storage backup bucket
- [x] Verify VM service account can upload to Cloud Storage
- [x] Integrate scheduled database backups
- [x] Verify off-site database recovery

## Integrated Frontend and API Preview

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

## Final Integrated Application Deployment

The Dee Cycles prototype runs on Google Compute Engine
using Docker, Flask, Nginx and persistent SQLite storage.

### Application Architecture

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

### Running Application Containers

- dee-cycles-integrated-preview: port 8082
- dee-cycles-staff-gateway: port 5050
- dee-cycles-proxy: port 8080
- backend-api-1: port 5000

All published ports are bound to 127.0.0.1 on the VM.

### Frontend Deployment Source

The final frontend was extracted from the approved
GitHub main branch into:

~/dee-cycles/final-release/frontend

The integrated Nginx preview mounts this directory
read-only at /usr/share/nginx/html.

The original frontend checkout is not the active
deployment source.

### Verified End-to-End Workflow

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

### Staff Security

The Flask staff gateway implements session-based
authentication, password-hash verification,
server-side backend API-key forwarding and CSRF
protection for state-changing requests.

Nginx rate limiting is configured for /staff/login.

Previously verified:
- Missing CSRF token: HTTP 403
- Excessive login attempts: HTTP 429
- Logout invalidates the staff session

### Known Limitations

This remains a single-VM coursework prototype.

Public HTTPS is not configured. Secure-cookie
enforcement must be enabled before public deployment.

The prototype does not implement cloud payment
processing or automated customer notifications.
Workshop staff can continue to use telephone calls
and business-approved cash or transfer payments.

Full-VM failover and regional disaster recovery
have not been implemented.
