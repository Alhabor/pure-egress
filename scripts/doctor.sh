#!/usr/bin/env bash
# pure-egress: Read-only daily health, purity, and drift audit script
# Supports Track A (GCP IAP), Track B/C (standard SSH), or --local-only mode.
set -euo pipefail

MODE="local"
GCP_PROJECT=""
GCP_ZONE=""
GCP_INSTANCE=""
SSH_TARGET=""
EXPECTED_IP=""
IS_ANDROID=0

usage() {
  cat <<'USAGE'
Usage:
  doctor.sh [--expected-ip <ip>] [--android]
  doctor.sh --gcp --project <id> --zone <zone> --instance <name> [--expected-ip <ip>]
  doctor.sh --ssh <user@host_or_alias> [--expected-ip <ip>]
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --gcp) MODE="gcp"; shift ;;
    --project) GCP_PROJECT="$2"; shift 2 ;;
    --zone) GCP_ZONE="$2"; shift 2 ;;
    --instance) GCP_INSTANCE="$2"; shift 2 ;;
    --ssh) MODE="ssh"; SSH_TARGET="$2"; shift 2 ;;
    --expected-ip) EXPECTED_IP="$2"; shift 2 ;;
    --android) IS_ANDROID=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR: Unknown option $1" >&2; usage; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [pure-egress doctor] $(date '+%Y-%m-%d %H:%M:%S') ==="

if [[ "${MODE}" == "gcp" ]]; then
  echo ""
  echo "--- 1. GCP Always Free Redline Check ---"
  if [[ -x "${SCRIPT_DIR}/gcp_guard.sh" ]]; then
    bash "${SCRIPT_DIR}/gcp_guard.sh" verify \
      --project "${GCP_PROJECT}" --zone "${GCP_ZONE}" --instance "${GCP_INSTANCE}"
  fi
  if [[ -z "${EXPECTED_IP}" ]]; then
    EXPECTED_IP="$(gcloud compute instances describe "${GCP_INSTANCE}" --project="${GCP_PROJECT}" --zone="${GCP_ZONE}" --format='value(networkInterfaces[0].accessConfigs[0].natIP)' --quiet 2>/dev/null || true)"
  fi

  echo ""
  echo "--- 2. Remote Server Health (GCP IAP) ---"
  gcloud compute ssh "${GCP_INSTANCE}" --project="${GCP_PROJECT}" --zone="${GCP_ZONE}" --tunnel-through-iap --quiet --command='
    set -euo pipefail
    NIC="$(ip route show default | awk "/default/ {print \$5; exit}")"
    echo "  container=$(sudo docker inspect -f "{{.State.Status}}" sing-box 2>/dev/null || echo missing)"
    echo "  bbr=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo unknown)"
    echo "  qdisc=$(tc qdisc show dev "${NIC}" 2>/dev/null | head -n 1)"
    echo "  zram_active=$(grep -c "^/dev/zram" /proc/swaps 2>/dev/null || echo 0)"
    echo "  port_443=$(ss -tuln | grep -c ":443 " || echo 0)"
    echo "  pga_dns=$(getent hosts private.googleapis.com | head -n 1 || echo unavailable)"
    TX_BYTES="$(cat "/sys/class/net/${NIC}/statistics/tx_bytes" 2>/dev/null || echo 0)"
    awk -v b="${TX_BYTES}" "BEGIN { printf \"  nic_tx_since_boot=%.2f GiB\n\", b/1073741824 }"
  '
elif [[ "${MODE}" == "ssh" ]]; then
  echo ""
  echo "--- 1. Remote Server Health (SSH: ${SSH_TARGET}) ---"
  ssh -o BatchMode=yes -o ConnectTimeout=10 "${SSH_TARGET}" '
    set -euo pipefail
    NIC="$(ip route show default | awk "/default/ {print \$5; exit}")"
    echo "  container=$(sudo docker inspect -f "{{.State.Status}}" sing-box 2>/dev/null || echo missing)"
    echo "  bbr=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo unknown)"
    echo "  qdisc=$(tc qdisc show dev "${NIC}" 2>/dev/null | head -n 1)"
    echo "  zram_active=$(grep -c "^/dev/zram" /proc/swaps 2>/dev/null || echo 0)"
    echo "  port_443=$(ss -tuln | grep -c ":443 " || echo 0)"
    TX_BYTES="$(cat "/sys/class/net/${NIC}/statistics/tx_bytes" 2>/dev/null || echo 0)"
    awk -v b="${TX_BYTES}" "BEGIN { printf \"  nic_tx_since_boot=%.2f GiB\n\", b/1073741824 }"
  '
fi

echo ""
echo "--- Local 4-Point E2E Purity & Split-Routing Check ---"

# 1) Pure overseas exit IP & region
TRACE="$(curl -fsS --max-time 8 https://chatgpt.com/cdn-cgi/trace 2>/dev/null | grep -E '^(ip|loc|colo)=' | tr '\n' ' ' || true)"
if [[ -n "${TRACE}" ]]; then
  echo "  [1/4] ChatGPT trace: ${TRACE}"
  if [[ -n "${EXPECTED_IP}" ]] && [[ "${TRACE}" != *"ip=${EXPECTED_IP}"* ]]; then
    echo "        WARN: Exit IP does NOT match expected server IP (${EXPECTED_IP})!"
  fi
else
  echo "  [1/4] FAIL: Could not reach https://chatgpt.com/cdn-cgi/trace"
fi

# 2) AI API reachability
GEMINI_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 8 https://generativelanguage.googleapis.com/ 2>/dev/null || echo 000)"
YT_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 8 https://www.youtube.com/generate_204 2>/dev/null || echo 000)"
echo "  [2/4] Gemini API HTTP=${GEMINI_CODE} (non-000 means reachable) | YouTube 204 HTTP=${YT_CODE}"

# 3) Domestic direct IP check
CN_IP="$(curl -fsS --max-time 8 https://myip.ipip.net 2>/dev/null | tr '\n' ' ' || echo 'unreachable')"
echo "  [3/4] Domestic direct check: ${CN_IP}"

# 4) Background updater blackhole check
if (( IS_ANDROID == 0 )); then
  if curl -fsS --max-time 4 https://clients2.google.com/ >/dev/null 2>&1; then
    echo "  [4/4] WARN: clients2.google.com was reachable (expected REJECT on desktop/iOS to save quota)."
  else
    echo "  [4/4] PASS: clients2.google.com blocked/rejected as expected."
  fi
else
  echo "  [4/4] INFO: Android mode — verify Google Play opens normally (play.googleapis.com must NOT be rejected)."
fi

echo ""
echo "=== [doctor finished] ==="
