#!/bin/bash
set -e

# Initialise database on first run
if [ ! -f /app/database.db ]; then
    python3 /app/init_db.py
fi

# Start supervisord (manages Flask + sshd)
exec /usr/bin/supervisord -n -c /etc/supervisor/supervisord.conf
