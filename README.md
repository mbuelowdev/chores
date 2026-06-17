# chores

Personal background tasks run in a single Docker container on a cron schedule.

## Chores

| Chore | Schedule | Description |
|-------|----------|-------------|
| [citylauf-checker](chores/citylauf-checker/check.sh) | Every 6 hours | Sends an SMS when the Rostocker Citylauf appears on raceresult.com |

## Configuration

Copy `.env.example` to `.env` and set:

| Variable | Description |
|----------|-------------|
| `TEXTBELT_API_KEY` | API key from [textbelt.com](https://textbelt.com) |
| `PHONE_NUMBER` | E.164 phone number to receive SMS (e.g. `+49123123123`) |

## Local development

```bash
docker compose up --build
```

Logs are written to `/var/log/citylauf.log` inside the container.

To reset the one-time SMS sentinel:

```bash
docker compose exec citylauf-checker rm /data/sms_sent.flag
```

## Adding a chore

1. Create a script under `chores/<name>/`.
2. Add a cron entry to `crontab`.
3. If the chore needs env vars or volumes, update `docker-compose.yml` and `deployment.json`.

## Deployment

Pushes to `master` that change `deployment.json` trigger a build and deploy to `home.mbuelow.dev` via GitHub Actions. Secrets (`TEXTBELT_API_KEY`, `PHONE_NUMBER`) are passed to the container at deploy time.
