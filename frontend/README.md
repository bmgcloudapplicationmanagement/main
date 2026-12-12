# Dee Cycles Frontend

The `frontend` directory contains the customer-facing Dee Cycles bicycle repair website.

## Files

- `index.html` - Page structure, navigation, service information and repair request form.
- `style.css` - Forest-green and ivory visual design, responsive layout and accessibility styles.
- `script.js` - Form validation, mobile navigation, image fallbacks and Flask API submission logic.

## Running the frontend

The frontend is static and can be served by any web server. From the project root, it can be previewed with a local static server, for example:

```powershell
python -m http.server 8000 --directory frontend
```

Open `http://localhost:8000` in a browser. The repair form requires the Flask backend to be running at the same origin or to be provided through the deployment reverse proxy.

## Backend integration

The form sends a `POST` request to:

```text
/api/repairs
```

The JSON payload contains exactly these backend-supported fields:

```json
{
  "customer_name": "Customer Name",
  "email": "customer@example.com",
  "bicycle_type": "Road Bicycle",
  "service_type": "Basic",
  "description": "The bicycle has a brake problem."
}
```

Accepted service values are:

- `Basic`
- `Standard`
- `Deluxe`
- `Other`

The frontend expects a successful repair creation response to use HTTP `201` and to include a repair `id`. The returned reference number is shown to the customer. The frontend also handles validation errors, network failures, timeouts, unsuccessful HTTP responses and invalid JSON responses.

## Frontend behaviour

- Required fields are validated on input and blur.
- Validation errors remain visible until the relevant field becomes valid.
- Invalid forms cannot be submitted.
- Duplicate submissions are prevented while a request is active.
- Requests time out after ten seconds.
- The mobile menu closes after a navigation link is selected.
- Failed external images use fallback handling.
- Form controls and navigation support keyboard use and accessible feedback.

## Testing checklist

Before release, verify:

- JavaScript syntax with `node --check frontend/script.js`.
- Valid and invalid form submissions.
- Simultaneous display of validation errors.
- Error removal after fields become valid.
- Duplicate-submission prevention.
- Invalid JSON, HTTP failure, network failure and timeout handling.
- Successful HTTP 201 response and displayed repair reference number.
- Navigation links and mobile navigation.
- Browser console errors.
- Layouts at 375px, 768px, 1024px and 1440px widths.

Live API behaviour must be tested against the running Flask deployment before it is described as live integration testing.
