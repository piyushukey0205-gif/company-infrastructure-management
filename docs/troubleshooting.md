# Troubleshooting Report

Method used: check the layers from top to bottom: Browser -> Nginx -> Gunicorn/Flask.

## Incident 1: 502 Bad Gateway (application stopped)

- **Problem:** The website returned an error page.
- **Error observed:** `curl -i http://127.0.0.1/health` returned `HTTP/1.1 502 Bad Gateway` with `Server: nginx`.
- **Cause:** The `company-app` service was stopped, so nothing listened on port 5000. Nginx log: `connect() failed (111: Connection refused) while connecting to upstream`.
- **Diagnostic commands:**
  - `systemctl is-active nginx` (active, so Nginx is fine)
  - `sudo systemctl status company-app --no-pager` (inactive/dead)
  - `ss -tln | grep ':5000'` (nothing listening)
  - `sudo tail -n 3 /var/log/nginx/company-app.error.log`
  - `sudo journalctl -u company-app --no-pager -n 10`
- **Solution:** `sudo systemctl start company-app`
- **Final verification:** `curl -i http://127.0.0.1/health` returned `200 OK` with the JSON health message.

## Incident 2: Nginx configuration error

- **Problem:** Nginx failed to restart and the site went down.
- **Error observed:** `nginx: [emerg] unknown directive "proxy_pas" in /etc/nginx/sites-enabled/company-app:9`; `systemctl restart nginx` failed; `curl` returned `000`.
- **Cause:** The directive `proxy_pass` was misspelled as `proxy_pas`.
- **Diagnostic commands:** `sudo nginx -t`, `sudo systemctl status nginx --no-pager`, `sudo journalctl -u nginx -n 10 --no-pager`, `sed -n '9p' /etc/nginx/sites-available/company-app`
- **Solution:** Copied the correct file from the repository (`config/company-app.conf`) to `/etc/nginx/sites-available/company-app`, ran `sudo nginx -t`, then `sudo systemctl restart nginx`.
- **Final verification:** `nginx -t` reported "test is successful"; `curl -i http://127.0.0.1/health` returned `200 OK`.
- **Note:** A failed `reload` keeps the old working configuration running; a failed `restart` stops the site. Always run `nginx -t` first.

## Incident 3 (bonus): wrong upstream port

- **Problem:** `nginx -t` was successful, but the site returned 502.
- **Cause:** `proxy_pass` pointed to port 5001, where nothing listens. `nginx -t` checks syntax only, not whether the application is reachable.
- **Solution:** Restored the repository configuration and reloaded Nginx.

## Quick reference
- `Address already in use` on port 80: `sudo ss -tlnp | grep ':80 '` shows the process that already uses it.
- Service keeps restarting: `sudo journalctl -u company-app -n 30 --no-pager`.
- `status=203/EXEC`: wrong `ExecStart` path. `status=217/USER`: the service user does not exist.
- `Permission denied` for the log file: the script was run as root; fix with `sudo chown companyapp:companyapp /var/log/company-app/monitor.log`.
- Cron does not run: check `systemctl is-active cron`, the file name in `/etc/cron.d` (no dots), mode 644 and owner root.
- SSH lockout: use the provider console (or `wsl` on Windows) and remove `/etc/ssh/sshd_config.d/00-hardening.conf`, then `sudo systemctl reload ssh`.

## Screenshots to insert
- [INSERT SCREENSHOT: 502 Bad Gateway from curl or browser]
- [INSERT SCREENSHOT: `systemctl status company-app` showing inactive (dead)]
- [INSERT SCREENSHOT: Nginx error log with "Connection refused"]
- [INSERT SCREENSHOT: failed `nginx -t` output]
- [INSERT SCREENSHOT: `nginx -t` successful and `200 OK` after the fix]
