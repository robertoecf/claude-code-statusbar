#!/usr/bin/env bash
# One-shot installer for claude-code-statusbar.
# Copies statusline-command.sh to ~/.claude/ and merges the statusLine entry into settings.json.

set -euo pipefail

CLAUDE_DIR="${HOME}/.claude"
SCRIPT_DEST="${CLAUDE_DIR}/statusline-command.sh"
SETTINGS="${CLAUDE_DIR}/settings.json"

# Resolve symlinks (npm bin is symlinked into node_modules/.bin)
_src="${BASH_SOURCE[0]}"
while [ -h "${_src}" ]; do
  _dir="$(cd -P "$(dirname "${_src}")" && pwd)"
  _src="$(readlink "${_src}")"
  [[ "${_src}" != /* ]] && _src="${_dir}/${_src}"
done
SOURCE_DIR="$(cd -P "$(dirname "${_src}")" && pwd)"

command -v jq >/dev/null 2>&1 || { echo "error: jq is required (brew install jq)" >&2; exit 1; }

mkdir -p "${CLAUDE_DIR}"
cp "${SOURCE_DIR}/statusline-command.sh" "${SCRIPT_DEST}"
chmod +x "${SCRIPT_DEST}"
echo "installed: ${SCRIPT_DEST}"

# Merge statusLine entry into settings.json without clobbering other keys.
statusline_json='{"type":"command","command":"bash ~/.claude/statusline-command.sh"}'
if [ -f "${SETTINGS}" ]; then
  tmp=$(mktemp)
  jq --argjson sl "${statusline_json}" '.statusLine = $sl' "${SETTINGS}" > "${tmp}"
  mv "${tmp}" "${SETTINGS}"
  echo "updated: ${SETTINGS}"
else
  printf '{\n  "statusLine": %s\n}\n' "${statusline_json}" > "${SETTINGS}"
  echo "created: ${SETTINGS}"
fi

echo
echo "done. restart Claude Code to see the new statusbar."
