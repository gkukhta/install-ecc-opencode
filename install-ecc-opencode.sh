#!/usr/bin/env bash
set -Eeuo pipefail

# Install ECC into OpenCode without replacing the user's provider/model catalog.
# Optional model routing is configured explicitly with --coder/--planner/--reviewer.

ECC_PACKAGE="${ECC_PACKAGE:-ecc-universal}"
OPENCODE_HOME="${OPENCODE_HOME:-$HOME/.opencode}"
OPENCODE_CONFIG="${OPENCODE_CONFIG:-$HOME/.config/opencode/opencode.jsonc}"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/backup-opencode-ecc}"
DO_SMOKE_TEST=0
CODER_MODEL=""
PLANNER_MODEL=""
REVIEWER_MODEL=""
SECURITY_MODEL=""

usage() {
  cat <<'EOF'
Usage:
  install-ecc-opencode.sh [options]

Options:
  --coder MODEL       Model for the primary build/coder agent
  --planner MODEL     Model for planner and architect agents
  --reviewer MODEL    Model for code-reviewer agent
  --security MODEL    Model for security-reviewer agent
  --smoke-test        Send a short test request through OpenCode/OpenCodex
  --help              Show this help

Examples:
  ./install-ecc-opencode.sh

  ./install-ecc-opencode.sh \
    --coder opencodex/nvidia/z-ai-glm-5.2 \
    --planner opencodex/gpt-5.6-sol#high \
    --reviewer opencodex/cursor/grok-4.6#high \
    --security opencodex/cursor/grok-4.6#high \
    --smoke-test

Environment overrides:
  ECC_PACKAGE, OPENCODE_HOME, OPENCODE_CONFIG, BACKUP_ROOT
EOF
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

need_command() {
  command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

while (($#)); do
  case "$1" in
    --coder)
      (($# >= 2)) || die "--coder requires a model"
      CODER_MODEL="$2"
      shift 2
      ;;
    --planner)
      (($# >= 2)) || die "--planner requires a model"
      PLANNER_MODEL="$2"
      shift 2
      ;;
    --reviewer)
      (($# >= 2)) || die "--reviewer requires a model"
      REVIEWER_MODEL="$2"
      shift 2
      ;;
    --security)
      (($# >= 2)) || die "--security requires a model"
      SECURITY_MODEL="$2"
      shift 2
      ;;
    --smoke-test)
      DO_SMOKE_TEST=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      die "Unknown option: $1"
      ;;
  esac
done

need_command node
need_command npm
need_command jq

OPENCODE_BIN=""
if command -v opencode >/dev/null 2>&1; then
  OPENCODE_BIN="$(command -v opencode)"
elif [[ -x "$OPENCODE_HOME/bin/opencode" ]]; then
  OPENCODE_BIN="$OPENCODE_HOME/bin/opencode"
fi

mkdir -p "$OPENCODE_HOME" "$(dirname "$OPENCODE_CONFIG")" "$BACKUP_ROOT"

timestamp="$(date +%Y%m%d-%H%M%S)"
backup_dir="$BACKUP_ROOT/$timestamp"
mkdir -p "$backup_dir"

if [[ -f "$OPENCODE_CONFIG" ]]; then
  cp -p "$OPENCODE_CONFIG" "$backup_dir/opencode.jsonc"
fi
if [[ -f "$OPENCODE_HOME/opencode.json" ]]; then
  cp -p "$OPENCODE_HOME/opencode.json" "$backup_dir/ecc-opencode.json"
fi

printf '%s\n' "Backup: $backup_dir"

printf '%s\n' "Installing $ECC_PACKAGE ..."
(
  cd "$OPENCODE_HOME"
  npm install "$ECC_PACKAGE" --no-save --no-package-lock --no-audit --no-fund
)

ECC_ROOT="$OPENCODE_HOME/node_modules/${ECC_PACKAGE##*/}"
[[ -f "$ECC_ROOT/package.json" ]] || die "ECC package was not installed: $ECC_ROOT"
[[ -f "$ECC_ROOT/scripts/install-apply.js" ]] || die "ECC installer is missing from $ECC_ROOT"
[[ -f "$ECC_ROOT/.opencode/dist/index.js" ]] || die "ECC compiled plugin is missing"

printf '%s\n' "Applying ECC full OpenCode profile ..."
(
  cd "$ECC_ROOT"
  node scripts/install-apply.js --target opencode --profile full
)

# ECC's home installer copies TypeScript sources. OpenCode imports the adjacent
# .js files, so copy the package's compiled payload into the same home folders.
printf '%s\n' "Installing compiled ECC plugin modules ..."
mkdir -p "$OPENCODE_HOME/tools" "$OPENCODE_HOME/plugins" "$OPENCODE_HOME/plugins/lib"
cp "$ECC_ROOT/.opencode/dist/tools/"*.js "$OPENCODE_HOME/tools/"
cp "$ECC_ROOT/.opencode/dist/plugins/"*.js "$OPENCODE_HOME/plugins/"
cp "$ECC_ROOT/.opencode/dist/plugins/lib/"*.js "$OPENCODE_HOME/plugins/lib/"

[[ -f "$OPENCODE_HOME/tools/run-tests.js" ]] || die "Compiled ECC tool run-tests.js is missing"
[[ -f "$OPENCODE_HOME/plugins/ecc-hooks.js" ]] || die "Compiled ECC plugin ecc-hooks.js is missing"

printf '%s\n' "Adding ecc-universal to OpenCode config ..."
node - "$OPENCODE_CONFIG" <<'NODE'
const fs = require('fs')
const file = process.argv[2]
const original = fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '{\n}\n'

// Preserve JSONC comments and formatting as much as possible. This only edits
// the top-level plugin array; all provider/model entries remain untouched.
const withoutComments = original
  .replace(/\/\*[\s\S]*?\*\//g, '')
  .replace(/^\s*\/\/.*$/gm, '')
  .replace(/,\s*([}\]])/g, '$1')
let config
try {
  config = JSON.parse(withoutComments)
} catch (error) {
  console.error(`Cannot parse ${file} as JSONC: ${error.message}`)
  process.exit(2)
}

if (!Array.isArray(config.plugin)) config.plugin = []
if (!config.plugin.includes('ecc-universal')) config.plugin.unshift('ecc-universal')

const newline = original.endsWith('\n') ? '\n' : ''
fs.writeFileSync(file, JSON.stringify(config, null, 2) + newline)
NODE

if [[ -n "$CODER_MODEL$PLANNER_MODEL$REVIEWER_MODEL$SECURITY_MODEL" ]]; then
  [[ -f "$OPENCODE_HOME/opencode.json" ]] || die "ECC config not found: $OPENCODE_HOME/opencode.json"
  printf '%s\n' "Applying explicit ECC model routing ..."
  node - "$OPENCODE_HOME/opencode.json" "$CODER_MODEL" "$PLANNER_MODEL" "$REVIEWER_MODEL" "$SECURITY_MODEL" <<'NODE'
const fs = require('fs')
const [file, coder, planner, reviewer, security] = process.argv.slice(2)
const config = JSON.parse(fs.readFileSync(file, 'utf8'))
config.agent ||= {}

if (coder) {
  config.model = coder
  config.agent.build ||= {}
  config.agent.build.model = coder
}
if (planner) {
  config.small_model = planner
  for (const name of ['planner', 'architect']) {
    config.agent[name] ||= {}
    config.agent[name].model = planner
  }
}
if (reviewer) {
  config.agent['code-reviewer'] ||= {}
  config.agent['code-reviewer'].model = reviewer
}
if (security) {
  config.agent['security-reviewer'] ||= {}
  config.agent['security-reviewer'].model = security
}

fs.writeFileSync(file, JSON.stringify(config, null, 2) + '\n')
NODE
fi

printf '%s\n' "Validating ECC module imports ..."
node -e "import('$OPENCODE_HOME/tools/index.js').then(()=>console.log('tools: OK'))"
node -e "import('$OPENCODE_HOME/plugins/index.js').then(()=>console.log('plugins: OK'))"

if [[ -n "$OPENCODE_BIN" ]]; then
  printf '%s\n' "OpenCode: $($OPENCODE_BIN --version)"
  "$OPENCODE_BIN" debug config >/tmp/opencode-ecc-resolved-config.json
  jq -e '.plugin | index("ecc-universal") != null' /tmp/opencode-ecc-resolved-config.json >/dev/null \
    || die "OpenCode resolved config does not contain ecc-universal"
  jq '{model, small_model, default_agent, providerKeys:(.provider|keys), agentCount:(.agent|length), commandCount:(.command|length)}' \
    /tmp/opencode-ecc-resolved-config.json
else
  printf '%s\n' "OpenCode binary not found; skipped resolved-config check"
fi

if ((DO_SMOKE_TEST)); then
  [[ -n "$OPENCODE_BIN" ]] || die "--smoke-test requires the OpenCode binary"
  smoke_model="${PLANNER_MODEL:-${CODER_MODEL:-}}"
  [[ -n "$smoke_model" ]] || die "--smoke-test requires --coder or --planner"
  printf '%s\n' "Running smoke test ..."
  "$OPENCODE_BIN" run -m "$smoke_model" 'Reply with exactly: ECC_OK'
fi

printf '\n%s\n' "ECC installation completed successfully."
printf '%s\n' "If Fish cannot find opencode: fish_add_path ~/.opencode/bin"
printf '%s\n' "Backup: $backup_dir"
