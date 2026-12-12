# Dee Cycles Staff Management Dashboard

## Owner
Person 3 - GCP Deployment and Staff Interface

## Features
- Repair request overview
- Pending, In Progress and Completed counters
- Repair search and status filtering
- Individual repair details
- Repair status updates
- Responsive HTML/CSS interface

## Backend Integration
The dashboard expects the following protected endpoints:

- GET /staff-api/repairs
- GET /staff-api/repairs/{id}
- PATCH /staff-api/repairs/{id}

The protected gateway must forward requests to Person 2's
existing Flask API and attach the X-Staff-Key server-side.

## Security
The dashboard does not store or expose STAFF_API_KEY.

A secure server-side gateway and staff authentication
must be implemented before live staff operations.

The dashboard must not be publicly exposed without
authentication and HTTPS.

## Current Status
HTML, CSS and JavaScript implementation prepared.

Gateway integration, authentication, deployment and
end-to-end testing remain pending.
