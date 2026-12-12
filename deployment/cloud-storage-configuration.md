# Google Cloud Storage Backup Configuration

## Overview

A private Google Cloud Storage bucket has been
configured to support off-site database backups
for the Dee Cycles repair management application.

## Cloud Infrastructure

| Setting | Configuration |
|---|---|
| GCP Project | dbs-bike-school-project |
| Virtual Machine | bike-repair-vm |
| VM Zone | europe-west1-b |
| Backup Bucket | dbs-bike-school-project-backups |
| Bucket Region | europe-west1 |
| Service Account | dee-cycles-vm-backup |
| Storage Access | Object Creator and Object Viewer |
| Public Access | Disabled |

## Purpose

The bucket provides off-site storage for backups
of the SQLite repair database.

This protects backup copies from loss of the
virtual machine's local disk.

## Access Configuration

The VM uses a dedicated Google Cloud service
account for backup storage access.

Bucket-level IAM permissions restrict access
to the designated backup destination.

No service account keys are stored in GitHub.

## Connectivity Test

Date: 7 December 2026

Test command:

gcloud storage cp /tmp/gcp-backup-test.txt \
  gs://dbs-bike-school-project-backups/access-test.txt

Result: Successful

Output: Completed files 1/1 | 30.0B/30.0B

This confirms that the VM can upload files
to the private Cloud Storage bucket.

## Remaining Verification

- [ ] Confirm 30-day lifecycle rule
- [ ] Verify latest backup.sh includes Cloud Storage upload
- [ ] Successfully upload an actual SQLite backup
- [ ] Verify scheduled backup execution
- [ ] Complete an isolated restore test
- [ ] Record recovery results and evidence

## Responsibilities

Person 3: Google Cloud infrastructure, IAM
and bucket configuration.

Person 4: Backup automation, monitoring,
restore testing and recovery documentation.
