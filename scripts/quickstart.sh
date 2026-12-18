#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="075"
SKILL_SLUG="sql-data-integrity-constraints"
REPO_URL="https://github.com/vbc-official/sql-data-integrity-constraints.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Business Invariants" "Exact domain rules (bounds, state transitions, non-overlap, uniqueness)."
  printf '  - %s: %s\n' "Table Schema & Ranges" "Column types (tstzrange, daterange, numrange, status enums)."
  printf '  - %s: %s\n' "Existing Dirty Data" "Whether legacy rows violate the proposed constraint (requires NOT VALID + cleanup)."
  printf '  - %s: %s\n' "Extensions Available" "Whether btree_gist is available in PostgreSQL."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Named CHECK, partial UNIQUE, and EXCLUDE USING gist DDL scripts."
  printf '%s\n' "2. [ ] Pre-flight audit query identifying any existing violating rows."
  printf '%s\n' "3. [ ] NOT VALID + VALIDATE CONSTRAINT migration sequence."
  printf '%s\n' "4. [ ] Application error-mapping table for SQLSTATE 23505, 23514, and 23P01."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
