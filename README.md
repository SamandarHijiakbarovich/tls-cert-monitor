# tls-cert-monitor

Linux tizimida TLS sertifikatlarining amal qilish muddatini monitoring qiluvchi Bash skript.
"Ochiq kodli operatsion tizimlar xavfsizligi" fani, mustaqil ish (41-variant).

Skript diskdagi sertifikat fayllarini va tarmoq xizmatlarini (`openssl s_client`) tekshiradi, muddat tugashiga
qolgan kunlarni hisoblaydi va holatni aniqlaydi:

| Holat | Shart | Chiqish kodi |
|---|---|---|
| OK | qolgan kunlar > WARNING chegarasi | 0 |
| WARNING | CRITICAL < kunlar ≤ WARNING (standart 30) | 1 |
| CRITICAL | 0 ≤ kunlar ≤ CRITICAL (standart 7) | 2 |
| EXPIRED | muddat o'tgan | 2 |
| ERROR | sertifikatni olib bo'lmadi | 3 |

Natija rangli jadval ko'rinishida chiqadi, `logs/tls_check.log` jurnaliga yoziladi, OK bo'lmaganlari
`logs/alerts.log` va `logger -t tls-monitor` orqali tizim jurnaliga tushadi.

## Talablar

Linux (Ubuntu 22.04+ da sinalgan), `bash`, `openssl` (3.x), `coreutils` (`date`, `timeout`).

## Foydalanish

```bash
chmod +x tls_check.sh
cp examples/targets.conf .        # obyektlar ro'yxati
./tls_check.sh                    # standart chegaralar: -w 30 -c 7
./tls_check.sh -w 14 -c 5         # 47 kunlik sertifikatlar uchun qat'iyroq chegaralar
./tls_check.sh -f boshqa.conf -l /var/log/tls_check.log
echo $?                           # 0/1/2/3 - Nagios/Zabbix bilan mos
```

`targets.conf` formati:

```
# izoh
file:/etc/ssl/certs/web.crt          # diskdagi sertifikat
example.com:443                      # tarmoq xizmati (SNI = host)
127.0.0.1:8443:web.lab.uz            # host:port:sni
```

## Avtomatlashtirish

systemd (foydalanuvchi rejimida):

```bash
mkdir -p ~/.config/systemd/user
cp systemd/tls-monitor.service systemd/tls-monitor.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now tls-monitor.timer
```

yoki cron: `crontab examples/crontab.txt`.

## Laboratoriya muhiti

`lab/setup_lab.sh` test CA va turli muddatli sertifikatlar (365, 20, 5 kun va muddati o'tgan) yaratadi,
`lab/start_services.sh` esa ularni `openssl s_server` orqali 8443/9443/10443 portlarida ishga tushiradi:

```bash
bash lab/setup_lab.sh ~/tls-monitor
bash lab/start_services.sh ~/tls-monitor
cd ~/tls-monitor && ./tls_check.sh
```
