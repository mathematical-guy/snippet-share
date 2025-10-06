#!/usr/bin/env bash
set -euo pipefail

# Dev setup script using uv + ruff + pre-commit
# Usage: chmod +x setup_dev_hooks.sh && ./setup_dev_hooks.sh

info(){ printf "\e[1;34m[INFO]\e[0m %s\n" "$*\n"; }
warn(){ printf "\e[1;33m[WARN]\e[0m %s\n" "$*\n"; }
err(){ printf "\e[1;31m[ERROR]\e[0m %s\n" "$*\n"; exit 1; }

# --- Checks ---
command -v uv >/dev/null 2>&1 || err "'uv' not found. Install via: curl -LsSf https://astral.sh/uv/install.sh | sh"
command -v git >/dev/null 2>&1 || warn "git not found. The script can still continue, but hooks won't install."

PROJECT_ROOT="$(pwd)"
VENV_DIR="${PROJECT_ROOT}/.venv"
PYPROJECT="${PROJECT_ROOT}/pyproject.toml"
PCFG_FILE="${PROJECT_ROOT}/.pre-commit-config.yaml"

info "Project root: $PROJECT_ROOT"

# --- Step 1: Create pyproject.toml if missing ---
if [[ ! -f "$PYPROJECT" ]]; then
    info "Creating minimal pyproject.toml..."
    cat > "$PYPROJECT" <<'TOML'
[project]
name = "dev-setup"
version = "0.1.0"
description = "Local environment setup"
requires-python = ">=3.8"

[tool.uv]
dev-dependencies = []
TOML
else
    info "Found existing pyproject.toml"
fi

# --- Step 2: Create venv if missing ---
if [[ ! -d "$VENV_DIR" ]]; then
    info "Creating virtualenv with uv 🐍..."
    uv venv "$VENV_DIR"
else
    info "Virtualenv already exists."
fi

# --- Step 3: Install dependencies ---
info "Installing uvicorn, ruff, and pre-commit..."
uv add uvicorn ruff pre-commit

# --- Step 4: Ensure git repo ---
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    warn "No git repo found. Initializing..."
    git init
    git add .
    git commit -m "chore: initial commit" || true
fi

# --- Step 5: Create/replace pre-commit config ---
if [[ -f "$PCFG_FILE" ]]; then
    warn "Existing $PCFG_FILE found — removing it."
    rm -f "$PCFG_FILE"
fi

cat > "$PCFG_FILE" <<'YAML'
repos:
  - repo: local
    hooks:
      - id: ruff
        name: ruff (lint + fix)
        entry: .venv/bin/ruff
        language: system
        types: [python]
        args: ["check", "--fix", "."]
YAML

info "Created new .pre-commit-config.yaml"

# --- Step 6: Install and run pre-commit ---
info "Installing pre-commit hooks..."
"$VENV_DIR/bin/pre-commit" install --install-hooks

info "Running pre-commit on all files..."
"$VENV_DIR/bin/pre-commit" run --all-files || true

info "✅ Setup complete!"
echo ""
echo "Activate environment:"
echo "  source .venv/bin/activate"
echo ""
echo "Run manually:"
echo "  uv run pre-commit run --all-files"
echo "  uv run uvicorn main:app --reload"
