#!/usr/bin/env bash
# Local stdio launcher for the Komodo MCP Server.
# Loads non-empty values from .env next to this script, then runs the server.
# Real environment variables still win if you set them explicitly.
set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f .env ]]; then
  echo "Missing .env — copy config/example.config.env or create .env" >&2
  exit 1
fi

while IFS= read -r line || [[ -n "$line" ]]; do
  line="${line%$'\r'}"
  [[ "$line" =~ ^[[:space:]]*# ]] && continue
  [[ "$line" =~ ^[[:space:]]*$ ]] && continue

  key="${line%%=*}"
  value="${line#*=}"
  key="${key#"${key%%[![:space:]]*}"}"
  key="${key%"${key##*[![:space:]]}"}"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  value="${value%\"}"; value="${value#\"}"
  value="${value%\'}"; value="${value#\'}"

  [[ -z "$key" || -z "$value" ]] && continue
  export "$key=$value"
done < .env

# OpenCode spawns MCP servers without the interactive shell's PATH, so a
# mise-installed node is not on PATH. Prefer PATH, then mise, then an install.
node_bin="$(command -v node 2>/dev/null || true)"
if [[ -z "$node_bin" && -x "$HOME/.local/bin/mise" ]]; then
  node_bin="$("$HOME/.local/bin/mise" which node 2>/dev/null || true)"
fi
if [[ -z "$node_bin" || ! -x "$node_bin" ]]; then
  node_bin=""
  for candidate in "$HOME/.local/share/mise/installs/node"/*/bin/node; do
    [[ -x "$candidate" ]] && node_bin="$candidate"
  done
fi
if [[ -z "$node_bin" ]]; then
  echo "no node found — install Node >= 22 (e.g. mise use -g node@26)" >&2
  exit 127
fi

node_major="$("$node_bin" -p 'process.versions.node.split(".")[0]' 2>/dev/null || true)"
if [[ ! "$node_major" =~ ^[0-9]+$ ]] || (( node_major < 22 )); then
  echo "node >= 22 required, got $("$node_bin" -v 2>/dev/null || echo unknown) at $node_bin" >&2
  exit 1
fi

exec "$node_bin" build/index.js
