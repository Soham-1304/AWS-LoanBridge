# LoanBridge Microfinance Cloud

A Flask + MySQL microfinance/rural-banking portal, deployed on AWS (EC2, RDS,
S3, CloudWatch, IAM, VPC) with Docker, Apache reverse proxy, systemd, and
cron-driven automation. Built for Case Study 13 — B.Tech CSE Semester IV
Cloud Infrastructure Project.

## Repo layout

```
LoanBridge-Microfinance-Cloud/
├── app/                    # Flask application
│   ├── app.py
│   ├── requirements.txt
│   ├── Dockerfile
│   ├── .env.example
│   └── templates/           # login, dashboard, customers, loans, etc.
├── database/
│   └── schema.sql           # tables + seed data for RDS MySQL
├── scripts/
│   ├── backup.sh            # nightly DB backup → S3
│   ├── health_check.sh      # service/disk/memory health check
│   ├── deploy.sh            # git pull + restart on EC2
│   └── crontab.txt          # the 4 scheduled jobs
├── deploy/
│   ├── loanbridge.conf       # Apache reverse-proxy vhost
│   └── loanbridge.service    # systemd unit for Gunicorn/Flask
├── docs/
│   └── architecture.txt      # ASCII diagram — redraw in draw.io for submission
├── docker-compose.yml        # local app + MySQL for testing without AWS
└── .gitignore
```

## Run it locally (no AWS needed)

```bash
docker compose up --build
```

Then open http://localhost:5001 and log in with:

| Username | Password     | Role    |
|----------|--------------|---------|
| admin    | Admin@1234   | admin   |
| manager1 | Manager@1234 | manager |

> These are demo seed credentials from `database/schema.sql`. Change them
> before deploying anywhere reachable by the public internet.

## Deploy on AWS (summary)

1. **IAM** — create `loanbridge-admin` user and `LoanBridgeEC2Role`
   (S3, CloudWatch, RDS access) for EC2.
2. **VPC** — `LoanBridge-VPC` (10.0.0.0/16), public subnet, Internet
   Gateway, route table, and two security groups (`SG-LoanBridge-Web`,
   `SG-LoanBridge-DB`).
3. **EC2** — launch Amazon Linux 2023, attach `LoanBridgeEC2Role`, install
   Apache + Python + Docker, copy `app/` to `/var/www/loanbridge/app`.
4. **RDS** — MySQL 8.0 `db.t3.micro`, private, only reachable from the web
   security group. Load `database/schema.sql`.
5. **Deploy configs** — copy `deploy/loanbridge.conf` to
   `/etc/httpd/conf.d/` and `deploy/loanbridge.service` to
   `/etc/systemd/system/`, then `systemctl daemon-reload && systemctl
   enable --now loanbridge httpd`.
6. **S3** — `loanbridge-storage` bucket with `/backups /logs /static`
   folders and a 30-day lifecycle rule on `backups/`.
7. **Automation** — `chmod +x scripts/*.sh`, load `scripts/crontab.txt`
   into `crontab -e`.
8. **CloudWatch** — install the CloudWatch Agent, build a dashboard, and
   set a CPU > 70% alarm with an SNS email subscription.

Full step-by-step console instructions are in the original project guide.

## Environment variables

The app reads `DB_HOST`, `DB_USER`, `DB_PASS`, and `SECRET_KEY` from the
environment (see `app/.env.example`), with safe-for-demo defaults only when
unset. Set real values via the systemd unit, Docker `-e` flags, or
`docker-compose.yml` — never hardcode production credentials in `app.py`.

## Tech stack

Flask · Gunicorn · MySQL 8.0 · Docker · Apache (reverse proxy) · AWS EC2 ·
AWS RDS · AWS S3 · AWS CloudWatch · AWS IAM · systemd · cron
