#!/usr/bin/env bash
# Package pure-egress into a clean WorkBuddy / universal Agent Skill ZIP archive.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${REPO_ROOT}/dist"
OUT_ZIP="${1:-${DIST_DIR}/pure-egress-skill.zip}"

mkdir -p "$(dirname "${OUT_ZIP}")"
rm -f "${OUT_ZIP}"

TMP_STAGE="$(mktemp -d)"
trap 'rm -rf "${TMP_STAGE}"' EXIT

STAGE_DIR="${TMP_STAGE}/pure-egress"
mkdir -p "${STAGE_DIR}"

cp "${REPO_ROOT}/SKILL.md" "${STAGE_DIR}/"
cp "${REPO_ROOT}/README.md" "${STAGE_DIR}/"
cp "${REPO_ROOT}/LICENSE" "${STAGE_DIR}/"
cp -R "${REPO_ROOT}/references" "${STAGE_DIR}/references"
cp -R "${REPO_ROOT}/templates" "${STAGE_DIR}/templates"
cp -R "${REPO_ROOT}/scripts" "${STAGE_DIR}/scripts"

# Strip any accidental OS junk or caches before zipping
find "${STAGE_DIR}" -name '.DS_Store' -delete
find "${STAGE_DIR}" -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null || true
find "${STAGE_DIR}" -name '*.pyc' -delete

(cd "${TMP_STAGE}" && zip -rq "${OUT_ZIP}" pure-egress)

echo "Packaged skill archive: ${OUT_ZIP}"
unzip -l "${OUT_ZIP}"
