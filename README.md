# chores

Personal background tasks run in a single Docker container on a cron schedule.

## Chores

| Chore | Schedule | Description |
|-------|----------|-------------|
| [citylauf-checker](chores/citylauf-checker/check.sh) | Every 6 hours | Sends an SMS when the Rostocker Citylauf appears on raceresult.com |
| [koeln-termin-checker](chores/koeln-termin-checker/check.sh) | Every 30 minutes | DMs two Discord users via egon once Kundenzentrum Köln appointments are available, then stops checking |

## Configuration

Copy `.env.example` to `.env` and set your values:

```bash
cp .env.example .env
```

| Variable | Description |
|----------|-------------|
| `TEXTBELT_API_KEY` | API key from [textbelt.com](https://textbelt.com) |
| `PHONE_NUMBER` | E.164 phone number to receive SMS (e.g. `+49123123123`) |
| `EGON_DISCORD_TOKEN` | Discord bot token of egon, used to DM appointment alerts |

After creating or changing `.env`, recreate the container so it picks up the values:

```bash
docker compose up -d --build --force-recreate
```

## Local development

```bash
docker compose up --build -d
docker compose logs -f
```

Chore output appears in docker logs when cron runs (every 5 minutes while testing).

To reset the one-time SMS sentinel:

```bash
docker compose exec citylauf-checker rm /data/*.flag
```

## Adding a chore

1. Create a script under `chores/<name>/`.
2. Add a cron entry to `crontab` that calls `/app/chores/run.sh <name> /app/chores/<name>/script.sh` (Debian `/etc/cron.d/` format — include the `root` user field).
3. If the chore needs env vars or volumes, update `docker-compose.yml` and `deployment.json`. Container env vars are written to `/etc/chores.env` at startup for cron jobs to source.

## Deployment

Pushes to `master` that change `deployment.json` trigger a build and deploy to `home.mbuelow.dev` via GitHub Actions. Secrets (`TEXTBELT_API_KEY`, `PHONE_NUMBER`) are passed to the container at deploy time.
