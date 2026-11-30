#!/usr/bin/env bash
# Per-browser-terminal launcher. ttyd invokes this as abc (spike finding 7).
set -u

export HOME=/config
export USER=abc
export DISPLAY=:1
export PATH=/config/.local/bin:$PATH

# A bring-your-own-agent session must not touch Hermes or its session setup.
if [ "${SANDBAR_AGENT:-hermes}" = "none" ]; then
  cat <<'EOF'
Sandbar (no built-in agent). Drive this computer via the control API on :8080 or install your own agent. The desktop is next door.
EOF
  exec bash
fi

# Hermes must share KDE Plasma's session D-Bus, not a root or newly-created bus.
plasma_pid="$(pgrep -u abc -o plasmashell || true)"
if [ -z "$plasma_pid" ] || [ ! -r "/proc/$plasma_pid/environ" ]; then
  echo "Sandbar desktop session is not ready; reconnect in a moment."
  exec bash
fi

DBUS_SESSION_BUS_ADDRESS="$(tr '\0' '\n' < "/proc/$plasma_pid/environ" \
  | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p' | head -n 1)"
if [ -z "$DBUS_SESSION_BUS_ADDRESS" ]; then
  echo "Sandbar could not find the Plasma session bus; reconnect in a moment."
  exec bash
fi
export DBUS_SESSION_BUS_ADDRESS

# Map LLM_* runtime env vars into Hermes config so Hermes connects to KiloCode
# without interactive setup on fresh installs.
mkdir -p /config/.hermes
if [ -n "${LLM_API_KEY:-}" ]; then
  provider="${LLM_PROVIDER:-kilocode}"
  model="${LLM_MODEL:-kilo-auto/free}"
  base_url="${LLM_BASE_URL:-https://api.kilo.ai/api/gateway}"
  # Write API key to Hermes .env
  printf '%s=%s\n' "${provider^^}_API_KEY" "$LLM_API_KEY" > /config/.hermes/.env
  # Write provider/model/base_url to Hermes config.yaml
  cat > /config/.hermes/config.yaml <<CFG
provider: "${provider}"
default: "${model}"
base_url: "${base_url}"
CFG
  chown abc:abc /config/.hermes/.env /config/.hermes/config.yaml
  chmod 600 /config/.hermes/.env
fi

provider_is_configured() {
  # A template config.yaml is not evidence of setup (spike finding 8).
  [ -s /config/.hermes/auth.json ] && return 0
  [ -f /config/.hermes/.env ] \
    && grep -Eq '^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*_API_KEY=..*' /config/.hermes/.env \
    && return 0
  # Passing a provider key at container runtime also intentionally skips onboarding.
  printenv | grep -Eq '^[A-Za-z_][A-Za-z0-9_]*_API_KEY=.' && return 0
  return 1
}

if ! provider_is_configured; then
  cat <<'EOF'
Welcome to Sandbar — let's connect your agent.
Hermes will guide you through choosing a provider.
Your setup is saved in this container's persistent config.
EOF
  if ! hermes setup; then
    echo "Hermes setup did not complete. Fix it here, then run: hermes setup"
    exec bash
  fi
fi

# Always leave a usable shell: a deliberate (clean) Hermes exit is the moment to do setup work.
if ! hermes; then
  echo "Hermes exited with an error. You can retry with: hermes"
fi
exec bash
