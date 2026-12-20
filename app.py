"""Company Infrastructure Management - simple Flask web application."""

import logging
import os
from datetime import datetime, timezone

from flask import Flask, jsonify, render_template_string

# 1. CONFIGURATION: all values come from environment variables
APP_NAME = os.environ.get("APP_NAME", "Company Infrastructure Management")
APP_ENV = os.environ.get("APP_ENV", "development")
APP_VERSION = os.environ.get("APP_VERSION", "1.0")
APP_HOST = os.environ.get("APP_HOST", "127.0.0.1")
SECRET_KEY = os.environ.get("SECRET_KEY")

try:
    APP_PORT = int(os.environ.get("APP_PORT", "5000"))
except ValueError:
    raise SystemExit("ERROR: APP_PORT must be a number, for example 5000")

if APP_ENV == "production" and not SECRET_KEY:
    raise SystemExit("ERROR: SECRET_KEY must be set when APP_ENV=production")

# 2. LOGGING: logs go to the terminal; systemd saves them in the journal
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)

# 3. FLASK APP
app = Flask(__name__)
app.config["SECRET_KEY"] = SECRET_KEY or "dev-only-not-for-production"

PAGE_TEMPLATE = """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>{{ title }}</title>
  <style>
    body { font-family: Arial, sans-serif; max-width: 700px; margin: 40px auto; padding: 0 16px; }
    nav a { margin-right: 12px; }
  </style>
</head>
<body>
  <nav><a href="/">Home</a><a href="/about">About</a><a href="/health">Health</a></nav>
  <h1>{{ heading }}</h1>
  <p>{{ message }}</p>
  <small>Environment: {{ env }} | Version: {{ version }}</small>
</body>
</html>"""


def render_page(title, heading, message):
    """Build one common HTML page."""
    return render_template_string(
        PAGE_TEMPLATE,
        title=title,
        heading=heading,
        message=message,
        env=APP_ENV,
        version=APP_VERSION,
    )


# 4. ROUTES
@app.route("/")
def home():
    return render_page(
        APP_NAME,
        "Welcome to " + APP_NAME,
        "This web application is deployed on Ubuntu using Flask, Gunicorn, Nginx and systemd.",
    )


@app.route("/about")
def about():
    return render_page(
        "About - " + APP_NAME,
        "About Us",
        "This project demonstrates server preparation, deployment, security, "
        "monitoring and automation for a company web application developed as the DevOps 1 End-Term Project (STDE202) at Vijaybhoomi University.",
    )


@app.route("/health")
def health():
    return jsonify(
        status="healthy",
        service=APP_NAME,
        version=APP_VERSION,
        timestamp=datetime.now(timezone.utc).isoformat(),
    )


# 5. ERROR HANDLING
@app.errorhandler(404)
def not_found(error):
    return jsonify(error="Not Found", message="The requested page does not exist.", status=404), 404


@app.errorhandler(405)
def method_not_allowed(error):
    return jsonify(error="Method Not Allowed", message="This method is not allowed here.", status=405), 405


@app.errorhandler(500)
def internal_error(error):
    app.logger.error("Internal server error: %s", error)
    return jsonify(error="Internal Server Error", message="Something went wrong on the server.", status=500), 500


# 6. LOCAL RUN (testing only; in production Gunicorn runs the app)
if __name__ == "__main__":
    app.run(host=APP_HOST, port=APP_PORT, debug=False)
