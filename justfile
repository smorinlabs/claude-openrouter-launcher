set positional-arguments := true

default_prefix := env_var("HOME") / ".local/bin"
default_completion_prefix := env_var("HOME") / ".zfunc"

# list recipes
default:
    @just --list

# verify required tools (claude, curl, jq)
check:
    @make check

# shellcheck all scripts
lint:
    shellcheck bin/claude-openrouter setup.sh lib/common.sh lib/presets.sh lib/check-openrouter.sh tests/smoke.sh .githooks/pre-commit

# run no-cost smoke tests
test:
    ./tests/smoke.sh

# run the full local verification suite
all: lint test

# lint GitHub Actions workflows
check-workflows:
    @command -v actionlint >/dev/null 2>&1 || { echo "missing required tool: actionlint (brew install actionlint)" >&2; exit 1; }
    actionlint

# run local CI parity checks (override via LOCAL_CI_OS_OVERRIDE=Linux|Darwin; pass --dry-run to preview)
[positional-arguments]
ci-local *args:
    #!/usr/bin/env bash
    set -euo pipefail
    dry_run=0
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            *) echo "Unknown option for ci-local: $arg (supported: --dry-run)" >&2; exit 2 ;;
        esac
    done
    raw_os="${LOCAL_CI_OS_OVERRIDE:-$(uname -s)}"
    case "$raw_os" in
        Darwin|darwin|macOS|macos) target_os="macos" ;;
        Linux|linux)               target_os="linux" ;;
        *) echo "Unsupported OS for ci-local: ${raw_os}" >&2; exit 1 ;;
    esac
    echo "[ci-local] target_os=${target_os} (portable suite)"
    if [ "$dry_run" -eq 1 ]; then
        echo "[ci-local] dry-run:"
        echo "  - make check DEPS=\"curl jq shellcheck just actionlint\""
        echo "  - just check-workflows"
        echo "  - just all"
        exit 0
    fi
    make check DEPS="curl jq shellcheck just actionlint"
    just check-workflows
    just all

# one-time: create your OpenRouter cc-fusion preset (pass --key/--key-file as needed)
setup *args:
    ./setup.sh "$@"

# run Claude Code with a mode (default: extreme). e.g. `just run main -p "hi"`
run mode="extreme" *args:
    mode="$1"; shift; bin/claude-openrouter --mode "$mode" "$@"

# list available modes
modes:
    bin/claude-openrouter modes

# health checks (deps, key, credits, preset). pass --key-file as needed.
doctor *args:
    bin/claude-openrouter doctor "$@"

# symlink the launcher onto PATH + the zsh completion onto fpath
install prefix=default_prefix completion_prefix=default_completion_prefix:
    mkdir -p "{{ prefix }}" "{{ completion_prefix }}"
    ln -sf "$(pwd)/bin/claude-openrouter" "{{ prefix }}/claude-openrouter"
    @echo "linked {{ prefix }}/claude-openrouter"
    ln -sf "$(pwd)/completions/_claude-openrouter" "{{ completion_prefix }}/_claude-openrouter"
    @echo "linked {{ completion_prefix }}/_claude-openrouter (zsh completion)"
    @echo 'note: for completion, ensure .zshrc has:  fpath=({{ completion_prefix }} $fpath)  before compinit'

# enable the gitleaks pre-commit hook for this repo
hooks:
    git config core.hooksPath .githooks
    @echo "enabled .githooks (pre-commit runs gitleaks on staged changes)"
