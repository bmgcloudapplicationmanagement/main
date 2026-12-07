# Dee Cycles backend: API contract

Verified on 7 December 2026 by running the code in `dee-cycles-fixed.zip` (29 tests pass). If code has changed since, re-check before relying on this.

All bodies are JSON (`Content-Type: application/json`). Field names are `snake_case`. `service_type` and `status` values are **case-sensitive**. Maximum request body is 64 KB (HTTP 413 above that). All JSON responses carry `Cache-Control: no-store`.

## Endpoints (5, no others exist)

| Method | Path | Access | Success |
| --- | --- | --- | --- |
| GET | `/api/health` | public | 200 |
| POST | `/api/repairs` | public | 201 |
| GET | `/api/repairs` | staff | 200, array, newest id first, no paging |
| GET | `/api/repairs/<id>` | staff | 200 |
| PATCH | `/api/repairs/<id>` | staff | 200 |

There is no DELETE, no edit of customer fields, no search or filter and no paging.

## Request and response formats

**GET /api/health** returns `{"status": "healthy", "service": "dee-cycles-backend"}`.

**POST /api/repairs** (public). All five fields are required text, trimmed:

```json
{
  "customer_name": "Example Customer",
  "email": "customer@example.com",
  "bicycle_type": "Road Bike",
  "service_type": "Standard",
  "description": "Brake adjustment and chain inspection"
}
```

| Field | Max length | Rule |
| --- | --- | --- |
| `customer_name` | 100 | required |
| `email` | 254 | must look like `name@domain.tld` |
| `bicycle_type` | 80 | required free text |
| `service_type` | 30 | exactly `Basic`, `Standard`, `Deluxe` or `Other` |
| `description` | 2000 | required |

Unknown fields (for example `status`, `id`) are ignored. A new request is always `Pending`. Response 201:

```json
{"id": 1, "message": "Repair request created", "status": "Pending", "created_at": "2026-12-07T21:01:59+00:00"}
```

`created_at` is an ISO 8601 UTC timestamp.

**GET /api/repairs** returns an array of repair objects. **GET /api/repairs/<id>** returns one:

```json
{
  "id": 1, "customer_name": "Example Customer", "email": "customer@example.com",
  "bicycle_type": "Road Bike", "service_type": "Standard",
  "description": "Brake adjustment and chain inspection",
  "status": "Pending", "created_at": "2026-12-07T21:01:59+00:00"
}
```

**PATCH /api/repairs/<id>** changes the status only. Request `{"status": "In Progress"}`. Response 200:

```json
{"id": 1, "message": "Repair status updated", "status": "In Progress"}
```

## Supported statuses

`Pending` (set automatically on creation), `In Progress`, `Completed`. Any status can be set from any other; there is no enforced order. The database also enforces these three values.

## Errors

| Situation | HTTP | Body |
| --- | --- | --- |
| Validation failed (missing, wrong type, too long, bad email, bad service) | 400 | `{"error": "Validation failed", "details": {"<field>": "<reason>"}}` (`"body"` is the key if the body is not a JSON object) |
| Invalid PATCH status | 400 | `{"error": "Invalid status", "allowed": ["Pending", "In Progress", "Completed"]}` |
| Missing or wrong `X-Staff-Key` | 401 | `{"error": "Valid staff key required"}` |
| Unknown id | 404 | `{"error": "Repair request not found"}` |
| Body over 64 KB | 413 | `{"error": "Request body exceeds the 64 KB limit"}` |
| `STAFF_API_KEY` not configured on the server | 503 | `{"error": "Staff access is not configured"}` |

## Database schema (one table)

`repair_requests(id INTEGER PK AUTOINCREMENT, customer_name, email, bicycle_type, service_type, description, status DEFAULT 'Pending' CHECK in the three statuses, created_at)`, with an index on `created_at`.

## Rules for the frontend

- **The API sends no CORS headers.** A page on a different origin cannot call it from the browser. Serve the website and the API from the same origin (nginx proxying `/api/` to the container on port 5000).
- **Never put `X-Staff-Key` or any secret in frontend JavaScript or HTML.** Anything shipped to the browser is public.
- The public customer form uses only `POST /api/repairs`.

## Staff authentication: PROPOSAL (not implemented yet)

Today staff routes use a shared secret in the `X-Staff-Key` header. That is fine for scripts and tests, but unsuitable for a dashboard in the browser. Proposed approach, for the group to agree:

1. **Staff log in; the server issues a session cookie.** `POST /api/staff/login` with `{"password": "..."}` checks the password against a hashed value in a server environment variable. On success the server sets a signed session cookie that is `HttpOnly` (JavaScript cannot read it), `SameSite=Strict` and `Secure` when served over HTTPS. `POST /api/staff/logout` clears it. `GET /api/staff/session` returns `{"authenticated": true|false}` so the dashboard knows whether to show the login form.
2. **`GET`/`PATCH /api/repairs` accept the session cookie.** `X-Staff-Key` stays for scripts, tests and the CI check, and is never used by the browser. The JSON endpoints and their formats above do not change.
3. **Same origin through nginx**, so the browser sends the cookie automatically and CORS is not needed.
4. **Protections:** `PATCH` already requires a JSON body, which blocks simple cross-site form posts; `SameSite=Strict` adds to that. Add a small limit on failed logins.
5. **HTTPS is required for real use.** Over plain HTTP a password and cookie travel in clear text, and the `Secure` flag would stop the cookie being sent. The coursework VM is HTTP only, so state that limitation in the report and describe TLS (a certificate on the proxy or a load balancer) as the production step.

Fallback if time is short: nginx basic authentication on the staff routes, with nginx adding the staff key to proxied requests so it never reaches the browser. No backend code change, but weaker (no logout, browser password prompt).
