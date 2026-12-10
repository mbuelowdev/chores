FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates cron curl jq \
    && rm -rf /var/lib/apt/lists/*

COPY crontab /etc/cron.d/chores
RUN chmod 0644 /etc/cron.d/chores

COPY entrypoint.sh /entrypoint.sh
RUN chmod 0755 /entrypoint.sh

COPY . /app
RUN chmod +x /app/chores/run.sh /app/chores/citylauf-checker/check.sh /app/chores/koeln-termin-checker/check.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["cron", "-f"]
