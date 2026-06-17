FROM alpine:3.20

# Install curl, dcron (minimal cron daemon), and jq
RUN apk add --no-cache curl dcron jq

# Copy the crontab
COPY crontab /etc/crontabs/root

# Copy code
COPY . /app

# dcron runs in the foreground
CMD ["crond", "-f", "-d", "8"]