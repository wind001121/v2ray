{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "tag": "socks-in", "port": 10808, "listen": "127.0.0.1",
      "protocol": "socks",
      "settings": { "udp": true, "auth": "noauth" },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls"] }
    },
    {
      "tag": "http-in", "port": 10809, "listen": "127.0.0.1",
      "protocol": "http"
    }
  ],
  "outbounds": [
    {
      "tag": "proxy", "protocol": "vless",
      "settings": {
        "vnext": [{
          "address": "__DOMAIN__", "port": 443,
          "users": [{ "id": "__UUID__", "encryption": "none", "level": 0 }]
        }]
      },
      "streamSettings": {
        "network": "ws", "security": "tls",
        "tlsSettings": { "serverName": "__DOMAIN__", "allowInsecure": false },
        "wsSettings": { "path": "__WS_PATH__", "headers": { "Host": "__DOMAIN__" } }
      }
    },
    { "tag": "direct", "protocol": "freedom" },
    { "tag": "block", "protocol": "blackhole" }
  ],
  "routing": {
    "domainStrategy": "IPIfNonMatch",
    "rules": [
      { "type": "field", "ip": ["geoip:private", "geoip:cn"], "outboundTag": "direct" },
      { "type": "field", "domain": ["geosite:cn"], "outboundTag": "direct" },
      { "type": "field", "domain": ["geosite:category-ads-all"], "outboundTag": "block" }
    ]
  }
}
