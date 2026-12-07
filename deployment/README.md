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
- [ ] Deploy frontend
- [x] Complete backend API and persistence tests
- [x] Verify Nginx reverse proxy routing
- [ ] Complete frontend and end-to-end testing
- [ ] Finalise deployment documentation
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
- [ ] Verify customer form submissions end to end
- [ ] Build staff management dashboard
- [ ] Implement secure staff authentication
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
