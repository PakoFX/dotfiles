#!/usr/bin/env bash
# Configura timeshift: copias del sistema (sin /home) guardadas en la partición de /home.
# Diario (guarda 5) y semanal (guarda 3). Correr con: sudo bash configurar.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Córrelo con sudo"; exit 1; }

UUID=$(findmnt -no UUID /home)
install -d -m 755 /etc/timeshift
[ -f /etc/timeshift/timeshift.json ] && cp /etc/timeshift/timeshift.json /etc/timeshift/timeshift.json.antes
cat > /etc/timeshift/timeshift.json <<JSON
{
  "backup_device_uuid" : "$UUID",
  "parent_device_uuid" : "",
  "do_first_run" : "false",
  "btrfs_mode" : "false",
  "include_btrfs_home_for_backup" : "false",
  "include_btrfs_home_for_restore" : "false",
  "stop_cron_emails" : "true",
  "schedule_monthly" : "false",
  "schedule_weekly" : "true",
  "schedule_daily" : "true",
  "schedule_hourly" : "false",
  "schedule_boot" : "false",
  "count_monthly" : "2",
  "count_weekly" : "3",
  "count_daily" : "5",
  "count_hourly" : "6",
  "count_boot" : "5",
  "date_format" : "%Y-%m-%d %H:%M:%S",
  "exclude" : [
    "/home/**",
    "/root/**",
    "/var/cache/pacman/pkg/**",
    "/var/lib/docker/**",
    "/var/tmp/**",
    "/swapfile"
  ],
  "exclude-apps" : []
}
JSON
echo "✓ Configuración guardada (copias en la partición de /home, UUID $UUID)"

# timeshift programa sus copias con cron
systemctl enable --now cronie
echo "✓ cron activado"

echo "⠋ Creando la primera copia (tarda unos minutos)…"
timeshift --create --comments "Primera copia" --tags D
timeshift --list
