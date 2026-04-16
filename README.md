# v2ray -- VPS VPN Toolkit (VLESS+WS+TLS)

> Two deployment options. **Option A (self-hosted VPS)** is recommended.

- **Option A: VPS self-hosted (recommended)** -- VLESS + WebSocket + TLS + Cloudflare CDN
- **Option B: Heroku (legacy, no longer free)**

## Prerequisites

| Item | Notes |
| ---- | ----- |
| **VPS** | Any overseas KVM VPS, 1C/512M is enough, Debian 11+/Ubuntu 22+ |
| **Domain** | Point A record to VPS |
| **Cloudflare (optional)** | CDN hides real IP, improves China connectivity |
| **Client** | Windows: v2rayN, Android: v2rayNG, iOS: Shadowrocket |

## Quick Start

1. Point domain A record to VPS IP (Cloudflare proxy OFF first)
2. SSH to VPS and run:

git clone https://github.com/wind001121/v2ray.git
cd v2ray/vps
sudo bash install.sh vpn.example.com

3. After cert is issued, turn Cloudflare proxy ON, SSL mode = Full

## Ops Commands

cd /opt/v2ray-vpn
docker compose ps
docker compose restart
docker compose pull && docker compose up -d
