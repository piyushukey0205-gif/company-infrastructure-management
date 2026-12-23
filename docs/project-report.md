# Company Infrastructure Management - Practical Project Report

**Course:** DevOps 1 (STDE202) - End-Term Project
**University:** Vijaybhoomi University
**Student:** Piyush Ukey
**Environment:** Ubuntu 26.04.1 LTS on WSL2

---

## 1. Introduction
Modern companies run their software on Linux servers that must be prepared, secured, monitored and documented in a repeatable way. This project builds and deploys a small company web application on an Ubuntu server and shows the complete DevOps workflow: server preparation, application deployment, reverse proxy, security and networking, monitoring, automation, version control and troubleshooting. Everything is stored in one Git repository so that the whole server can be rebuilt with a single script.

## 2. Objectives
1. Prepare an Ubuntu server: updates, packages, a dedicated service user, directories, permissions and a Python virtual environment.
2. Develop and deploy a Flask application with `/`, `/health` and `/about`.
3. Run the application as a systemd service that starts on boot and restarts after a crash.
4. Put Nginx in front of the application as a reverse proxy on port 80.
5. Secure the server with SSH keys and a UFW firewall (22, 80, 443 only).
6. Monitor disk, memory, CPU and application health with a Bash script and cron.
7. Automate the full setup with `setup.sh`.
8. Use Git and GitHub: commits, branches, pull requests, a merge conflict and a release tag.
9. Troubleshoot deliberately created failures and document them.

## 3. Architecture
Technology stack: Ubuntu Linux, Python 3, Flask, Gunicorn, Nginx, systemd, UFW, SSH, Bash, cron, Git and GitHub.

Only Nginx is reachable from outside. Flask listens on `127.0.0.1`, so port 5000 is never exposed. [INSERT SCREENSHOT: `ss -tlnp` showing 0.0.0.0:80 and 127.0.0.1:5000]

## 4. Server Preparation
The server was updated with `sudo apt update && sudo apt upgrade -y`. The required packages (Python 3, venv, pip, Nginx, Git, curl, UFW, OpenSSH, dnsutils, iproute2, ping and cron) were installed and checked with version commands. A system user `companyapp` with the shell `/usr/sbin/nologin` was created so the application runs with least privilege. The directories are `/opt/company-infrastructure-management` (code), `/var/log/company-app` (logs) and `/etc/company-app` (secrets, mode 750). A virtual environment in `.venv` holds Flask and Gunicorn, separate from the system Python.
[INSERT SCREENSHOT: `id companyapp` and `ls -ld` of the three directories]
[INSERT SCREENSHOT: Flask version check inside the virtual environment]

## 5. Deployment Process
**Application.** `app.py` reads all settings (name, environment, host, port, secret key) from environment variables, refuses to start in production without `SECRET_KEY`, and returns JSON errors for 404, 405 and 500. The real values are stored in `/etc/company-app/company-app.env` (mode 640), which is not in Git; `config/company-app.env.example` documents the format.

**systemd.** `company-app.service` runs Gunicorn as `companyapp`, loads the environment file, uses `Restart=always` and is enabled with `WantedBy=multi-user.target`. Useful commands: `systemctl start|stop|restart|status company-app` and `journalctl -u company-app`. A crash test with `kill -9` showed a new process ID after about 3 seconds.
[INSERT SCREENSHOT: `systemctl status company-app` (active, running)]
[INSERT SCREENSHOT: old and new PID after `kill -9`]

**Nginx.** `config/company-app.conf` listens on port 80 and forwards to `127.0.0.1:5000` with the headers Host, X-Real-IP, X-Forwarded-For and X-Forwarded-Proto. The default site was removed, `nginx -t` was run before every reload, and Nginx was enabled at boot.
[INSERT SCREENSHOT: `nginx -t` successful and `curl -i http://127.0.0.1/health` with `Server: nginx`]

## 6. Security Configuration
**SSH.** An ed25519 key pair was created, the public key was added to `authorized_keys`, and key login was tested first. Only then a drop-in file `/etc/ssh/sshd_config.d/00-hardening.conf` set `PasswordAuthentication no` and `PermitRootLogin no`. The configuration was checked with `sshd -t` and applied with `reload`. Password login then failed with "Permission denied (publickey)". Recovery if access fails: use the provider console or `wsl`, remove the drop-in file and reload SSH.

**Firewall.** UFW uses default deny for incoming traffic and default allow for outgoing traffic. SSH was allowed before the firewall was enabled to avoid a lockout, then HTTP (80) and HTTPS (443) were allowed. Port 5000 has no rule.

**HTTPS.** Opening port 443 only opens a door; HTTPS also needs a domain name, a trusted certificate (for example Let's Encrypt) and an Nginx `listen 443 ssl` block. No domain was available, so production HTTPS was not configured. A temporary self-signed certificate on port 8443 demonstrated encryption and the browser warning, and was removed afterwards.
[INSERT SCREENSHOT: `sudo ufw status verbose`]
[INSERT SCREENSHOT: key login success and password login "Permission denied (publickey)"]

## 7. Networking Explanation
When the user opens the site, the following happens:
1. **DNS.** If a domain name is used, the browser asks a DNS resolver for the A record and receives an IPv4 address (tested with `dig`). With an IP address or `localhost` this step is skipped.
2. **IP and routing.** The browser sends packets to the server IP. The IP layer routes them across networks.
3. **Ports and TCP.** The browser opens a TCP connection (three-way handshake) to port 80. The port tells the server which program should receive the data: 22 SSH, 80 HTTP, 443 HTTPS.
4. **Firewall.** UFW compares the destination port with its rules and allows 80.
5. **HTTP.** The browser sends `GET / HTTP/1.1` with a `Host` header.
6. **Reverse proxy.** Nginx opens a second TCP connection over the loopback interface to `127.0.0.1:5000`, Gunicorn runs Flask, and the response travels back the same way.

In layer terms: the Application layer carries HTTP and DNS, the Transport layer carries TCP and ports, the Internet layer carries IP addresses, and the Link layer (Ethernet or Wi-Fi) moves frames to the next device. Commands used: `curl -v` (HTTP request and response), `ss -tlnp` (listening ports), `ping` (reachability and latency) and `dig` (DNS lookup).
[INSERT SCREENSHOT: `curl -v`, `ss -tlnp`, `ping -c 4`, `dig +short google.com`]

## 8. Monitoring and Automation
`scripts/monitor.sh` prints and logs a timestamped result for disk usage of `/` (from `df`), memory (from `/proc/meminfo`, using MemAvailable), CPU (two samples of `/proc/stat` one second apart) and application health (HTTP status of `/health`). A value at or above the 80% threshold writes a WARNING; a failed health check writes an ERROR. The script validates its inputs, checks that curl and the log directory exist, and returns exit code 0 (all OK), 1 (issue found) or 2 (setup error). Logs are written to `/var/log/company-app/monitor.log`. Cron runs it every 5 minutes through `/etc/cron.d/company-app-monitor` with the expression `*/5 * * * *` (minute, hour, day of month, month, day of week; `*/5` means every fifth minute) as user `companyapp`.

`setup.sh` automates the complete server setup: packages, service user, directories, permissions, virtual environment, dependencies, environment file with a random secret key, systemd service, Nginx site, cron job, firewall and a final verification. It is safe to run again. Steps that stay manual on purpose are SSH key hardening (to avoid lockouts), HTTPS (needs a domain) and the GitHub login.
[INSERT SCREENSHOT: normal monitor output, warning output (THRESHOLD=1) and the log file]
[INSERT SCREENSHOT: `setup.sh` ending with "SETUP COMPLETE: all checks passed."]

## 9. Git Workflow
The repository was created with `git init`, the author identity was set with `git config` (Piyush Ukey), and a `.gitignore` keeps the virtual environment, logs and secrets out of Git. Nine commits follow the build order (repository skeleton, Flask app, requirements, systemd service, Nginx config, monitoring script, cron schedule, environment template, setup script). Two feature branches were created from the same commit: `feature/about-page-update` and `feature/about-page-details`. Both changed the same line of `app.py`, which produced a real merge conflict after the first pull request was merged. The conflict was resolved by combining both messages, checking that no conflict markers remained, checking the Python syntax, committing the merge and pushing; the steps are documented in `docs/git-workflow.md`. Later commits add the final documentation, and the release `v1.0` was tagged with `git tag -a`.
- Repository: https://github.com/piyushukey0205-gif/Company-Infrastructure-Management
- Pull request 1: https://github.com/piyushukey0205-gif/Company-Infrastructure-Management/pull/1 - Pull request 2: https://github.com/piyushukey0205-gif/Company-Infrastructure-Management/pull/2
- Release v1.0: https://github.com/piyushukey0205-gif/Company-Infrastructure-Management/releases/tag/v1.0
[INSERT SCREENSHOT: `git log --oneline --graph --all`, both pull requests, the conflict message and the v1.0 release]

## 10. Troubleshooting
Three failures were created and fixed (details in `docs/troubleshooting.md`): (1) stopping the app caused a 502 Bad Gateway, diagnosed with `systemctl status`, `ss` and the Nginx error log and fixed with `systemctl start`; (2) a misspelled `proxy_pass` caused `nginx -t` to fail and the restart to fail, and was fixed by restoring the repository file; (3) a wrong upstream port passed `nginx -t` but still returned 502, which shows that `nginx -t` checks syntax only.

## 11. Conclusion
The project delivers a working, secured and monitored web application that can be rebuilt from the repository with one command. It showed how the pieces fit: systemd keeps the application alive, Nginx protects and exposes it, UFW and SSH keys limit access, cron and the monitoring script watch it, and Git records every change. Limitations: HTTPS with a trusted certificate was not configured because no domain was available; The project was run on Ubuntu 26.04.1 LTS under WSL2, so firewall enforcement, inbound networking, and the SSH test to `localhost` are not identical to a real cloud server. Cron runs only while the WSL instance is running.