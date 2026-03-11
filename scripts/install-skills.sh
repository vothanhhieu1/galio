#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────────────────────
# install-skills.sh — install Claude Code skills from this repo to ~/.claude/skills/
#
# Usage:
#   ./scripts/install-skills.sh              # install all (skip if exists)
#   ./scripts/install-skills.sh --force      # overwrite existing
#   ./scripts/install-skills.sh setup-cicd   # install one skill by name
# ──────────────────────────────────────────────────────────────────────────────
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_SKILLS_DIR="$(dirname "$SCRIPT_DIR")/.claude/skills"
DEST_DIR="${HOME}/.claude/skills"
FORCE=false
TARGET=""

# ── Parse arguments ──────────────────────────────────────────────────────────
for arg in "$@"; do
  case "$arg" in
    --force|-f) FORCE=true ;;
    --help|-h)
      echo "Usage: $0 [--force] [skill-name]"
      echo ""
      echo "  --force      Overwrite existing skills"
      echo "  skill-name   Install only this skill (default: all)"
      exit 0
      ;;
    *) TARGET="$arg" ;;
  esac
done

# ── Validate source ──────────────────────────────────────────────────────────
if [ ! -d "$REPO_SKILLS_DIR" ]; then
  echo "❌  No skills found at $REPO_SKILLS_DIR"
  exit 1
fi

mkdir -p "$DEST_DIR"

# ── Install ──────────────────────────────────────────────────────────────────
installed=0
skipped=0

for skill_dir in "$REPO_SKILLS_DIR"/*/; do
  skill_name="$(basename "$skill_dir")"

  # Filter to specific skill if requested
  if [ -n "$TARGET" ] && [ "$skill_name" != "$TARGET" ]; then
    continue
  fi

  # Validate skill has SKILL.md
  if [ ! -f "${skill_dir}SKILL.md" ]; then
    echo "⚠️  Skipping $skill_name — no SKILL.md found"
    continue
  fi

  dest="${DEST_DIR}/${skill_name}"

  if [ -d "$dest" ] && [ "$FORCE" = false ]; then
    echo "⏭️  Skipping  /${skill_name}  (already installed — use --force to overwrite)"
    skipped=$((skipped + 1))
    continue
  fi

  rm -rf "$dest"
  cp -r "$skill_dir" "$dest"
  echo "✅  Installed  /${skill_name}  →  ${dest}"
  installed=$((installed + 1))
done

# ── Summary ──────────────────────────────────────────────────────────────────
echo ""
if [ $installed -eq 0 ] && [ $skipped -eq 0 ]; then
  echo "No skills found$([ -n "$TARGET" ] && echo " matching '$TARGET'" || true)."
  exit 1
fi

echo "$installed skill(s) installed, $skipped skipped."
echo ""
echo "Restart Claude Code or open a new session to use the skills."
echo "Available skills:"
for skill_dir in "$DEST_DIR"/*/; do
  [ -f "${skill_dir}SKILL.md" ] && echo "  /$(basename "$skill_dir")"
done
