#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/install-hooks.sh -- Opt-in git pre-commit installer so non-Antigravity
# agents (Codex, omp, Claude, pi) hit the exact same omc-gate-stamp verification.
set -eu

FORCE=0
if [ "${1:-}" = "--force" ]; then
  FORCE=1
fi

HOOK=$(git rev-parse --git-path hooks/pre-commit)
STAMP_CMD='$(git rev-parse --git-path omc-gate-stamp)'
mkdir -p "$(dirname "$HOOK")"

if [ -e "$HOOK" ] && [ "$FORCE" -ne 1 ]; then
  echo "install-hooks: $HOOK already exists (re-run with --force to replace)" >&2
  exit 2
fi

cat > "$HOOK" <<'EOF'
#!/bin/sh
set -eu
if ! git diff --cached --name-only | grep -qx 'seed/omc/omc.om'; then
  exit 0
fi
STAMP=$(git rev-parse --git-path omc-gate-stamp)
if [ ! -f "$STAMP" ]; then
  echo "BLOCKED: seed/omc/omc.om is staged without $STAMP." >&2
  echo "Run: sh seed/omc/verify-compiler.sh" >&2
  exit 1
fi
WANT=$(git show :seed/omc/omc.om | (sha256sum 2>/dev/null || shasum -a 256) | awk '{print $1}')
GOT=$(sed -n 's/^omc_om_sha256=//p' "$STAMP" | head -n 1)
if [ "$WANT" != "$GOT" ]; then
  echo "BLOCKED: $STAMP hash mismatch (want=$WANT got=$GOT)." >&2
  echo "Run: sh seed/omc/verify-compiler.sh" >&2
  exit 1
fi
for k in corpus diff enc suites; do
  if ! grep -qx "$k=PASS" "$STAMP"; then
    echo "BLOCKED: $STAMP missing $k=PASS." >&2
    echo "Run: sh seed/omc/verify-compiler.sh" >&2
    exit 1
  fi
done
exit 0
EOF
chmod 755 "$HOOK"
echo "Installed pre-commit compiler stamp hook -> $HOOK"
