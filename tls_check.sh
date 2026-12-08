#!/usr/bin/env bash
# tls_check.sh - TLS sertifikatlarining amal qilish muddatini monitoring qilish
# Muallif: Yusupov B. (0271-23 SAXo')
# Foydalanish: ./tls_check.sh [-f targets.conf] [-w kun] [-c kun] [-l logfile]
#   targets.conf qatorlari:  file:<yo'l>   yoki   <host>:<port>[:<sni>]
# Chiqish kodlari: 0 - hammasi OK, 1 - WARNING bor, 2 - CRITICAL/EXPIRED bor, 3 - xatolik bor

set -u

TARGETS="targets.conf"
WARN_DAYS=30
CRIT_DAYS=7
LOG_FILE="logs/tls_check.log"
ALERT_FILE="logs/alerts.log"
TIMEOUT=5

while getopts "f:w:c:l:h" opt; do
  case "$opt" in
    f) TARGETS="$OPTARG" ;;
    w) WARN_DAYS="$OPTARG" ;;
    c) CRIT_DAYS="$OPTARG" ;;
    l) LOG_FILE="$OPTARG" ;;
    h|*) echo "Foydalanish: $0 [-f targets.conf] [-w kun] [-c kun] [-l logfile]"; exit 3 ;;
  esac
done

# Ranglar (faqat terminalga chiqarilganda yoki FORCE_COLOR=1 bo'lsa)
if [[ -t 1 || "${FORCE_COLOR:-0}" == "1" ]]; then
  RED=$'\e[1;31m'; YEL=$'\e[1;33m'; GRN=$'\e[1;32m'; MAG=$'\e[1;35m'; BLD=$'\e[1m'; RST=$'\e[0m'
else
  RED=""; YEL=""; GRN=""; MAG=""; BLD=""; RST=""
fi

[[ -r "$TARGETS" ]] || { echo "${RED}XATO:${RST} $TARGETS fayli topilmadi"; exit 3; }
mkdir -p "$(dirname "$LOG_FILE")" "$(dirname "$ALERT_FILE")"

NOW=$(date +%s)
STAMP=$(date '+%Y-%m-%d %H:%M:%S')
ok=0; warn=0; crit=0; expd=0; err=0

log()   { echo "$STAMP $*" >> "$LOG_FILE"; }
alert() { echo "$STAMP $*" >> "$ALERT_FILE"; command -v logger >/dev/null && logger -t tls-monitor "$*"; }

# Sertifikatni (PEM) olish: lokal fayldan yoki tarmoq xizmatidan
get_cert() {
  local t="$1"
  if [[ "$t" == file:* ]]; then
    local f="${t#file:}"
    [[ -r "$f" ]] || return 1
    cat "$f"
  else
    IFS=: read -r host port sni <<< "$t"
    sni="${sni:-$host}"
    timeout "$TIMEOUT" openssl s_client -connect "${host}:${port}" -servername "$sni" \
        </dev/null 2>/dev/null | openssl x509 2>/dev/null
  fi
}

printf "${BLD}%-28s %-13s %-26s %5s  %-9s${RST}\n" "OBYEKT" "CN" "AMAL QILISH MUDDATI" "KUN" "HOLAT"
printf '%.0s-' {1..84}; echo

while read -r target; do
  [[ -z "$target" || "$target" == \#* ]] && continue
  pem=$(get_cert "$target")
  if [[ -z "$pem" ]]; then
    printf "%-28s %-13s %-26s %5s  ${MAG}%-9s${RST}\n" "$target" "-" "-" "-" "ERROR"
    log "ERROR $target sertifikat olinmadi"; alert "ERROR $target: sertifikatni o'qib bo'lmadi"
    ((err++)); continue
  fi
  end=$(openssl x509 -noout -enddate <<< "$pem" | cut -d= -f2)
  cn=$(openssl x509 -noout -subject -nameopt multiline <<< "$pem" | awk -F' = ' '/commonName/{print $2}')
  end_ts=$(date -d "$end" +%s)
  days=$(( (end_ts - NOW) / 86400 ))
  (( end_ts < NOW )) && days=$(( days - 1 ))

  if   (( end_ts < NOW ));        then st="EXPIRED";  col=$RED; ((expd++))
  elif (( days <= CRIT_DAYS ));   then st="CRITICAL"; col=$RED; ((crit++))
  elif (( days <= WARN_DAYS ));   then st="WARNING";  col=$YEL; ((warn++))
  else                                 st="OK";       col=$GRN; ((ok++))
  fi

  printf "%-28s %-13s %-26s %5s  ${col}%-9s${RST}\n" "$target" "$cn" "$end" "$days" "$st"
  log "$st $target cn=$cn not_after=\"$end\" days_left=$days"
  [[ "$st" != "OK" ]] && alert "$st $target ($cn): $days kun qoldi, muddat: $end"
done < "$TARGETS"

printf '%.0s-' {1..84}; echo
echo "Chegaralar: WARNING <= ${WARN_DAYS} kun, CRITICAL <= ${CRIT_DAYS} kun"
echo "Natija: ${GRN}OK=$ok${RST}  ${YEL}WARNING=$warn${RST}  ${RED}CRITICAL=$crit  EXPIRED=$expd${RST}  ${MAG}ERROR=$err${RST}"
log "SUMMARY ok=$ok warning=$warn critical=$crit expired=$expd error=$err"

if   (( err > 0 ));                then exit 3
elif (( crit > 0 || expd > 0 ));   then exit 2
elif (( warn > 0 ));               then exit 1
else                                    exit 0
fi
