#!/usr/bin/env bash
# pure-egress: Track A (GCP Always Free) hard-redline guard
# Mode 1: precheck — validates planned VM parameters BEFORE creation (fails closed on paid drift).
# Mode 2: verify   — read-only audit of live GCP project against all 5 Always Free redlines.
set -euo pipefail

ALLOWED_REGIONS=("us-west1" "us-central1" "us-east1")

usage() {
  cat <<'USAGE'
Usage:
  gcp_guard.sh precheck --region <region> --machine-type <type> --disk-size <gb> --disk-type <type> --network-tier <tier> [--provisioning-model STANDARD] [--stack-type IPV4_ONLY]
  gcp_guard.sh verify --project <project_id> --zone <zone> --instance <instance_name>
USAGE
}

is_allowed_region() {
  local target="$1"
  local r
  for r in "${ALLOWED_REGIONS[@]}"; do
    [[ "$target" == "$r" ]] && return 0
  done
  return 1
}

cmd_precheck() {
  local region="" machine="" disk_size="" disk_type="" net_tier="" prov_model="STANDARD" stack_type="IPV4_ONLY"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --region) region="$2"; shift 2 ;;
      --machine-type) machine="$2"; shift 2 ;;
      --disk-size) disk_size="$2"; shift 2 ;;
      --disk-type) disk_type="$2"; shift 2 ;;
      --network-tier) net_tier="$2"; shift 2 ;;
      --provisioning-model) prov_model="$2"; shift 2 ;;
      --stack-type) stack_type="$2"; shift 2 ;;
      *) echo "ERROR: Unknown option $1" >&2; usage; exit 2 ;;
    esac
  done

  local errors=0
  if ! is_allowed_region "${region}"; then
    echo "FAIL [region]: '${region}' is NOT a GCP Always Free region (allowed: ${ALLOWED_REGIONS[*]})." >&2
    errors=$((errors + 1))
  fi
  if [[ "${machine}" != "e2-micro" ]]; then
    echo "FAIL [machine-type]: '${machine}' is NOT Always Free (must be 'e2-micro')." >&2
    errors=$((errors + 1))
  fi
  if ! [[ "${disk_size}" =~ ^[0-9]+$ ]] || (( disk_size < 10 || disk_size > 30 )); then
    echo "FAIL [disk-size]: '${disk_size}GB' out of Always Free bounds (must be 10..30 GB)." >&2
    errors=$((errors + 1))
  fi
  if [[ "${disk_type}" != "pd-standard" ]]; then
    echo "FAIL [disk-type]: '${disk_type}' incurs storage charges (must be 'pd-standard')." >&2
    errors=$((errors + 1))
  fi
  if [[ "${net_tier}" != "STANDARD" ]]; then
    echo "FAIL [network-tier]: '${net_tier}' risks high egress charges (must be 'STANDARD')." >&2
    errors=$((errors + 1))
  fi
  if [[ "${prov_model}" != "STANDARD" ]]; then
    echo "FAIL [provisioning-model]: '${prov_model}' must be 'STANDARD' (non-preemptible)." >&2
    errors=$((errors + 1))
  fi
  if [[ "${stack_type}" != "IPV4_ONLY" ]]; then
    echo "FAIL [stack-type]: '${stack_type}' must be 'IPV4_ONLY'." >&2
    errors=$((errors + 1))
  fi

  if (( errors > 0 )); then
    echo "PRECHECK FAILED (${errors} violation(s)). Refusing to proceed with paid configuration." >&2
    exit 1
  fi
  echo "PASS: Planned GCP parameters match all Always Free redlines (${region}, ${machine}, ${disk_size}GB ${disk_type}, ${net_tier}, ${stack_type})."
}

cmd_verify() {
  local project="" zone="" instance=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project) project="$2"; shift 2 ;;
      --zone) zone="$2"; shift 2 ;;
      --instance) instance="$2"; shift 2 ;;
      *) echo "ERROR: Unknown option $1" >&2; usage; exit 2 ;;
    esac
  done
  if [[ -z "$project" || -z "$zone" || -z "$instance" ]]; then
    usage; exit 2
  fi
  command -v gcloud >/dev/null 2>&1 || { echo "ERROR: gcloud CLI not found." >&2; exit 2; }

  local region="${zone%-*}"
  local errors=0

  local machine_type disk_size net_tier prov_model nat_ip
  machine_type="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(machineType.basename())' --quiet)"
  disk_size="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(disks[0].diskSizeGb)' --quiet)"
  local disk_name
  disk_name="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(disks[0].source.basename())' --quiet)"
  local real_disk_type
  real_disk_type="$(gcloud compute disks describe "${disk_name}" --project="${project}" --zone="${zone}" --format='value(type.basename())' --quiet)"
  net_tier="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(networkInterfaces[0].accessConfigs[0].networkTier)' --quiet)"
  prov_model="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(scheduling.provisioningModel)' --quiet)"
  nat_ip="$(gcloud compute instances describe "${instance}" --project="${project}" --zone="${zone}" --format='value(networkInterfaces[0].accessConfigs[0].natIP)' --quiet)"

  echo "[gcp_guard] Live instance audit: ${project}/${zone}/${instance} (IP=${nat_ip:-none})"

  if ! is_allowed_region "${region}"; then
    echo "  FAIL: region=${region} (allowed: ${ALLOWED_REGIONS[*]})" >&2
    errors=$((errors + 1))
  else
    echo "  PASS: region=${region}"
  fi

  if [[ "${machine_type}" != "e2-micro" ]]; then
    echo "  FAIL: machineType=${machine_type} (expected e2-micro)" >&2
    errors=$((errors + 1))
  else
    echo "  PASS: machineType=${machine_type}"
  fi

  if ! [[ "${disk_size}" =~ ^[0-9]+$ ]] || (( disk_size > 30 )) || [[ "${real_disk_type}" != "pd-standard" ]]; then
    echo "  FAIL: disk=${disk_size}GB ${real_disk_type} (expected <=30GB pd-standard)" >&2
    errors=$((errors + 1))
  else
    echo "  PASS: disk=${disk_size}GB ${real_disk_type}"
  fi

  if [[ "${net_tier}" != "STANDARD" ]]; then
    echo "  FAIL: networkTier=${net_tier} (expected STANDARD)" >&2
    errors=$((errors + 1))
  else
    echo "  PASS: networkTier=${net_tier}"
  fi

  if [[ -n "${prov_model}" && "${prov_model}" != "STANDARD" ]]; then
    echo "  FAIL: provisioningModel=${prov_model} (expected STANDARD)" >&2
    errors=$((errors + 1))
  else
    echo "  PASS: provisioningModel=${prov_model:-STANDARD}"
  fi

  # Check total instance count in project
  local vm_count
  vm_count="$(gcloud compute instances list --project="${project}" --format='value(name)' --quiet | grep -c . || true)"
  if (( vm_count > 1 )); then
    echo "  FAIL: Project has ${vm_count} VM instances (Always Free covers 1 e2-micro/month)." >&2
    errors=$((errors + 1))
  else
    echo "  PASS: vm_count=${vm_count}"
  fi

  # Check reserved static IP addresses
  local static_ips
  static_ips="$(gcloud compute addresses list --project="${project}" --format='value(name)' --quiet | grep -c . || true)"
  if (( static_ips > 0 )); then
    echo "  FAIL: Found ${static_ips} reserved static IP(s); unused static IPs are billed hourly." >&2
    errors=$((errors + 1))
  else
    echo "  PASS: reserved_static_ips=0"
  fi

  # Check snapshots
  local snaps
  snaps="$(gcloud compute snapshots list --project="${project}" --format='value(name)' --quiet | grep -c . || true)"
  if (( snaps > 0 )); then
    echo "  FAIL: Found ${snaps} disk snapshot(s); snapshots incur monthly storage charges." >&2
    errors=$((errors + 1))
  else
    echo "  PASS: snapshots=0"
  fi

  # Check Private Google Access on default subnet
  local pga
  pga="$(gcloud compute networks subnets describe default --project="${project}" --region="${region}" --format='value(privateIpGoogleAccess)' --quiet 2>/dev/null || echo 'unknown')"
  if [[ "${pga}" != "True" && "${pga}" != "true" ]]; then
    echo "  WARN: Private Google Access is '${pga}' on subnet default/${region} (recommended: True)."
  else
    echo "  PASS: privateIpGoogleAccess=True"
  fi

  if (( errors > 0 )); then
    echo "VERIFY FAILED (${errors} violation(s)). Fix billing drift before continuing!" >&2
    exit 1
  fi
  echo "VERIFY PASSED: All GCP Always Free guardrails satisfied."
}

if [[ $# -lt 1 ]]; then
  usage; exit 2
fi
SUBCMD="$1"; shift
case "${SUBCMD}" in
  precheck) cmd_precheck "$@" ;;
  verify) cmd_verify "$@" ;;
  -h|--help) usage ;;
  *) echo "ERROR: Unknown subcommand '${SUBCMD}'" >&2; usage; exit 2 ;;
esac
