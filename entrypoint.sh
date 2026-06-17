#!/bin/sh
set -e

printenv > /etc/chores.env
chmod 644 /etc/chores.env

exec "$@"
