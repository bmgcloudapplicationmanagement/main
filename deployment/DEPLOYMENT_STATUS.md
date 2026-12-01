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
