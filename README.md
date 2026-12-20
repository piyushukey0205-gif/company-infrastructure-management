# Company Infrastructure Management

DevOps 1 End-Term Project (STDE202), Vijaybhoomi University.
Author: Piyush Ukey

## Project overview
A small Flask company web application deployed on an Ubuntu server and served through an Nginx reverse proxy. The project shows server preparation, deployment with systemd, security (SSH keys and UFW), networking tests, monitoring with Bash and cron, full setup automation, Git/GitHub workflow and troubleshooting.

## Objectives
- Prepare an Ubuntu server with a dedicated service user and a virtual environment.
- Deploy a Flask app (`/`, `/about`, `/health`) as a systemd service.
- Expose it only through Nginx on port 80.
- Secure the server with SSH keys and UFW (22, 80, 443 only).
- Monitor disk, memory, CPU and app health every 5 minutes.
- Rebuild everything with one script (`setup.sh`).
- Practise Git: 8+ commits, branches, pull requests, a merge conflict, a release tag.

## Technologies used
Ubuntu Linux, Python 3, Flask, Gunicorn, Nginx, systemd, UFW, SSH, Bash, cron, Git, GitHub.

## Architecture
Details: [docs/architecture.md](docs/architecture.md)

## Directory structure
company-infrastructure-management/
├── app.py
├── requirements.txt
├── setup.sh
├── README.md
├── .gitignore
├── config/
│ ├── company-app.conf (Nginx site)
│ ├── company-app-monitor.cron (cron schedule)
│ └── company-app.env.example (environment template, no secrets)
├── systemd/
│ └── company-app.service
├── scripts/
│ └── monitor.sh
└── docs/
    ├── architecture.md
    ├── troubleshooting.md
    ├── project-report.md
    ├── viva-questions.md
    └── git-workflow.md

## Installation instructions
Requirements: Ubuntu 22.04 or 24.04 with systemd, sudo access and internet.
```bash
git clone https://github.com/piyushukey0205-gif/Company-Infrastructure-Management.git
cd Company-Infrastructure-Management
sudo ./setup.sh
```
`setup.sh` installs packages, creates the `companyapp` user, directories and permissions, builds the virtual environment, creates `/etc/company-app/company-app.env` with a random `SECRET_KEY`, installs the systemd service, the Nginx site and the cron job, configures UFW and verifies the result. Run it again at any time; it is safe to repeat.
Use `sudo SKIP_FIREWALL=1 ./setup.sh` to skip the firewall step.

## Deployment instructions
Code is deployed to `/opt/company-infrastructure-management`. After changing the code in the repository, run `sudo ./setup.sh` again: changed files are copied and the service is restarted.

Service commands:
```bash
sudo systemctl start|stop|restart company-app
sudo systemctl status company-app --no-pager
sudo journalctl -u company-app -n 30 --no-pager
```
Nginx commands: `sudo nginx -t` (always first), then `sudo systemctl reload nginx`.

## Application endpoints
- `GET /` homepage (HTML, 200)
- `GET /about` about page (HTML, 200)
- `GET /health` JSON `{"status":"healthy", ...}` (200); used by the monitoring script
- any other URL returns a JSON 404 error

```bash
curl -i http://127.0.0.1/health
```

## Monitoring instructions
`scripts/monitor.sh` checks disk, memory, CPU, `/health` and the time, warns at 80% or more, and writes to `/var/log/company-app/monitor.log`.
```bash
sudo -u companyapp /opt/company-infrastructure-management/scripts/monitor.sh
sudo -u companyapp env THRESHOLD=1 /opt/company-infrastructure-management/scripts/monitor.sh   # shows warnings
tail -n 20 /var/log/company-app/monitor.log
```
Cron (`/etc/cron.d/company-app-monitor`) runs it with `*/5 * * * *`.

## Manual security steps (not done by setup.sh on purpose)
Create an SSH key, test it, and only then disable password login:
```bash
ssh-keygen -t ed25519 -C "devops-project-key" -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
ssh -i ~/.ssh/id_ed25519 localhost 'echo KEY-LOGIN-OK'        # must work BEFORE the next step
printf 'PasswordAuthentication no\nPermitRootLogin no\nPubkeyAuthentication yes\n' | sudo tee /etc/ssh/sshd_config.d/00-hardening.conf
sudo sshd -t && sudo systemctl reload ssh
```
Recovery: use the provider console (or `wsl` on Windows), delete `/etc/ssh/sshd_config.d/00-hardening.conf`, run `sudo systemctl reload ssh`.

HTTPS needs a domain and a trusted certificate (for example Let's Encrypt with certbot). Port 443 is only opened in the firewall; HTTPS is not configured in this project.

## Troubleshooting
Typical problems: 502 Bad Gateway (app stopped), Nginx configuration errors, permission errors on logs. See [docs/troubleshooting.md](docs/troubleshooting.md).

## Git workflow
`main` is always deployable. Feature work happens on `feature/<name>` branches and reaches `main` through GitHub Pull Requests (merge commit); documentation-only commits were made directly on `main`. Commit messages use `type: description` (`feat`, `fix`, `docs`, `build`, `chore`, `merge`). The merge conflict that was created and resolved is documented in [docs/git-workflow.md](docs/git-workflow.md). The first release is tagged `v1.0`.

## How to reproduce the project
1. Use a fresh Ubuntu 22.04 or 24.04 machine with systemd.
2. `git clone https://github.com/piyushukey0205-gif/Company-Infrastructure-Management.git`
3. `cd Company-Infrastructure-Management && sudo ./setup.sh`
4. Expect `SETUP COMPLETE: all checks passed.`
5. Test: `curl -i http://127.0.0.1/health` returns `200 OK` from Nginx.
6. Perform the manual SSH steps above.

## Assumptions and limitations
- HTTPS with a trusted certificate is not configured (no domain).
- On WSL, UFW enforcement and the SSH test (to `localhost`) differ from a real cloud server.
- Cron only runs while the machine or WSL instance is running.
- Log rotation is not configured.
