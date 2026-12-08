# Dee Cycles Staff Authentication Gateway

## Owner
Person 3 - GCP Deployment and Staff Dashboard

## Overview
A Flask authentication gateway providing secure staff
access to the Dee Cycles repair management system.

## Architecture
Staff Browser
    |
Nginx Reverse Proxy
    |
Flask Staff Gateway
    |
Flask Backend API
    |
SQLite Database

## Features
- Staff password authentication
- Session-based access control
- CSRF protection for status updates
- Protected repair management endpoints
- Secure server-side API key forwarding
- Staff logout

## Routes
- GET /staff/login
- POST /staff/login
- GET /staff/
- GET /staff-api/session
- POST /staff-api/logout
- GET /staff-api/repairs
- GET /staff-api/repairs/{id}
- PATCH /staff-api/repairs/{id}
- GET /staff-api/health

## Deployment
The gateway runs in a separate Docker container
connected to the backend_default network.

The integrated Nginx preview serves the customer
website and routes staff requests to the gateway.

## Verified Tests
- Successful staff login
- Authenticated repair retrieval
- Repair status update through browser
- Missing CSRF token rejected: HTTP 403
- Unauthenticated API access rejected: HTTP 401
- Successful logout
- Access after logout rejected: HTTP 401

## Security
Credentials are stored in a private, Git-ignored
environment file.

The backend staff API key is never exposed in
client-side JavaScript.

Public HTTPS deployment and login rate limiting
remain outstanding.

## Project Status
Working prototype. Not production-ready.
