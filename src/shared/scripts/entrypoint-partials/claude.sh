# Claude config initialization for the fpm-claude variants.
# Seeds ~/.claude from the image-baked defaults in /opt/claude-defaults on every boot,
# composes the prompt from shared + variant-specific fragments, and layers a
# user-supplied persona on top.

_ships_claude() { [ -d /opt/claude-defaults ]; }

# AI feature toggles. All opt-in and NOT tied to ENV_DEV. Canonical names:
# ENABLE_CLAUDE_THREADS (the claude-threads bridge), ENABLE_AI_NONTECH_MODE,
# ENABLE_AI_SOFTDEV_MODE. The legacy DEV_ENABLE_CLAUDE_* names stay as hidden aliases.
# The Orbit images ship the agent chat instead of claude-threads, so the toggle has nothing to start there.
_ai_threads_enabled() { [ "$IMAGE_ORBIT" != "1" ] && { [ "$ENABLE_CLAUDE_THREADS" = "true" ] || [ "$DEV_ENABLE_CLAUDE_THREADS" = "true" ]; }; }
_ai_nontech_enabled() { [ "$ENABLE_AI_NONTECH_MODE" = "true" ] || [ "$DEV_ENABLE_CLAUDE_NONTECH_MODE" = "true" ]; }
_ai_softdev_enabled() { [ "$ENABLE_AI_SOFTDEV_MODE" = "true" ] || [ "$DEV_ENABLE_CLAUDE_SOFTDEV_MODE" = "true" ]; }

# Append a claude-defaults fragment to the working CLAUDE.md, if it exists.
_claude_append() {
   local f="/opt/claude-defaults/$1"
   [ -f "$f" ] || return 0
   echo "" >> /home/laravel/.claude/CLAUDE.md
   cat "$f" >> /home/laravel/.claude/CLAUDE.md
}

# Remove abandoned Chromium singleton locks from the Playwright MCP's persistent profile.
# The MCP profile lives at ~/.cache/ms-playwright-mcp/mcp-<channel>-<hash>/ (the browser
# BINARIES are the separate ~/.cache/ms-playwright/). A hard container kill leaves a
# SingletonLock symlink (→ "<host>-<pid>") behind; playwright-core's isProfileLocked reads
# that pid and calls process.kill(pid, 0). Because PIDs restart low in a fresh container,
# the old pid is almost always reused by a live process, so the stale lock reads as "in use"
# and the browser refuses to launch. Deleting Singleton* at boot (no browser running yet)
# makes isProfileLocked return false. Glob ms-playwright* to cover both cache dir names and
# any future rename. Only meaningful for the browser-capable variants.
cleanup_playwright_locks() {
   _ships_claude || return 0
   local base removed=0
   for base in "${HOME:-/home/laravel}"/.cache/ms-playwright*; do
      [ -d "$base" ] || continue
      [ -n "$(find "$base" -maxdepth 3 -name 'Singleton*' 2>/dev/null)" ] || continue
      find "$base" -maxdepth 3 -name 'Singleton*' -delete 2>/dev/null || true
      removed=1
   done
   [ "$removed" = "1" ] && log_ok "Cleared abandoned Playwright browser lock(s)"
   return 0
}

# Block until the Playwright MCP HTTP listener answers on 127.0.0.1:9223, so anything
# downstream that opens a Claude session (claude-threads, an interactive `docker exec`
# claude) always finds a live server. Supervisor starts the MCP by priority but doesn't
# wait for readiness — this bridges that gap. 45s covers cold Chromium launch.
wait_for_playwright_mcp() {
   _ships_claude || return 0
   local host=127.0.0.1 port=9223 timeout=45
   log_wait "Waiting for Playwright MCP on ${host}:${port}..."
   while [ $timeout -gt 0 ]; do
      if (exec 3<>/dev/tcp/${host}/${port}) 2>/dev/null; then
         exec 3<&- 3>&-
         log_ok "Playwright MCP ready"
         return 0
      fi
      sleep 1
      timeout=$((timeout - 1))
   done
   log_warn "Playwright MCP did not open port ${port} within 45s — continuing anyway"
   return 0
}

claude_init() {
   _ships_claude || return 0

   mkdir -p /home/laravel/.claude
   # settings.json is user-owned: seed it once from the defaults, afterwards only
   # enforce the keys the container needs (see merge-settings.js). Never a blind
   # overwrite — that would wipe user-added permissions, hooks, plugin toggles etc.
   node /scripts/merge-settings.js
   cp /opt/claude-defaults/CLAUDE.md /home/laravel/.claude/CLAUDE.md
   if [ -f /opt/claude-defaults/AGENTS.md ]; then
      mkdir -p /home/laravel/.codex
      cp /opt/claude-defaults/AGENTS.md /home/laravel/.codex/AGENTS.md
   fi

   if _ai_threads_enabled; then
      _claude_append CLAUDE.threads.md
      _claude_append CLAUDE.threads.coding.md
   fi

   _ai_nontech_enabled && _claude_append CLAUDE.nontech.md
   _ai_softdev_enabled && _claude_append CLAUDE.softdev.md

   # Only the Orbit images serve the agent chat, so only there the agent learns how to connect the app to it.
   if [ "$IMAGE_ORBIT" = "1" ] && [ -d /opt/claude-defaults/skills/agent-chat-integration ]; then
      mkdir -p /home/laravel/.claude/skills
      rm -rf /home/laravel/.claude/skills/agent-chat-integration
      cp -r /opt/claude-defaults/skills/agent-chat-integration /home/laravel/.claude/skills/
   fi

   # Layer a user-supplied persona on top, if one is mounted. Appended LAST so it takes
   # precedence over the shipped defaults — this is how an operator tailors a single
   # image into a purpose-built agent (its role, tone, domain rules, guardrails).
   # Default path is /app/AI_PERSONA.md; override with AI_PERSONA_FILE.
   local persona_file="${AI_PERSONA_FILE:-/app/AI_PERSONA.md}"
   if [ -f "$persona_file" ]; then
      {
         printf '\n# Persona (operator-defined)\n\n'
         cat "$persona_file"
      } >> /home/laravel/.claude/CLAUDE.md
      log_ok "Applied AI persona from ${persona_file}"
   fi

   [ -f /opt/claude-defaults/.claude.json ] && node /scripts/merge-mcp-servers.js

   return 0
}

# Playwright MCP HTTP daemon — registered globally in the image as
# `claude mcp add --transport http playwright http://localhost:9223/mcp`. Runs in every
# image that ships Claude, regardless of ENABLE_CLAUDE_THREADS: an interactive shell can
# open a Claude session at any time and expects the MCP to already be up.
supervisor_add_playwright_mcp() {
   _ships_claude || return 0
   log_step "Adding Playwright MCP server..."
   _supervisor_append "playwright-mcp.conf"
}

# Agent chat — only in the Orbit images (IMAGE_ORBIT=1), opt-in via ENABLE_AGENT_CHAT.
supervisor_add_agent_chat_if_enabled() {
   [ "$IMAGE_ORBIT" = "1" ] || return 0
   [ "$ENABLE_AGENT_CHAT" = "true" ] || return 0
   log_step "Adding agent chat..."
   _supervisor_append "agent-chat.conf"
}
