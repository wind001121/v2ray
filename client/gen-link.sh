#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage:
  gen-link.sh <domain> <uuid> <ws-path> [remark]
  gen-link.sh --from <info.env path>
USAGE
    exit 1
}

if [[ "${1:-}" == "--from" ]]; then
    [[ -n "${2:-}" && -f "$2" ]] || usage
    source "$2"
    REMARK="${REMARK:-vps-$(echo "$DOMAIN" | cut -d. -f1)}"
elif [[ $# -lt 3 ]]; then
    usage
else
    DOMAIN="$1"; UUID="$2"; WS_PATH="$3"
    REMARK="${4:-vps-$(echo "$DOMAIN" | cut -d. -f1)}"
fi

urlencode() {
    local s="$1" i c out=""
    for ((i=0;i<${#s};i++)); do
        c="${s:i:1}"
        case "$c" in
            [a-zA-Z0-9.~_-]) out+="$c" ;;
            *) out+=$(printf '%%%02X' "'$c") ;;
        esac
    done
    printf '%s' "$out"
}

ENCODED_PATH=$(urlencode "$WS_PATH")
VLESS_URL="vless://${UUID}@${DOMAIN}:443?encryption=none&security=tls&sni=${DOMAIN}&type=ws&host=${DOMAIN}&path=${ENCODED_PATH}#${REMARK}"

echo "$VLESS_URL" | tee vless-link.txt

if command -v qrencode >/dev/null 2>&1; then
    qrencode -o vless-qr.png -s 8 "$VLESS_URL"
    echo "QR code: $(pwd)/vless-qr.png"
    qrencode -t ANSIUTF8 "$VLESS_URL"
else
    echo "Install qrencode for QR: apt install qrencode"
fi

TPL="$(dirname "$0")/../vps/templates/config.client.json.tpl"
if [[ -f "$TPL" ]]; then
    sed -e "s|__DOMAIN__|${DOMAIN}|g" \
        -e "s|__UUID__|${UUID}|g" \
        -e "s|__WS_PATH__|${WS_PATH}|g" \
        "$TPL" > client-config.json
    echo "Generated: $(pwd)/client-config.json"
    echo "  SOCKS5: 127.0.0.1:10808 | HTTP: 127.0.0.1:10809"
fi
