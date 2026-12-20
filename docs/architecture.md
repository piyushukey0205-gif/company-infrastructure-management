# Architecture

## Overview
A small Flask web application is served to users through Nginx. Nginx is the
only component that listens on a public port (80). The application itself runs
under Gunicorn on `127.0.0.1:5000`, so it cannot be reached from outside the
server. systemd keeps the application running, cron runs the monitoring script,
and UFW allows only the ports that are needed.

## Diagram
                  INTERNET / LOCAL NETWORK
                            |
                   Browser or curl (client)
                            |  HTTP request, destination port 80
                            v
              +---------------------------+
              |  UFW firewall             |  allows only 22, 80, 443
              +---------------------------+
                            |
                            v
              +---------------------------+
              |  Nginx  (0.0.0.0:80)      |  reverse proxy
              +---------------------------+
                            |  proxy_pass http://127.0.0.1:5000
                            v
              +---------------------------+
              |  Gunicorn + Flask         |  127.0.0.1:5000 (private)
              |  user: companyapp         |
              +---------------------------+
                     ^                ^
    starts/restarts  |                |  GET /health every 5 minutes
      +--------------+--+     +-------+----------------------+
      | systemd service |     | cron -> scripts/monitor.sh   |
      | company-app     |     | log: /var/log/company-app/   |
      +-----------------+     +------------------------------+

## Components
- **Flask app (`app.py`)**: endpoints `/`, `/about`, `/health`; configuration from environment variables.
- **Gunicorn**: production WSGI server that runs the Flask app (2 workers).
- **systemd (`company-app.service`)**: starts the app on boot, restarts it after a crash, loads variables from `/etc/company-app/company-app.env`, runs it as the `companyapp` user.
- **Nginx (`company-app.conf`)**: listens on port 80 and forwards requests to Gunicorn with proxy headers.
- **UFW**: default deny for incoming traffic; allows 22/tcp, 80/tcp and 443/tcp only.
- **SSH**: key-based login; password login disabled after the key login was verified.
- **cron + `monitor.sh`**: every 5 minutes checks disk, memory, CPU and `/health`; warns at 80%.
- **`setup.sh`**: rebuilds the whole server setup from the repository with one command.

## Request flow
1. The user types the address in the browser.
2. The browser turns a name into an IP address with DNS (with a plain IP or `localhost` this step is skipped).
3. The browser opens a TCP connection to the server IP on port 80.
4. UFW checks the rule: port 80 is allowed.
5. Nginx accepts the request and matches `location /`.
6. Nginx adds `Host`, `X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto` and forwards it to `127.0.0.1:5000`.
7. Gunicorn passes the request to Flask; Flask runs the matching route.
8. Flask returns HTML or JSON; Gunicorn hands it to Nginx.
9. Nginx sends the response to the browser, which shows the page.

## Listening addresses
- `0.0.0.0:22` sshd (public, key login only)
- `0.0.0.0:80` Nginx (public)
- `127.0.0.1:5000` Gunicorn (private, localhost only)

## Locations on the server
- Application: `/opt/company-infrastructure-management`
- Virtual environment: `/opt/company-infrastructure-management/.venv`
- Secrets (not in Git): `/etc/company-app/company-app.env` (mode 640, root:companyapp)
- Application and monitor logs: `/var/log/company-app/`
- Nginx logs: `/var/log/nginx/company-app.access.log` and `company-app.error.log`
- Service file: `/etc/systemd/system/company-app.service`
- Nginx site: `/etc/nginx/sites-available/company-app` (symlink in `sites-enabled`)
- Cron job: `/etc/cron.d/company-app-monitor`

## Security layers
1. Firewall: only 22, 80, 443 are open; port 5000 is never opened.
2. Network binding: Flask listens on localhost only.
3. Least privilege: the app runs as a no-login system user.
4. Secrets outside Git with restrictive permissions.
5. SSH keys instead of passwords, root login disabled.
6. systemd hardening: `NoNewPrivileges`, `PrivateTmp`.
