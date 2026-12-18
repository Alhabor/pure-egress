#!/usr/bin/env bash
# pure-egress: Idempotent Debian 12 / Ubuntu 22.04+ server bootstrap
# Works uniformly for Track A (GCP Always Free) and Track B/C (any KVM VPS).
set -euo pipefail

CONFIG_DIR="/etc/sing-box"
SING_BOX_IMAGE="${SING_BOX_IMAGE:-ghcr.io/sagernet/sing-box:v1.14.6}"
HY2_SNI="${HY2_SNI:-www.bing.com}"
ZRAM_SIZE="${ZRAM_SIZE:-384M}"

echo "[pure-egress] 1/6 Checking environment and default NIC..."
DEFAULT_NIC="$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')"
if [[ -z "${DEFAULT_NIC}" ]]; then
  DEFAULT_NIC="eth0"
fi
echo "  -> Detected primary NIC: ${DEFAULT_NIC}"

echo "[pure-egress] 2/6 Applying BBR + fq + high-BDP TCP/UDP sysctl tuning..."
printf '%s\n' 'sch_fq' | sudo tee /etc/modules-load.d/fq.conf >/dev/null
printf '%s\n' 'nf_conntrack' | sudo tee /etc/modules-load.d/nf_conntrack.conf >/dev/null
sudo modprobe sch_fq 2>/dev/null || true
sudo modprobe nf_conntrack 2>/dev/null || true
sudo modprobe tcp_bbr 2>/dev/null || true

cat <<'SYSCTL' | sudo tee /etc/sysctl.d/99-pure-egress-bbr.conf >/dev/null
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_notsent_lowat = 131072
net.netfilter.nf_conntrack_max = 32768
net.netfilter.nf_conntrack_tcp_timeout_established = 7200
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
vm.swappiness = 10
SYSCTL
sudo sysctl --system >/dev/null

echo "[pure-egress] 3/6 Persisting true fq qdisc on ${DEFAULT_NIC}..."
cat <<'FQSH' | sudo tee /usr/local/sbin/apply-egress-fq.sh >/dev/null
#!/usr/bin/env bash
set -euo pipefail
modprobe sch_fq 2>/dev/null || true
DEV="${1:-}"
if [[ -z "$DEV" ]]; then
  DEV="$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')"
fi
[[ -n "$DEV" ]] || exit 0
ip link show dev "$DEV" >/dev/null 2>&1 || exit 0
if tc qdisc show dev "$DEV" | grep -q 'qdisc fq ' && ! tc qdisc show dev "$DEV" | grep -q 'qdisc fq_codel '; then
  exit 0
fi
sysctl -w net.core.default_qdisc=fq >/dev/null 2>&1 || true
if tc qdisc show dev "$DEV" | grep -q 'qdisc mq '; then
  tc qdisc replace dev "$DEV" root mq
else
  tc qdisc replace dev "$DEV" root fq
fi
FQSH
sudo chmod 0755 /usr/local/sbin/apply-egress-fq.sh

cat <<FQSVC | sudo tee /etc/systemd/system/egress-qdisc-fq.service >/dev/null
[Unit]
Description=Apply fq qdisc to primary egress NIC for TCP BBR pacing
After=network-online.target systemd-sysctl.service
Wants=network-online.target
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/apply-egress-fq.sh ${DEFAULT_NIC}
[Install]
WantedBy=multi-user.target
FQSVC

echo "[pure-egress] 4/6 Enabling compressed zram swap (${ZRAM_SIZE}, zero disk wear)..."
cat <<'ZRAMSH' | sudo tee /usr/local/sbin/setup-zram-swap.sh >/dev/null
#!/usr/bin/env bash
set -euo pipefail
ACTION="${1:-start}"
ZRAM_SIZE="${ZRAM_SIZE:-384M}"
case "$ACTION" in
  start)
    grep -q '^/dev/zram' /proc/swaps 2>/dev/null && exit 0
    modprobe zram 2>/dev/null || exit 0
    if [[ -b /dev/zram0 ]]; then
      zramctl --reset /dev/zram0 2>/dev/null || true
      DEV="/dev/zram0"
      zramctl --algorithm zstd --size "$ZRAM_SIZE" "$DEV" 2>/dev/null || zramctl --algorithm lz4 --size "$ZRAM_SIZE" "$DEV"
    else
      DEV="$(zramctl --find --algorithm zstd --size "$ZRAM_SIZE" 2>/dev/null || zramctl --find --algorithm lz4 --size "$ZRAM_SIZE")"
    fi
    mkswap -L zram-swap "$DEV" >/dev/null
    swapon -p 100 "$DEV"
    ;;
  stop)
    for dev in /dev/zram*; do
      [[ -b "$dev" ]] || continue
      swapoff "$dev" 2>/dev/null || true
      zramctl --reset "$dev" 2>/dev/null || true
    done
    ;;
esac
ZRAMSH
sudo chmod 0755 /usr/local/sbin/setup-zram-swap.sh

cat <<ZRAMSVC | sudo tee /etc/systemd/system/zram-swap.service >/dev/null
[Unit]
Description=Compressed zram swap device (${ZRAM_SIZE} zstd/lz4)
After=local-fs.target
[Service]
Type=oneshot
RemainAfterExit=yes
Environment=ZRAM_SIZE=${ZRAM_SIZE}
ExecStart=/usr/local/sbin/setup-zram-swap.sh start
ExecStop=/usr/local/sbin/setup-zram-swap.sh stop
[Install]
WantedBy=swap.target
ZRAMSVC

sudo systemctl daemon-reload
sudo systemctl enable --now egress-qdisc-fq.service zram-swap.service

# Free ~18 MiB RAM if unused mail daemon exists
if systemctl list-unit-files exim4.service >/dev/null 2>&1; then
  sudo systemctl stop exim4 2>/dev/null || true
  sudo systemctl disable exim4 2>/dev/null || true
fi

echo "[pure-egress] 5/6 Ensuring Docker CE is installed..."
if ! command -v docker >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  DISTRO_ID="$(. /etc/os-release && echo "${ID}")"
  CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME}")"
  ARCH="$(dpkg --print-architecture)"
  case "${DISTRO_ID}" in
    debian|ubuntu) ;;
    *)
      echo "ERROR: Unsupported distro '${DISTRO_ID}'. Supported sweet-spot distros: Debian 12 / Ubuntu 22.04+." >&2
      exit 1
      ;;
  esac
  sudo apt-get update -qq
  sudo apt-get install -y -qq ca-certificates curl gnupg openssl
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL "https://download.docker.com/linux/${DISTRO_ID}/gpg" -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${DISTRO_ID} ${CODENAME} stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update -qq
  sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io
  sudo systemctl enable --now docker
fi

echo "[pure-egress] 6/6 Preparing /etc/sing-box, pulling locked image, and generating Hy2 cert..."
sudo install -d -o root -g root -m 0700 "${CONFIG_DIR}"
sudo docker pull "${SING_BOX_IMAGE}" >/dev/null

if ! sudo test -f "${CONFIG_DIR}/hy2.crt" || ! sudo test -f "${CONFIG_DIR}/hy2.key"; then
  sudo openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
    -nodes -days 3650 \
    -keyout "${CONFIG_DIR}/hy2.key" \
    -out "${CONFIG_DIR}/hy2.crt" \
    -subj "/CN=${HY2_SNI}" \
    -addext "subjectAltName=DNS:${HY2_SNI}" 2>/dev/null
  sudo chmod 600 "${CONFIG_DIR}/hy2.key"
  sudo chmod 644 "${CONFIG_DIR}/hy2.crt"
fi

echo "[pure-egress] Bootstrap complete."
echo "  bbr=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo unknown)"
echo "  qdisc=$(tc qdisc show dev "${DEFAULT_NIC}" 2>/dev/null | head -n 1 || echo unknown)"
echo "  zram=$(grep -c '^/dev/zram' /proc/swaps 2>/dev/null || echo 0)"
echo "  image=${SING_BOX_IMAGE}"
