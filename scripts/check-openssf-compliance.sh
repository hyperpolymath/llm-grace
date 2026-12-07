#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# check-openssf-compliance.sh — the OpenSSF Best Practices file gate, as a script
# so tests/workflows/openssf_compliance_test.sh can plant positives and negatives
# (the same split check-no-placeholders.sh and check-no-a2ml.sh use). The
# workflow .github/workflows/ossf-best-practices.yml only calls this.
#
# Requires: SECURITY, LICENSE, CONTRIBUTING, README, CHANGELOG (.md or .adoc),
# and the repo deed <repo>_chora.deed at the root with an (identity) and a
# (status) clause. The retired .a2ml descriptiles are neither required nor read:
# a repo holding only .a2ml files fails here. Placeholder tokens are checked by
# scripts/check-no-placeholders.sh over the whole tree (deed and docs included).
#
# Usage: check-openssf-compliance.sh [REPO_ROOT]
# Exit: 0 pass; 1 one or more checks failed (all are reported); 2 bad path.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${1:-.}"
[ -d "$ROOT" ] || { echo "ERROR: repository path does not exist: $ROOT" >&2; exit 2; }
cd "$ROOT" || exit 2

rc=0
fail() { echo "::error::$1"; rc=1; }
first_file() { for f in "$@"; do [ -f "$f" ] && { printf '%s' "$f"; return 0; }; done; return 1; }

# SECURITY — present and substantive.
if SEC=$(first_file .github/SECURITY.md .github/SECURITY.adoc SECURITY.md SECURITY.adoc); then
  LINES=$(wc -l < "$SEC")
  if [ "$LINES" -lt 10 ]; then
    fail "$SEC has only $LINES lines — must have >10 lines of substantive content"
  else
    echo "SECURITY file: OK ($SEC, $LINES lines)"
  fi
else
  fail "SECURITY.md (or SECURITY.adoc) is required for OpenSSF Best Practices"
fi

# LICENSE — a root licence file, or a REUSE LICENSES/ directory holding a
# non-empty <SPDX-ID>.<ext> text (dotfiles and READMEs do not count).
if LIC=$(first_file LICENSE LICENSE.txt LICENSE.md LICENSE.adoc); then
  echo "LICENSE: OK ($LIC)"
elif [ -n "$(find LICENSES -maxdepth 1 -type f -size +0c -name '*.*' ! -name '.*' ! -iname 'README*' 2>/dev/null | head -n 1)" ]; then
  echo "LICENSE: OK (REUSE LICENSES/)"
else
  fail "LICENSE file is required for OpenSSF Best Practices"
fi

if f=$(first_file CONTRIBUTING.md CONTRIBUTING.adoc .github/CONTRIBUTING.md .github/CONTRIBUTING.adoc); then
  echo "CONTRIBUTING: OK ($f)"
else
  fail "CONTRIBUTING file is required for OpenSSF Best Practices"
fi

if f=$(first_file README.md README.adoc README.rst README.txt README); then
  echo "README: OK ($f)"
else
  fail "README file is required for OpenSSF Best Practices"
fi

if f=$(first_file CHANGELOG.md CHANGELOG.adoc CHANGES.md); then
  echo "CHANGELOG: OK ($f)"
else
  fail "CHANGELOG (CHANGELOG.md or CHANGELOG.adoc) is required for OpenSSF Best Practices"
fi

# The repo deed: identity and status. Project state is the (status …) clause of
# <repo>_chora.deed (rsr-template-repo#209); .a2ml is retired and never required.
if [ ! -d .machine_readable ]; then
  fail ".machine_readable/ directory is required"
fi
if DEED=$(bash "$HERE/deed-field.sh" --find . 2>/dev/null); then
  deed_ok=1
  bash "$HERE/deed-field.sh" --has "$DEED" identity \
    || { fail "$DEED has no (identity …) clause"; deed_ok=0; }
  bash "$HERE/deed-field.sh" --has "$DEED" status \
    || { fail "$DEED has no (status …) clause"; deed_ok=0; }
  [ -n "$(bash "$HERE/deed-field.sh" --uuid "$DEED" 2>/dev/null)" ] \
    || { fail "$DEED has no :repo-uuid"; deed_ok=0; }
  [ "$deed_ok" -eq 1 ] && echo "$DEED (identity, status): OK"
else
  fail "exactly one <repo>_chora.deed is required at the root (.a2ml files do not count: A2ML is retired)"
fi

# Placeholders — whole tree, so the deed and docs are covered. Run without the
# caller's GITHUB_REPOSITORY so the template-repo exemption keys on the tree
# under test, not on the repo the CI job happens to run in.
if ! env -u GITHUB_REPOSITORY bash "$HERE/check-no-placeholders.sh" . ; then
  fail "unfilled {{PLACEHOLDER}} tokens (see above)"
fi

if [ "$rc" -eq 0 ]; then
  echo "=== OpenSSF Best Practices Compliance: PASS ==="
else
  echo "=== OpenSSF Best Practices Compliance: FAIL ===" >&2
fi
exit "$rc"
