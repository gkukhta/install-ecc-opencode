# Install ECC in OpenCode

This script installs [ECC (Everything Claude Code)](https://github.com/affaan-m/ECC) into OpenCode and verifies that the installation works with an OpenAI-compatible provider such as OpenCodex.

[Русская версия README](README-ru.md)

## What the script does

- Creates a timestamped backup of the existing OpenCode configuration.
- Installs the `ecc-universal` npm package.
- Applies ECC's full OpenCode profile.
- Installs the compiled JavaScript plugin and tool modules required by OpenCode GUI.
- Adds `ecc-universal` to the global OpenCode configuration without replacing the provider or model catalog.
- Optionally configures models for the coder, planner, reviewer, and security reviewer agents.
- Validates the resolved OpenCode configuration and ECC module imports.
- Optionally runs a short OpenCode → provider smoke test.

## Requirements

- Linux or macOS
- Bash
- Node.js and npm
- `jq`
- OpenCode installed and configured
- An OpenAI-compatible provider configured in OpenCode if you want to run the smoke test

The script can find OpenCode at either `opencode` in `PATH` or `~/.opencode/bin/opencode`.

## Install

Run:

```bash
bash ./install-ecc-opencode.sh
```

The script preserves the existing provider/model catalog and creates a new backup before each run.

## Configure agent models

Pass model references explicitly when you want ECC agents to use specific models:

```bash
bash ./install-ecc-opencode.sh \
  --coder opencodex/nvidia/z-ai-glm-5.2 \
  --planner opencodex/gpt-5.6-sol#high \
  --reviewer opencodex/cursor/grok-4.6#high \
  --security opencodex/cursor/grok-4.6#high
```

| Option | ECC agent(s) |
| --- | --- |
| `--coder MODEL` | `build` and the default model |
| `--planner MODEL` | `planner`, `architect`, and the small model |
| `--reviewer MODEL` | `code-reviewer` |
| `--security MODEL` | `security-reviewer` |

Model references use OpenCode's `provider/model#variant` format. The variant is optional and must be supported by the selected model.

Use the IDs shown by OpenCode:

```bash
opencode models opencodex
```

If `opencode` is not in `PATH`, use `~/.opencode/bin/opencode models opencodex`.

## Smoke test

Add `--smoke-test` together with `--coder` or `--planner`:

```bash
bash ./install-ecc-opencode.sh \
  --planner opencodex/gpt-5.6-sol#high \
  --smoke-test
```

## After installation

Restart OpenCode GUI, then try:

```text
/plan
/orchestrate
/code-review
/security
```

`/plan` normally needs a concrete task, project path, desired behavior, and acceptance criteria.

## Backups and locations

By default, the script uses:

- OpenCode config: `~/.config/opencode/opencode.jsonc`
- ECC/OpenCode home: `~/.opencode`
- Backups: `~/backup-opencode-ecc/<timestamp>/`

Override these locations with environment variables:

```bash
OPENCODE_HOME=/custom/path \
OPENCODE_CONFIG=/custom/path/opencode.jsonc \
BACKUP_ROOT=/custom/backups \
bash ./install-ecc-opencode.sh
```

## Troubleshooting

### `opencode: command not found`

For Fish:

```fish
fish_add_path ~/.opencode/bin
```

For Bash or Zsh:

```bash
export PATH="$HOME/.opencode/bin:$PATH"
```

### GUI shows `Unexpected server error`

Inspect the log:

```bash
tail -n 200 ~/.local/share/opencode/log/opencode.log
```

The script installs ECC's compiled `.js` modules because the GUI loads the full tool registry. Missing modules can cause errors such as:

```text
ERR_MODULE_NOT_FOUND: Cannot find module .../.opencode/tools/run-tests.js
```

Run the installer again; it creates a fresh backup before applying changes.

## License

This installer is provided as-is. ECC remains under its own license; see the [ECC repository](https://github.com/affaan-m/ECC) for project details.
