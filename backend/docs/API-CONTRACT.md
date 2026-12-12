# Dee Cycles backend: API contract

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

## Staff authentication: staff gateway
The backend API does not log staff in. Staff authentication is handled by a separate Flask **staff gateway** (`staff-gateway/` on the `feature/gcp-deployment` branch, owned by Person 3). The API, its endpoints, formats and schema are unchanged.

How it works:

1. Staff open `/staff/` and log in at `/staff/login` with a password. The gateway checks it against a hashed value (`STAFF_PASSWORD_HASH`) and sets a session cookie.
2. The cookie is `HttpOnly` (JavaScript cannot read it) and `SameSite=Lax`, and is signed with `SESSION_SECRET`. The `Secure` flag is controlled by `COOKIE_SECURE`.
3. The dashboard calls only the gateway: `GET /staff-api/session`, `POST /staff-api/logout`, `GET /staff-api/repairs`, `GET /staff-api/repairs/<id>` and `PATCH /staff-api/repairs/<id>`. Requests that change data must carry the CSRF token (header `X-CSRF-Token`) returned by the session endpoint.
4. For each authenticated request the gateway calls this API over the internal Docker network and adds `X-Staff-Key` itself (`BACKEND_STAFF_KEY`, which must equal the API's `STAFF_API_KEY`). The key never reaches the browser.
5. The gateway allows only a status update on `PATCH`, which matches this API's own rule.

Rules that follow from this:

- The browser never holds `X-Staff-Key`, the password hash or any secret.
- The public website uses only `POST /api/repairs`. Staff pages use only `/staff/` and `/staff-api/`.
- The API container must not be reachable from outside the VM except through the reverse proxy. `STAFF_API_KEY` and `BACKEND_STAFF_KEY` are set in private `.env` files and never committed.
- Limitation: the coursework VM serves plain HTTP, so `COOKIE_SECURE` must be `false` for the demo, and the password and cookie travel unencrypted. State this in the report and describe TLS (a certificate on the proxy or a load balancer) as the production step.
