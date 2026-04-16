#!/usr/bin/env bash
set -euo pipefail
RED='\033[31m'; GREEN='\033[32m'; YELLOW='\033[33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || error "Please run as root: sudo bash $0 <domain>"
DOMAIN="${1:-}"
[[ -n "$DOMAIN" ]] || error "Usage: sudo bash $0 <domain>"

WORK_DIR="/opt/v2ray-vpn"
UUID="$(cat /proc/sys/kernel/random/uuid)"
WS_PATH="/$(head -c6 /dev/urandom | xxd -p)"
V2RAY_PORT=10000

info "Domain:   $DOMAIN"
info "UUID:     $UUID"
info "WS Path:  $WS_PATH"

install_pkgs() {
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -y && apt-get install -y curl socat cron nginx ca-certificates
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y curl socat cronie nginx ca-certificates && systemctl enable --now crond
    elif command -v yum >/dev/null 2>&1; then
        yum install -y curl socat cronie nginx ca-certificates && systemctl enable --now crond
    else
        error "Unknown distro"
    fi
}
info "Installing dependencies..."
install_pkgs

if ! command -v docker >/dev/null 2>&1; then
    info "Installing Docker..."
    curl -fsSL https://get.docker.com | bash && systemctl enable --now docker
fi

if [[ ! -f "/root/.acme.sh/acme.sh" ]]; then
    info "Installing acme.sh..."
    curl -fsSL https://get.acme.sh | sh -s email=admin@"$DOMAIN"
fi
~/.acme.sh/acme.sh --set-default-ca --server letsencrypt
systemctl stop nginx 2>/dev/null || true

info "Requesting TLS certificate..."
~/.acme.sh/acme.sh --issue -d "$DOMAIN" --standalone -k ec-256 --force
mkdir -p "$WORK_DIR/cert" "$WORK_DIR/config"
~/.acme.sh/acme.sh --install-cert -d "$DOMAIN" --ecc \
    --fullchain-file "$WORK_DIR/cert/fullchain.cer" \
    --key-file "$WORK_DIR/cert/private.key" \
    --reloadcmd "systemctl reload nginx || true"

cat > "$WORK_DIR/config/config.json" <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [{
    "listen": "127.0.0.1", "port": ${V2RAY_PORT}, "protocol": "vless",
    "settings": { "clients": [{ "id": "${UUID}", "level": 0 }], "decryption": "none" },
    "streamSettings": { "network": "ws", "wsSettings": { "path": "${WS_PATH}" } }
  }],
  "outbounds": [
    { "protocol": "freedom", "tag": "direct" },
    { "protocol": "blackhole", "tag": "block" }
  ],
  "routing": { "rules": [{ "type": "field", "ip": ["geoip:private"], "outboundTag": "block" }] }
}
EOF

cat > "$WORK_DIR/docker-compose.yml" <<EOF
services:
  v2ray:
    image: v2fly/v2fly-core:latest
    container_name: v2ray
    restart: unless-stopped
    network_mode: host
    volumes:
      - ./config/config.json:/etc/v2ray/config.json:ro
    command: run -c /etc/v2ray/config.json
EOF

cat > /etc/nginx/conf.d/v2ray.conf <<EOF
server { listen 80; server_name ${DOMAIN}; return 301 https://\$host\$request_uri; }
server {
    listen 443 ssl http2; server_name ${DOMAIN};
    ssl_certificate $WORK_DIR/cert/fullchain.cer;
    ssl_certificate_key $WORK_DIR/cert/private.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    location / { root /usr/share/nginx/html; index index.html; }
    location ${WS_PATH} {
        if (\$http_upgrade != "websocket") { return 404; }
        proxy_pass http://127.0.0.1:${V2RAY_PORT};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_read_timeout 300s;
    }
}
EOF

mkdir -p /usr/share/nginx/html
echo '<!doctype html><html><head><meta charset="utf-8"><title>Welcome</title></head><body><h1>It works!</h1></body></html>' > /usr/share/nginx/html/index.html

cd "$WORK_DIR" && docker compose up -d
nginx -t && systemctl enable --now nginx && systemctl reload nginx

if command -v ufw >/dev/null 2>&1; then ufw allow 80/tcp; ufw allow 443/tcp; fi
if command -v firewall-cmd >/dev/null 2>&1; then
    firewall-cmd --permanent --add-port=80/tcp; firewall-cmd --permanent --add-port=443/tcp; firewall-cmd --reload
fi

mkdir -p "$WORK_DIR/client"
cat > "$WORK_DIR/client/info.env" <<EOF
DOMAIN=${DOMAIN}
UUID=${UUID}
WS_PATH=${WS_PATH}
PORT=443
NETWORK=ws
SECURITY=tls
EOF

REMARK="vps-$(echo "$DOMAIN" | cut -d. -f1)"
ENCODED_PATH=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$WS_PATH" 2>/dev/null || echo "$WS_PATH")
VLESS_URL="vless://${UUID}@${DOMAIN}:443?encryption=none&security=tls&sni=${DOMAIN}&type=ws&host=${DOMAIN}&path=${ENCODED_PATH}#${REMARK}"
echo "$VLESS_URL" > "$WORK_DIR/client/vless-link.txt"

echo -e "${GREEN}=========================================================${NC}"
echo -e "${GREEN} Done! Client config:${NC}"
echo -e "  Address: ${YELLOW}${DOMAIN}${NC}"
echo -e "  Port:    ${YELLOW}443${NC}"
echo -e "  UUID:    ${YELLOW}${UUID}${NC}"
echo -e "  Network: ${YELLOW}ws${NC}"
echo -e "  Path:    ${YELLOW}${WS_PATH}${NC}"
echo -e "  TLS:     ${YELLOW}tls${NC}"
echo -e "${GREEN} Share link:${NC}"
echo -e "${YELLOW}${VLESS_URL}${NC}"
echo -e "${GREEN}=========================================================${NC}"
