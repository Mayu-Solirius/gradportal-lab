FROM ubuntu:22.04

USER root

ENV DEBIAN_FRONTEND=noninteractive

# Install Netcat so grads can attempt to launch a reverse shell
RUN apt-get update && apt-get install -y \
    python3 \
    python3-pip \
    openssh-server \
    supervisor \
    sudo \
    cron \
    git \
    vim \
    findutils \
    zip \
    curl \
    netcat \
    && rm -rf /var/lib/apt/lists/*

# Create developer user
RUN useradd -m -s /bin/bash developer && \
    echo "developer:Summer2026!" | chpasswd && \
    echo "root:RootMePlease2026!" | chpasswd

# SSH setup
RUN mkdir -p /var/run/sshd && \
    sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config && \
    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config

# App
WORKDIR /app
COPY app/ /app/

RUN pip3 install --no-cache-dir -r requirements.txt

# Ensure static directory exists for backup.zip
RUN mkdir -p /app/static

# Flags
RUN echo "HTB{easy_user_flag_gradportal}" > /home/developer/user.txt && \
    chown developer:developer /home/developer/user.txt && \
    chmod 644 /home/developer/user.txt && \
    echo "HTB{easy_root_flag_gradportal}" > /root/root.txt && \
    chmod 600 /root/root.txt

# sudo rule: developer can run vim as root with no password
RUN mkdir -p /etc/sudoers.d && \
    printf '%s\n' "developer ALL=(root) NOPASSWD: /usr/bin/vim" > /etc/sudoers.d/developer && \
    chmod 0440 /etc/sudoers.d/developer && \
    visudo -cf /etc/sudoers.d/developer

# Secondary privesc: readable .env with root password
RUN mkdir -p /etc/gradportal && \
    printf "APP_ENV=development\nROOT_PASSWORD=RootMePlease2026!\n" > /etc/gradportal/.env && \
    chown root:root /etc/gradportal/.env && \
    chmod 644 /etc/gradportal/.env

# Writable cron script (secondary privesc)
RUN printf '#!/bin/bash\n# backup routine\necho backup ok\n' > /usr/local/bin/backup.sh && \
    chmod 777 /usr/local/bin/backup.sh && \
    echo "* * * * * root /usr/local/bin/backup.sh" >> /etc/crontab

# Leaky bash history
RUN printf 'ls\npwd\nmysql -u root -pRootMePlease2026!\nsu root\n' \
    > /home/developer/.bash_history && \
    chown developer:developer /home/developer/.bash_history

# Backup zip (alternate cred discovery path)
RUN mkdir -p /tmp/backup_build && \
    cp /app/app.py /tmp/backup_build/ && \
    cp /app/requirements.txt /tmp/backup_build/ && \
    printf "APP_ENV=development\nADMIN_USER=admin\nADMIN_PASSWORD=admin123\nSSH_USER=developer\nSSH_PASSWORD=Summer2026!\nROOT_PASSWORD=RootMePlease2026!\n" \
        > /tmp/backup_build/.env && \
    printf "SECRET_KEY=dev-secret-key\nDATABASE=database.db\n" > /tmp/backup_build/config.py && \
    cd /tmp/backup_build && zip -r /app/static/backup.zip . && \
    rm -rf /tmp/backup_build

# Exposed .git with secret in history
RUN cd /app && git init && \
    git config user.email "dev@gradportal.internal" && \
    git config user.name "Developer" && \
    printf "APP_ENV=development\nSSH_PASSWORD=Summer2026!\nROOT_PASSWORD=RootMePlease2026!\n" > .env.bak && \
    git add .env.bak && \
    git commit -m "initial commit - DO NOT PUSH" && \
    rm .env.bak && \
    git add -A && \
    git commit -m "remove sensitive env file" && \
    chmod -R 755 /app/.git

# Supervisor config
COPY scripts/supervisord.conf /etc/supervisor/conf.d/gradportal.conf

# Entrypoint
COPY scripts/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 80 22

USER root

CMD ["/entrypoint.sh"]
