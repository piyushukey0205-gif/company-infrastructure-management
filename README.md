# Company Infrastructure Management

**DevOps 1 End-Term Project (STDE202)**
**Vijaybhoomi University**
**Author:** Piyush Ukey
**Tested environment:** Ubuntu 26.04.1 LTS on WSL2 (systemd enabled)

## Project overview

Company Infrastructure Management is a small Flask-based company web application deployed in an Ubuntu Linux environment. Nginx acts as the reverse proxy, Gunicorn runs the Flask application, and systemd manages the application service. Bash and cron provide basic infrastructure monitoring and automation.

The project demonstrates Linux server preparation, application deployment, service management, reverse-proxy configuration, SSH and firewall configuration, monitoring, repeatable setup automation, Git/GitHub collaboration, and troubleshooting.

> **Environment note:** The implementation was tested on Ubuntu 26.04.1 LTS running under WSL2 with systemd enabled. WSL2 is a local development/lab environment, not the same as a separately hosted cloud server. Firewall enforcement, inbound networking, SSH access, and background scheduling can behave differently on WSL2.

## Objectives

- Prepare Ubuntu with required packages, a dedicated service account, directories, permissions, and a Python virtual environment.
- Deploy the Flask application with `/`, `/about`, and `/health` endpoints.
- Run Gunicorn under systemd and configure automatic service restart.
- Place Nginx in front of Gunicorn as a reverse proxy on HTTP port 80.
- Demonstrate SSH key configuration and UFW firewall rules.
- Monitor disk, memory, CPU, and application health with Bash and cron.
- Automate repeatable setup using `setup.sh`.
- Demonstrate Git commits, feature branches, pull requests, merge-conflict resolution, and a release tag.

## Technology stack

Ubuntu Linux, Python 3, Flask, Gunicorn, Nginx, systemd, UFW, OpenSSH, Bash, cron, Git, and GitHub.

## Architecture

The request flow is:

1. A browser or `curl` sends an HTTP request to Nginx on port 80.
2. UFW applies the configured firewall rules.
3. Nginx forwards the request to Gunicorn at `127.0.0.1:5000`.
4. Gunicorn runs the Flask application and returns the response through Nginx.
5. systemd manages the `company-app` service.
6. cron runs `scripts/monitor.sh` every five minutes and the script writes monitoring output to the application log.

The Flask/Gunicorn process is bound to localhost; port 5000 is not intended to be exposed directly.

See [docs/architecture.md](docs/architecture.md) for the component diagram and detailed request flow.

## Repository structure

```text
company-infrastructure-management/
├── app.py
├── requirements.txt
├── setup.sh
├── README.md
├── .gitignore
├── config/
│   ├── company-app.conf
│   ├── company-app-monitor.cron
│   └── company-app.env.example
├── systemd/
│   └── company-app.service
├── scripts/
│   └── monitor.sh
└── docs/
    ├── architecture.md
    ├── git-workflow.md
    ├── project-report.md
    └── troubleshooting.md
```

## Requirements

- Ubuntu 26.04.1 LTS on WSL2 (the environment used for this project).
- systemd enabled in WSL2.
- A user with `sudo` privileges.
- Internet access for package installation and Python dependencies.

The setup script contains Ubuntu version guidance, but this README records the environment actually used for the project. Do not interpret the tested environment as proof that every other Ubuntu release or deployment platform has been tested.

## Installation

Run these commands in the Ubuntu terminal:

<<<<<<< HEAD
## Installation instructions
Requirements: Ubuntu 22.04, 24.04 or 26.04 with systemd, sudo access and internet.
=======
>>>>>>> 69b6939 (docs: update project documentation and Ubuntu environment)
```bash
git clone https://github.com/piyushukey0205-gif/company-infrastructure-management.git
cd company-infrastructure-management
sudo ./setup.sh
```

**Important:** Linux paths are case-sensitive. Use the lowercase directory name shown above after cloning.

The setup script installs the required packages, creates the `companyapp` service user and project directories, prepares the virtual environment, installs Python dependencies, creates the environment file with a random secret key, installs the systemd service and Nginx site, configures the cron job and UFW, and performs verification checks.

To skip UFW configuration when appropriate for your lab environment:

```bash
sudo SKIP_FIREWALL=1 ./setup.sh
```

Review the firewall changes before applying them on a remote machine. Incorrect firewall rules can interrupt remote access.

## Deployment and service management

The application is deployed to:

```text
/opt/company-infrastructure-management
```

After changing application or deployment files in the repository, run the setup script again from the repository directory:

```bash
sudo ./setup.sh
```

Useful service commands:

```bash
sudo systemctl status company-app --no-pager
sudo systemctl restart company-app
sudo systemctl stop company-app
sudo journalctl -u company-app -n 30 --no-pager
```

Check and reload Nginx:

```bash
sudo nginx -t
sudo systemctl reload nginx
```

Always run `nginx -t` before reloading after a configuration change.

## Application endpoints

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/` | Application home page |
| GET | `/about` | Project information page |
| GET | `/health` | JSON health status used by monitoring |

Test the health endpoint:

```bash
curl -i http://127.0.0.1/health
```

A successful response should return HTTP `200 OK` and a JSON status indicating that the service is healthy.

## Monitoring and cron

The script `scripts/monitor.sh` checks disk usage, memory usage, CPU usage, and the `/health` endpoint. It writes timestamped output to:

```text
/var/log/company-app/monitor.log
```

Run the monitor manually:

```bash
sudo -u companyapp /opt/company-infrastructure-management/scripts/monitor.sh
```

To trigger threshold warnings for demonstration:

```bash
sudo -u companyapp env THRESHOLD=1 /opt/company-infrastructure-management/scripts/monitor.sh
```

View recent log entries:

```bash
sudo tail -n 20 /var/log/company-app/monitor.log
```

The cron configuration at `/etc/cron.d/company-app-monitor` schedules the monitor every five minutes using `*/5 * * * *`.

## Security notes

- The application runs as the dedicated, non-login `companyapp` user.
- The real environment file and secret key are stored outside the Git repository at `/etc/company-app/company-app.env`.
- Gunicorn listens on localhost; Nginx is the HTTP entry point.
- SSH key hardening is a manual step. Verify key-based login before disabling password authentication.
- UFW is configured by the setup script unless `SKIP_FIREWALL=1` is supplied.
- Opening port 443 does not configure HTTPS. A domain, trusted certificate, and Nginx TLS configuration are required; production HTTPS is not configured in this project.

Do not apply SSH or firewall hardening on a remote server without a tested recovery path.

## Git and GitHub workflow

The project uses `main` as the stable branch and feature branches for changes. Feature branches are merged through pull requests. The repository documents a merge conflict in `app.py`, its resolution, and the `v1.0` release.

See [docs/git-workflow.md](docs/git-workflow.md).

## Troubleshooting

Common issues include:

- **502 Bad Gateway:** Check whether `company-app` is active and whether Gunicorn is listening on `127.0.0.1:5000`.
- **Nginx configuration error:** Run `sudo nginx -t` and inspect the reported file and line.
- **Permission error in monitor log:** Check ownership and permissions of `/var/log/company-app`.
- **Cron not running:** Check `systemctl status cron` and confirm the cron file permissions and schedule.
- **WSL2 service behaviour:** Confirm systemd is enabled and the WSL instance is running.

See [docs/troubleshooting.md](docs/troubleshooting.md) for diagnostic commands and recorded incidents.

## Reproducing the tested environment

On a fresh Ubuntu 26.04.1 LTS WSL2 instance with systemd enabled:

1. Clone the repository using the commands in **Installation**.
2. Run `sudo ./setup.sh`.
3. Confirm the script reports `SETUP COMPLETE: all checks passed.`
4. Run `curl -i http://127.0.0.1/health` and confirm an HTTP `200 OK` response.
5. Check `sudo systemctl status company-app --no-pager`.
6. Run the monitoring script and inspect its log.

## Assumptions and limitations

- The project was tested on Ubuntu 26.04.1 LTS under WSL2; it is not a claim of deployment to a public cloud server.
- WSL2 firewall enforcement, inbound networking, and localhost SSH behaviour can differ from a conventional Linux server.
- Cron runs only while the WSL instance is running.
- Trusted production HTTPS is not configured because the project does not include a domain and certificate.
- Log rotation is not configured.
