#!/bin/bash
# Installs the nightly homelab backup. Run on ubuntu-srv: sudo bash install.sh
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "Run it with sudo: sudo bash install.sh"; exit 1; }
cd "$(dirname "$(readlink -f "$0")")"
CONF=/etc/homelab-backup
REPO=/var/backups/homelab-restic

echo "Installing restic"
command -v restic >/dev/null || { apt-get update -qq; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq restic >/dev/null; }
install -d -m 700 "$CONF" /var/lib/homelab-backup

if [ ! -s "$CONF/password" ]; then
  echo
  echo "Choose a password for the backups. Use a new one, at least 12 characters."
  echo "Save it in your password manager NOW. Without it, nobody can open the backups."
  while true; do
    read -rsp "Backup password: " one; echo
    read -rsp "Same again:      " two; echo
    if [ "$one" != "$two" ]; then echo "They are different. Try again."
    elif [ "${#one}" -lt 12 ]; then echo "Too short. Use at least 12 characters."
    else break; fi
  done
  (umask 077; printf '%s\n' "$one" > "$CONF/password")
  unset one two
fi

if [ ! -e "$CONF/discord-webhook" ]; then
  echo
  echo "Discord alert if a backup fails: paste a webhook URL, or press Enter to skip."
  read -rsp "Webhook URL: " hook; echo
  if [[ "$hook" == https://discord.com/api/webhooks/* || "$hook" == https://discordapp.com/api/webhooks/* ]]; then
    (umask 077; printf '%s\n' "$hook" > "$CONF/discord-webhook")
  elif [ -n "$hook" ]; then echo "That is not a Discord webhook URL, so alerts are off for now."
  fi
  unset hook
fi

install -m 755 homelab-backup /usr/local/sbin/homelab-backup
install -m 644 homelab-backup.service homelab-backup.timer /etc/systemd/system/
[ -f "$REPO/config" ] || restic init -q -r "$REPO" --password-file "$CONF/password"
[ ! -s "$CONF/discord-webhook" ] || /usr/local/sbin/homelab-backup test-alert

echo
echo "Running the first backup"
/usr/local/sbin/homelab-backup run || { echo "The first backup failed, so the old job was left alone."; exit 1; }

# Turn off the old 2 a.m. job only now that the new one is proven.
if crontab -l 2>/dev/null | grep -qE '^[^#].*/opt/homelab/scripts/backup\.sh'; then
  crontab -l > /root/crontab.before-homelab-backup
  sed -E 's|^([^#].*/opt/homelab/scripts/backup\.sh.*)$|# replaced by homelab-backup.timer: \1|' /root/crontab.before-homelab-backup | crontab -
  echo "The old 2 a.m. backup job is switched off (its line is kept as a comment)."
fi
systemctl daemon-reload
systemctl enable --now homelab-backup.timer >/dev/null 2>&1
echo
systemctl list-timers homelab-backup.timer --no-pager | head -2
echo
echo "ALL DONE. The homelab is backed up every evening at 9 p.m., or at the next start if it was off."
