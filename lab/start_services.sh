#!/usr/bin/env bash
# Lokal TLS xizmatlarini openssl s_server orqali systemd foydalanuvchi xizmatlari sifatida ishga tushirish.
# Foydalanish: bash lab/start_services.sh [katalog]      To'xtatish: systemctl --user stop tls-web tls-mail tls-vpn
set -euo pipefail

LAB="${1:-$HOME/tls-monitor}"
for s in web:8443 mail:9443 vpn:10443; do
  n=${s%%:*}; p=${s##*:}
  systemctl --user stop "tls-$n" 2>/dev/null || true
  systemd-run --user --unit="tls-$n" -p WorkingDirectory="$LAB" \
    openssl s_server -accept "$p" -cert "certs/$n.lab.uz.crt" -key "certs/$n.lab.uz.key" -www -quiet
done
sleep 1
ss -tln | grep -E 'State|:(8443|9443|10443) '
