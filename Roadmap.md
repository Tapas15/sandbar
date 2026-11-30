# Sandbar Roadmap

## Current State (as of 2026-11-30)

- **Repo**: Sandbar desktop container, Windows host/Docker Desktop.
- **Local image/container**: `sandbar-desktop:local`, container `sandbar`.
- **Ports**: `3000` desktop HTTP, `3001` desktop HTTPS, `7681` Hermes chat (ttyd), `8080` Sandbar control API.
- **Desktop stack**: `lscr.io/linuxserver/webtop:debian-kde`, `kde-plasma-desktop`, `kwin-x11`, Selkies stream, ttyd chat, Sandbar control API.
- **LLM/Hermes**: configured for KiloCode/OpenAI-compatible gateway via `LLM_API_KEY`, `LLM_BASE_URL=https://api.kilo.ai/api/gateway`, `LLM_MODEL=kilo-auto/free`.
- **Cursor fix**: Selkies started with `--use-browser-cursors=false --enable-cursors=true` in `desktop/root/etc/s6-overlay/s6-rc.d/svc-selkies/run` so the real server pointer is visible and hover/click coordinates align.

## Existing Control Surfaces

### Sandbar Control API

`desktop/root/usr/local/bin/sandbar-control-api.py` — HTTP API on `:8080`, bearer auth via `SANDBAR_TOKEN`.

**8 endpoints/tools:**

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/health` | Health check |
| GET | `/info` | Control surface/capability info |
| GET | `/screenshot` | Capture desktop screenshot |
| POST | `/click` | Click at coordinates/button |
| POST | `/type` | Type text |
| POST | `/key` | Send key/combo |
| POST | `/scroll` | Scroll action |
| POST | `/bash` | Run shell command with timeout |

### Browser Control Bridge

`desktop/browser-control/bridge.ts` — persistent JSON-lines stdio process for trusted host control daemon/shared-browser mode. Not a public HTTP server.

**~29 operations** (internal bridge ops): `attach`, `detach`, `doctor`, `open`, `tab-open`, `tabs`, `tab-select`, `snapshot`, `click`, `type`, `select`, `key`, `scroll`, `wait`, `screenshot`, `layout`, `console`, `network`, `viewport`, `upload`, `committed-origin`, `credential-type`, `downloads`, `desktop-screenshot`, `desktop-click`, `desktop-type`, `desktop-key`, `desktop-scroll`, `desktop-launch`, `desktop-windows`, `desktop-activate` (`record/replay/motion` return unsupported capability).

Constraints: fixed container-loopback CDP attach, origin/input-scope fences, `qa-layout` restrictions, service-worker blocking/cleanup, request deadlines, no persisted tokens/DOM/screenshots/downloads/diagnostics beyond in-memory lease behavior.

### Hermes Desktop Skill

`desktop/root/etc/sandbar/skills/sandbar-desktop/SKILL.md` — in-container shell guidance for GUI control on `DISPLAY=:1` using `xdotool`, `scrot`, `wmctrl`, and launching GUI apps.

## Can We Add More Tools?

Yes. The control API is a small dependency-free Python HTTP server and can be extended.

### Candidate Control API Additions

- `POST /move` — move pointer without clicking.
- `POST /drag` — drag from/to coordinates.
- `POST /double_click` / `POST /right_click` — explicit click variants.
- `POST /wait_for` — wait for screen/window/text/timeout condition.
- `GET /windows` / `POST /window_focus` — window enumeration/focus via `wmctrl`/xdotool.
- `POST /app_launch` — allowlisted GUI app launch.
- `GET/POST /clipboard` — controlled clipboard read/write.
- `POST /scroll_at` — scroll at specific coordinates/target.
- `GET /recording` / artifact endpoints — controlled session evidence capture.

Implementation rules:
- Register handler in `do_GET/do_POST`, add capability, validate inputs strictly.
- Use fixed argv/subprocess calls; never pass untrusted input to a shell.
- Keep `SANDBAR_TOKEN` required for all control endpoints.
- Return structured JSON errors and audit-relevant metadata.

## Target System: Chat + Human-in-the-Loop Browser/Desktop Control

Goal: build a chart/interface where the agent can browse/control automatically, but hands control to a human when needed.

### Architecture

1. **Agent/UI layer**
   - Extend `desktop/root/usr/local/share/sandbar-ui/index.html` or build a dedicated frontend.
   - Show chat, live desktop, action timeline, screenshots/artifacts, and current control state.

2. **Control plane**
   - Agent executes allowed actions through Sandbar Control API and/or browser-control bridge.
   - Every action is policy-checked, logged, and correlated to a chat/task step.

3. **Human-in-the-loop (HITL) state machine**
   - States: `agent_auto`, `approval_required`, `human_control`, `agent_paused`, `resume_pending`.
   - Sensitive actions create approval requests with context: intent, target, screenshot, risk, proposed command/action.
   - UI actions: Approve / Deny / Edit / Take Control / Return Control.

4. **Automatic handoff triggers**
   - Captcha, MFA/login challenges, payment/checkout, destructive/irreversible actions.
   - Low-confidence element targeting, repeated failures, unexpected navigation/origin.
   - User-requested takeover or policy-denied autonomous action.

5. **Resume flow**
   - Human completes required step in live desktop.
   - Agent receives structured handoff summary and resumes from confirmed state.
   - Record before/after evidence for auditability.

## Security & Safety Requirements

- Keep `SANDBAR_TOKEN` mandatory; no unauthenticated control endpoints.
- Do not expose raw control API publicly; use localhost/tailnet/reverse proxy with auth.
- Preserve browser-control bridge trust boundaries: trusted host daemon, origin fences, input-scope checks, service-worker protections.
- Add action allowlists/denylists, rate limits, timeouts, and output caps for new tools.
- Log all control actions with timestamp, actor (agent/human), inputs, result, and artifacts.
- Require explicit approval for destructive shell/UI actions and sensitive browser flows.

## Milestones

- [ ] **M1: Tooling baseline** — document current 8 API tools + bridge ops; add capability discovery/version endpoint.
- [ ] **M2: Control API expansion** — add safe desktop primitives (`move`, `drag`, `wait_for`, `windows`, `clipboard`) with tests.
- [ ] **M3: HITL approvals** — approval queue, UI prompts, audit log, policy engine for sensitive actions.
- [ ] **M4: Browser automation path** — integrate browser-control bridge flows for structured web tasks; define desktop fallback.
- [ ] **M5: Handoff UX** — seamless agent pause/human takeover/resume with state summaries and evidence.
- [ ] **M6: Hardening** — authz, audit retention, redaction, rate limits, e2e tests, deployment docs.
