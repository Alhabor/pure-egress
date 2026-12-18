# Track A 参考手册：GCP Always Free 纯美零成本方案与计费护栏

> **适用人群**：希望月账单趋近 **\$0**、主要需求为 **美区纯净独享 IP**（AI 工具、科研、开发）、愿意使用自己的 Google 账号并绑定**实体外币信用卡**做防滥用验证的用户（普通免费 Google 账号与 AI Pro/Ultra 会员均享有同等的 GCP Always Free 免费层）。  
> **透明声明**：Google Cloud 免费层条款与各地区流量 SKU 规则随时可能调整；本方案通过五条硬红线 + PGA 免费内网 + 分级预算告警最大程度压低费用风险，但**最终计费一律以 Google Cloud Console 实时账单为准**。

---

## 〇、激活结算前必须搞清的 3 个高频盲区（防踩预付款坑）

1. **「Google 账号地区 / 结算国家 / 免费服务器机房」三者互不绑定**：
   - 只要把 VM 创建在美国免费三区（`us-west1` / `us-central1` / `us-east1`），**无论你的 Google 账号或结算资料是日本、香港还是美国，都能享受免费层且出口是纯美国 IP**；
   - **切勿为了建服务器盲目修改主账号的地区或支付资料**，否则极易触发 Google 支付风控。
2. **卡片类型差异（实体信用卡 vs 借记卡 / 虚拟卡）**：
   - **标准实体外币信用卡**（Visa/Mastercard）通过率最高；
   - 国内银行的 **Visa/Mastercard 借记卡**部分可绑，但较易触发风控或预付款要求；**预付卡 / 虚拟 U 卡**大概率无法通过，**不建议为此专门去办虚拟卡**。
3. **遇到「红色预付款横幅」立即熔断切轨**：
   - 部分地区（如日本结算资料）叠加借记卡/风控时，控制台可能弹出红色横幅要求 **“至少支付 JP¥5,000（或其他金额）一次性预付款才能启用”**；
   - **严禁点「立即支付」**（预付款仅抵扣云余额，通常无法原路退回银行卡），此时应直接切换 **Track C**（选支持支付宝/微信的独立海外 VPS）。

---

## 一、GCP Always Free 五条硬红线（创建前后必须程序化核验）

执行建机前先跑 `scripts/gcp_guard.sh precheck`，建机后必跑 `scripts/gcp_guard.sh verify`，任何一项偏离都立即停止：

| 红线项 | 唯一允许的免费配置 | 越界后果（严禁触碰） |
| :--- | :--- | :--- |
| **地区（Region）** | `us-west1`（推荐 `us-west1-b` 俄勒冈）、`us-central1` 或 `us-east1` | 选成洛杉矶（`us-west2`）、香港、台湾、东京、新加坡都会**按小时计费**！ |
| **机型（Machine）** | 仅 **1 台**非抢占式 `e2-micro`（`STANDARD`） | 选 `e2-small` 或同账号跑第 2 台 `e2-micro` 会立刻分食小时数并计费 |
| **系统盘（Disk）** | `<= 30GB` 且类型必须是 **`pd-standard`** | 控制台常默认 `pd-balanced` / `pd-ssd`（**必扣费**）；严禁开自动快照或留孤儿盘 |
| **网络层（Network Tier）** | 必须是 **`STANDARD`**，且 `IPV4_ONLY` | `PREMIUM` 免费额度仅 **1 GiB/月**且**明确不含中国大陆与澳大利亚**；`STANDARD` 提供 **200 GiB/月/区域**基础免费额度 |
| **静态 IP 与日志** | 随实例绑定的临时外部 IPv4；防火墙关闭日志（`--no-enable-logging`） | 预留未绑定的静态 IP 按小时计费；防火墙日志进 Cloud Logging 可能超额 |

---

## 二、关于出站流量与到中国大陆计费的坦诚边界（必读）

1. **为什么必须用 `STANDARD` 层 + Private Google Access（PGA）？**
   - `PREMIUM` 层走谷歌骨干网，Always Free 仅 1 GiB/月且明确排除中国大陆；
   - `STANDARD` 层在源区域直接经公网 ISP 出口，提供按区域 SKU 计算的 **200 GiB/月**免费层额度；
   - 在默认子网开启 **Private Google Access** 并在服务端把 `*.googleapis.com`、`*.gstatic.com` 等 Google TCP 流量重写到 `private.googleapis.com` 后，Gemini / Antigravity / Google API 走 GCP 免费内网，**不消耗公网出站额度**。
2. **仍需注意的计费边界**
   - 到中国大陆（不含香港）的特定出站 SKU 超额费率较高（约 \$0.23/GiB 起），且不同账号/区域在 GCP 账单侧对特定目的地网段或 CDN 的归类可能随政策微调；
   - 因此 **绝对不要把免费小鸡当 4K 视频下载站或多人中转站**，并且**必须配置下方第三节的 \$1/\$5/\$10 预算保险丝 + 首个计费月看一次 Billing 账单**。

---

## 三、标准建机命令参考（幂等、零公网 22 端口）

```bash
PROJECT_ID="<PROJECT_ID>"
REGION="us-west1"
ZONE="us-west1-b"
INSTANCE="pure-egress-us"

# 0) 建机前红线预检
bash scripts/gcp_guard.sh precheck \
  --region "${REGION}" --machine-type e2-micro \
  --disk-size 30 --disk-type pd-standard --network-tier STANDARD

# 1) 开启默认子网 Private Google Access（Google API 走免费内网）
gcloud compute networks subnets update default \
  --project="${PROJECT_ID}" --region="${REGION}" \
  --enable-private-ip-google-access --quiet

# 2) 防火墙 1：仅放行 TCP/UDP 443，关闭日志
gcloud compute firewall-rules describe allow-pure-egress \
  --project="${PROJECT_ID}" --format="value(name)" --quiet >/dev/null 2>&1 || \
gcloud compute firewall-rules create allow-pure-egress \
  --project="${PROJECT_ID}" --network=default --direction=INGRESS \
  --priority=1000 --action=ALLOW --rules=tcp:443,udp:443 \
  --source-ranges=0.0.0.0/0 --target-tags=pure-egress \
  --description="Allow VLESS-Reality (TCP 443) and Hysteria2 (UDP 443)" \
  --no-enable-logging --quiet

# 3) 防火墙 2：SSH 严格仅允许经由 GCP IAP 隧道访问（防公网 22 暴力扫描）
gcloud compute firewall-rules describe allow-ssh-iap \
  --project="${PROJECT_ID}" --format="value(name)" --quiet >/dev/null 2>&1 || \
gcloud compute firewall-rules create allow-ssh-iap \
  --project="${PROJECT_ID}" --network=default --direction=INGRESS \
  --priority=1000 --action=ALLOW --rules=tcp:22 \
  --source-ranges=35.235.240.0/20 \
  --description="Allow SSH strictly via GCP IAP" \
  --no-enable-logging --quiet

# 4) 创建 Always Free e2-micro VM
gcloud compute instances describe "${INSTANCE}" \
  --project="${PROJECT_ID}" --zone="${ZONE}" --format="value(status)" --quiet >/dev/null 2>&1 || \
gcloud compute instances create "${INSTANCE}" \
  --project="${PROJECT_ID}" --zone="${ZONE}" \
  --machine-type=e2-micro --provisioning-model=STANDARD \
  --boot-disk-size=30GB --boot-disk-type=pd-standard \
  --boot-disk-device-name="${INSTANCE}" \
  --image-family=debian-12 --image-project=debian-cloud \
  --network=default --network-tier=STANDARD --stack-type=IPV4_ONLY \
  --tags=pure-egress --shielded-vtpm --shielded-integrity-monitoring \
  --labels=managed-by=pure-egress,tier=always-free --quiet

# 5) 建机后强制核验（含静态 IP、快照、多台 e2-micro 检查）
bash scripts/gcp_guard.sh verify \
  --project "${PROJECT_ID}" --zone "${ZONE}" --instance "${INSTANCE}"
```

> **重要提醒**：如默认 VPC 存在 `default-allow-ssh`（对 `0.0.0.0/0` 开放 22 端口），可询问用户确认后删除以进一步收口；之后所有 `gcloud compute ssh / scp` 一律附带 `--tunnel-through-iap`。

---

## 四、财务安全保险丝（\$1 / \$5 / \$10 预算告警，必做！）

引导用户打开 `https://console.cloud.google.com/billing` → 左侧「费用控制」下的 **「预算和上限」**（部分界面显示 **Budgets & alerts / 预算和提醒**）→ **Create Budget（创建预算）**：

1. **名称**：`Pure-Egress-Guard-10USD`；**周期**：Monthly；**范围**：仅勾选本次专属项目 + All services。
2. **最关键避坑点 — Credits（抵扣金）设置**：
   - 选择 **Include specified credits**；
   - **仅勾选 `Free tier`**；
   - **务必取消勾选 `Promotions & others`！**
   - *原因*：新账号的 90 天 \$300 试用赠金会把误配（如选错 `pd-balanced` 或 `PREMIUM`）悄悄吃掉掩盖过去，90 天后才突然扣真实信用卡；取消 Promotions 后，合法免费层仍抵扣为 \$0，但**哪怕出现 \$1.00 越界消费，当天立刻邮件报警**。
3. **金额与阈值**：金额设 `10` USD，阈值设 `10%`（**\$1.00 实际**）、`50%`（**\$5.00 实际**）、`100%`（**\$10.00 实际+预测**），勾选邮件通知管理员。
4. **两条口头必讲事项**：
   - GCP 预算告警**只会发邮件，不会自动关机**；收到 \$1 预警邮件立即找 Agent 查账单/关实例，最大止损锁定在几块钱内。
   - 90 天免费试用账号到期前，在后台点一次 **「Upgrade / 升级到完整付费账号」** 即可防止机器被停机；升级后 Always Free 额度依然长期有效。
