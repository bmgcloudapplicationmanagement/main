# Dee Cycles Customer Frontend

Responsive customer-facing frontend for the Dee Cycles bicycle repair application.

This branch contains the frontend contribution to the wider cloud application. It provides the customer website and repair-request interface while the Flask API, staff dashboard and cloud deployment are maintained as separate project components.

## Features

- Dee Cycles customer-facing website
- Responsive forest-green and ivory design
- Home, services, about, repair request and contact sections
- Accessible keyboard navigation and mobile menu
- Client-side validation on input and blur
- Validation feedback linked to the relevant fields
- Duplicate-submission protection
- Ten-second API request timeout
- Network, HTTP and invalid-JSON error handling
- Success confirmation after a confirmed backend response
- Display of the returned repair reference number
- External image fallback handling

## Project structure

```text
frontend/
├── index.html     Page structure and repair request form
├── style.css      Visual design and responsive layout
├── script.js      Validation, navigation and API integration
└── README.md      Frontend setup and testing notes
```

## Local preview

The frontend is static and can be previewed from the project root with:

```powershell
python -m http.server 8000 --directory frontend
```

Then open `http://localhost:8000` in a browser. The repair form requires the Flask backend to be available through the same origin or through the deployment reverse proxy.

## API integration

The repair form submits a JSON `POST` request to:

```text
/api/repairs
```

The payload contains exactly the five backend-supported fields:

```json
{
  "customer_name": "Customer Name",
  "email": "customer@example.com",
  "bicycle_type": "Road Bicycle",
  "service_type": "Basic",
  "description": "The bicycle has a brake problem."
}
```

Accepted service values are `Basic`, `Standard`, `Deluxe` and `Other`.

A successful repair creation requires HTTP `201` and a response containing a repair `id`. The frontend displays that returned value as the customer reference number. Live API behaviour must be tested against the running Flask deployment before being described as live integration testing.

## Validation and error handling

The frontend validates required fields, email format, bicycle type, service selection and description length. Errors remain visible until the relevant field becomes valid. The form cannot be submitted while invalid information remains.

Requests are protected against duplicate submission and time out after ten seconds. Network failures, unsuccessful HTTP responses and invalid JSON responses produce customer-friendly error messages. A success message is shown only after a confirmed successful backend response.

## Testing checklist

Before release, verify:

- JavaScript syntax with `node --check frontend/script.js`.
- Valid and invalid form submissions.
- Simultaneous display and removal of field validation errors.
- Duplicate-submission prevention.
- Invalid JSON, HTTP failure, network failure and timeout handling.
- Successful HTTP 201 response and displayed repair reference number.
- Navigation links and mobile navigation.
- Browser console errors.
- Layouts at 375px, 768px, 1024px and 1440px widths.

## Scope

This frontend branch does not contain or modify Flask backend code, database files, staff authentication, Docker configuration or cloud deployment configuration. Those components should be reviewed and tested with the responsible project branches before final deployment.
