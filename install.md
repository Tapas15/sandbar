# Sandbar Installation

Run a self-hosted AI agent computer (Debian 13 + KDE Plasma + Hermes agent) in Docker.

## Prerequisites

- Docker Engine 20.10+ with Compose plugin
- Linux amd64 or arm64 host (Windows: Docker Desktop with WSL2 backend)
- ~11 GB free disk space for the image
- ~4 GB RAM available

## Quick Start

Build and run the Sandbar desktop container:

```bash
# Clone the repository
git clone <repo-url>
cd sandbar

# Build the image locally
docker build -t sandbar-desktop:local desktop/

# Run with your KiloCode API key
docker run -d --name sandbar \
  -p 3000:3000 -p 3001:3001 -p 7681:7681 -p 8080:8080 \
  -v sandbar-config:/config --shm-size=1g \
  -e SANDBAR_TOKEN=your-secret-token \
  -e LLM_API_KEY=your-kilocode-api-key \
  -e LLM_BASE_URL=https://api.kilo.ai/api/gateway \
  -e LLM_MODEL=kilo-auto/free \
  sandbar-desktop:local
```

## Access Points

| URL | Purpose |
|-----|---------|
| `http://localhost:8080` | Sandbar Window — KDE Plasma desktop stream + Hermes agent chat side by side |
| `http://localhost:7681` | Hermes agent chat (standalone terminal via ttyd) |
| `http://localhost:3000` | KDE Plasma desktop stream only |
| `https://localhost:3001` | Desktop stream HTTPS (self-signed cert) |

## Control API

The control API runs on port 8080 and requires a bearer token (`SANDBAR_TOKEN`):

```bash
# Health check
curl -H "Authorization: Bearer your-secret-token" http://localhost:8080/health

# Screenshot
curl -H "Authorization: Bearer your-secret-token" http://localhost:8080/screenshot

# Click at x=811, y=405
curl -X POST -H "Authorization: Bearer your-secret-token" \
  -H "Content-Type: application/json" -d '{"x":811,"y":405,"button":"left"}' \
  http://localhost:8080/click

# Type text
curl -X POST -H "Authorization: Bearer your-secret-token" \
  -H "Content-Type: application/json" -d '{"text":"hello world"}' \
  http://localhost:8080/type

# Run bash command
curl -X POST -H "Authorization: Bearer your-secret-token" \
  -H "Content-Type: application/json" -d '{"command":"whoami","timeout":10}' \
  http://localhost:8080/bash
```

## Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `SANDBAR_TOKEN` | Yes | Bearer token for control API authentication |
| `LLM_API_KEY` | Yes | Your KiloCode API key |
| `LLM_BASE_URL` | No | LLM API base URL (default: `https://api.kilo.ai/api/gateway`) |
| `LLM_MODEL` | No | LLM model name (default: `kilo-auto/free`) |
| `LLM_PROVIDER` | No | Provider name (default: `kilocode`) |

## Persistent Data

The `sandbar-config` Docker volume persists:
- Hermes configuration (`/config/.hermes/`)
- Hermes sessions, logs, and memories
- Cua driver installation
- Sandbar browser profile

To wipe all data: `docker volume rm sandbar-config`

## Architecture

- **Base**: `lscr.io/linuxserver/webtop:debian-kde` (Debian 13 + KDE Plasma + Xvfb + s6)
- **Agent**: Hermes (Nous Research) with KiloCode provider
- **GUI Control**: xdotool + XTest on KWin/X11
- **Desktop Stream**: Selkies viewer on ports 3000/3001
- **Chat**: ttyd terminal on port 7681
- **Control API**: Python HTTP server on port 8080

## Notes

- Hermes automatically reads `LLM_API_KEY`, `LLM_BASE_URL`, and `LLM_MODEL` from container environment and writes them to its config on first launch — no interactive setup needed.
- KDE Plasma (plasmashell + kwin_x11) replaces XFCE. All service scripts check for `plasmashell` readiness before starting.
- Mouse coordinates are absolute screen pixels (screen resolution reported by `/health` or `xdotool getdisplaygeometry`).
