import hmac
import os
import secrets
from functools import wraps
from pathlib import Path

import requests
from flask import (
    Flask, abort, jsonify, redirect, render_template_string,
    request, send_from_directory, session, url_for
)
from werkzeug.security import check_password_hash

app = Flask(__name__)

secret = os.environ.get("SESSION_SECRET", "")
password_hash = os.environ.get("STAFF_PASSWORD_HASH", "")
backend_key = os.environ.get("BACKEND_STAFF_KEY", "")

if len(secret) < 32 or not password_hash or not backend_key:
    raise RuntimeError("Staff gateway security configuration is missing")

app.secret_key = secret
app.config.update(
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.getenv("COOKIE_SECURE", "true").lower() == "true",
    PERMANENT_SESSION_LIFETIME=1800,
    MAX_CONTENT_LENGTH=4096,
)

BACKEND = os.getenv("BACKEND_URL", "http://api:5000").rstrip("/")
STAFF_DIR = Path("/app/staff")
VALID_STATUSES = {"Pending", "In Progress", "Completed"}


@app.after_request
def security_headers(response):
    response.headers["Cache-Control"] = "no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    return response


def csrf_token():
    if "csrf" not in session:
        session["csrf"] = secrets.token_urlsafe(32)
    return session["csrf"]


def require_csrf():
    supplied = request.headers.get("X-CSRF-Token", "")
    expected = session.get("csrf", "")
    if not expected or not hmac.compare_digest(supplied, expected):
        abort(403)


def staff_required(function):
    @wraps(function)
    def protected(*args, **kwargs):
        if not session.get("staff_authenticated"):
            return jsonify(error="Staff login required"), 401
        return function(*args, **kwargs)
    return protected


LOGIN_HTML = """
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Dee Cycles Staff Login</title>
  <style>
    body { font-family: Arial, sans-serif; background: #f3f6f7;
           display: grid; place-items: center; min-height: 100vh; margin: 0; }
    main { background: white; padding: 32px; border-radius: 12px;
           width: min(360px, 90%); box-shadow: 0 4px 20px #0001; }
    h1 { color: #123b45; }
    input, button { box-sizing: border-box; display: block; width: 100%;
                    padding: 12px; margin-top: 12px; }
    button { background: #157083; color: white; border: 0;
             border-radius: 6px; cursor: pointer; }
    .error { color: #a40000; }
  </style>
</head>
<body>
  <main>
    <h1>Dee Cycles</h1>
    <p>Authorised staff access</p>
    {% if error %}<p class="error" role="alert">{{ error }}</p>{% endif %}
    <form method="post" action="/staff/login">
      <input type="hidden" name="csrf" value="{{ csrf }}">
      <label for="password">Staff password</label>
      <input id="password" type="password" name="password"
             required autocomplete="current-password">
      <button type="submit">Sign in</button>
    </form>
  </main>
</body>
</html>
"""


@app.get("/staff/login")
def login_page():
    if session.get("staff_authenticated"):
        return redirect("/staff/")
    return render_template_string(LOGIN_HTML, csrf=csrf_token(), error=None)


@app.post("/staff/login")
def login():
    supplied = request.form.get("csrf", "")
    expected = session.get("csrf", "")

    if not expected or not hmac.compare_digest(supplied, expected):
        abort(403)

    password = request.form.get("password", "")
    if not check_password_hash(password_hash, password):
        return render_template_string(
            LOGIN_HTML, csrf=csrf_token(),
            error="Invalid credentials"
        ), 401

    session.clear()
    session.permanent = True
    session["staff_authenticated"] = True
    session["csrf"] = secrets.token_urlsafe(32)
    return redirect("/staff/")


@app.get("/staff/")
def dashboard():
    if not session.get("staff_authenticated"):
        return redirect("/staff/login")
    return send_from_directory(STAFF_DIR, "index.html")


@app.get("/staff/<path:filename>")
def dashboard_asset(filename):
    if not session.get("staff_authenticated"):
        return redirect("/staff/login")
    if filename not in {"staff.css", "staff.js"}:
        abort(404)
    return send_from_directory(STAFF_DIR, filename)


@app.get("/staff-api/session")
@staff_required
def session_info():
    return jsonify(authenticated=True, csrf_token=csrf_token())


@app.post("/staff-api/logout")
@staff_required
def logout():
    require_csrf()
    session.clear()
    return jsonify(ok=True)


def forward_to_backend(method, path, payload=None):
    try:
        response = requests.request(
            method,
            f"{BACKEND}{path}",
            headers={"X-Staff-Key": backend_key},
            json=payload,
            timeout=10,
            allow_redirects=False,
        )
    except requests.RequestException:
        return jsonify(error="Backend is unavailable"), 502

    try:
        data = response.json()
    except ValueError:
        return jsonify(error="Invalid backend response"), 502

    if response.status_code in {301, 302, 307, 308}:
        return jsonify(error="Unexpected backend redirect"), 502

    return jsonify(data), response.status_code


@app.get("/staff-api/repairs")
@staff_required
def list_repairs():
    return forward_to_backend("GET", "/api/repairs")


@app.get("/staff-api/repairs/<int:repair_id>")
@staff_required
def get_repair(repair_id):
    return forward_to_backend("GET", f"/api/repairs/{repair_id}")


@app.patch("/staff-api/repairs/<int:repair_id>")
@staff_required
def update_repair(repair_id):
    require_csrf()
    payload = request.get_json(silent=True)

    if not isinstance(payload, dict) or set(payload) != {"status"}:
        return jsonify(error="Only a status update is allowed"), 400

    if payload["status"] not in VALID_STATUSES:
        return jsonify(error="Invalid repair status"), 400

    return forward_to_backend(
        "PATCH", f"/api/repairs/{repair_id}", payload
    )


@app.get("/staff-api/health")
def gateway_health():
    return jsonify(service="dee-cycles-staff-gateway", status="healthy")
