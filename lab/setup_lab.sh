#!/usr/bin/env bash
# Test sertifikatlash markazi (CA) va turli muddatli server sertifikatlarini yaratish.
# Foydalanish: bash lab/setup_lab.sh [katalog]   (standart: ~/tls-monitor)
set -euo pipefail

LAB="${1:-$HOME/tls-monitor}"
mkdir -p "$LAB"/{ca,certs,logs}
cd "$LAB"

# Ildiz CA: RSA 4096, SHA-256, 10 yil
openssl req -x509 -newkey rsa:4096 -nodes -sha256 -days 3650 \
  -keyout ca/ca.key -out ca/ca.crt -subj "/C=UZ/O=TATU Lab/CN=TATU Lab Root CA" 2>/dev/null
echo "CA yaratildi: $(openssl x509 -in ca/ca.crt -noout -subject)"

issue() {  # issue <domen> <openssl x509 muddat parametrlari...>
  local h="$1"; shift
  openssl req -newkey rsa:2048 -nodes -keyout "certs/$h.key" -out "certs/$h.csr" \
    -subj "/C=UZ/O=TATU Lab/CN=$h" 2>/dev/null
  printf 'subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\n' "$h" > "certs/$h.ext"
  openssl x509 -req -in "certs/$h.csr" -CA ca/ca.crt -CAkey ca/ca.key -CAcreateserial \
    "$@" -extfile "certs/$h.ext" -out "certs/$h.crt" 2>/dev/null
  echo "$h -> $(openssl x509 -in "certs/$h.crt" -noout -enddate)"
}

issue web.lab.uz  -days 365        # OK
issue mail.lab.uz -days 20         # WARNING
issue vpn.lab.uz  -days 5          # CRITICAL
# muddati o'tgan sertifikat (OpenSSL 3.5+ dagi -not_before/-not_after)
issue old.lab.uz  -not_before "$(date -u -d '-400 days' +%Y%m%d%H%M%SZ)" \
                  -not_after  "$(date -u -d '-8 days' +%Y%m%d%H%M%SZ)"   # EXPIRED

cat > targets.conf <<'EOF'
# TLS monitoring obyektlari
# lokal sertifikat fayllari
file:certs/web.lab.uz.crt
file:certs/mail.lab.uz.crt
file:certs/vpn.lab.uz.crt
file:certs/old.lab.uz.crt
# tarmoq xizmatlari (host:port:sni)
127.0.0.1:8443:web.lab.uz
127.0.0.1:9443:mail.lab.uz
127.0.0.1:10443:vpn.lab.uz
EOF
echo "targets.conf yaratildi"
