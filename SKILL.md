---
name: pure-egress
description: >-
  Methodology-driven personal clean-egress & AI anti-ban split-routing skill.
  Use when a user wants to self-host a private, dedicated proxy node (via Track A:
  GCP Always Free US VM, Track B: existing Debian/Ubuntu VPS, or Track C: AI-guided
  market-aware VPS selection) with sing-box (VLESS+Reality + Hysteria2), configure
  anti-ban split-tunneling on macOS/Windows (Clash Verge Rev) and iOS/Android
  (sing-box App), run billing guardrails, or audit/troubleshoot an existing setup.
---

# pure-egress — 个人纯净独享出口与 AI 防封号分流方法论

> **定位**：面向个人学习、科研与 AI 工具使用的**单人独享纯净出口**自动化方法论 Skill，兼容 Antigravity、Codex、Claude Code 与 WorkBuddy。  
> **核心理念**：把所有技术复杂度严密封装在脚本与模板里，绝不向用户泄露抽象层；以 6 条不变方法论 + 3 条选机入口（Track A/B/C）合流到同一套极简、零密钥泄露、可校验的部署与分流底座。

---

## 一、六条不可违背的方法论铁律

1. **零抽象泄露与尊重式单步引导（最高优先级）**
   - 所有探测、安装、脚本执行、配置渲染、离线校验与连通性验收全部由 Agent 在后台完成。
   - 凡需用户本人操作的地方，**必须严格套用 [user-handoff-scripts.md](./references/user-handoff-scripts.md) 的分步剧本**：
     - **一次只推 1 个动作阶段**，绝不把多页面、多软件步骤堆在一条消息里；
     - **按屏幕肉眼可见的中英文按钮文字指路**，禁止向用户暴露协议名、命令行、端口号或底层网络术语（如 `VLESS`、`Reality`、`Hysteria2`、`IAP`、`PGA`、`KVM`、`Fake-IP`、`QUIC`、`YAML/JSON`、`AFF`），除非用户主动询问技术细节；
     - **保持平等温和语气**，避免任何说教、居高临下或带标签感的称呼；
     - 每次配合末尾给出明确完成信号（如「做完后回我一句『好了』」）和“画面不一致就截图发我”的兜底。
   - **仅在物理人机门暂停**：账号登录、云商绑卡/激活、VPS 下单、预算提醒点击、系统密码/VPN 授权弹窗、验证码。
2. **零密钥入上下文（Zero-Secret）**
   - 所有凭据统一由 [render_configs.py](./scripts/render_configs.py) 本地生成并落盘 `~/.config/pure-egress/secrets.json`（目录 `0700`，文件 `0600`）。
   - Reality 密钥对通过管道直接喂入 `render_configs.py set-reality`；**严禁在聊天框打印私钥或密码原文，严禁让用户粘贴密码到对话，严禁提交到任何 Git 仓库**。
3. **计费红线前置（防爆账单）**
   - Track A（GCP）在建机前后**必须**通过 [gcp_guard.sh](./scripts/gcp_guard.sh) 校验 Always Free 五条硬红线（任何越界参数直接终止）。
   - 任何涉及绑卡云商的方案，必须在交付前按节点 A3 引导配置分级邮件提醒（GCP 务必**只勾选 `Free tier`、取消 `Promotions`**），并如实告知：**提醒只发邮件不自动关机，最终费用以云商实时账单为准**。
4. **锁版本、零域名、最小暴露面双栈服务端**
   - 锁定实测版本 `ghcr.io/sagernet/sing-box:v1.14.6`（**禁止 `:latest`**），单容器监听 443 同端口双栈：**VLESS+Reality（TCP 主力）+ Hysteria2（UDP 备选）**，零域名依赖。
   - 统一通过 [server_bootstrap.sh](./scripts/server_bootstrap.sh) 完成内核 `BBR + 真 fq`（自动识别默认网卡）+ `384M zram`（防小内存 OOM）+ 服务端黑洞拦截。
5. **五层防封号分流哲学**（完整原则见 [methodology.md](./references/methodology.md)）
   - 桌面端（Mac/Win）采用规则模式 + 国内/政务 `.gov.cn`/大厂直连 + 海外分流；移动端（iOS/Android）采用**严格白名单（`final: direct`）**，国内与银行 App 100% 原生直连。
   - AI 工具（含 `livekit` 实时语音）、登录风控验证、支付金融与高价值账号 **100% 锁死同一独享节点**；**安卓端严禁拦截 `play.googleapis.com`**。
6. **先校验、再原子上线、必过四项实测验收**
   - 服务端必过 `sing-box check`（且挂载证书目录）；桌面端必过 `mihomo -t`；手机端必过 JSON 与“零私钥残留”断言。
   - 未通过 Phase 4 四项实测验收，**不得宣布完工**。

---

## 二、甜点区边界与 Anti-Scope（防止项目跑偏）

- **核心甜点区（确定性模板与脚本）**：
  - 服务端：Track A（GCP Always Free 纯美）、Track B（自带 Debian 12 / Ubuntu 22.04+ KVM VPS）、Track C（AI 实时选机后汇入 Track B）。
  - 客户端（**全部按需勾选，严禁强绑某台设备**）：Mac / Windows 用 **Clash Verge Rev**；iOS / Android 用官方免费 **`sing-box` App**。
  - 分流模式：单核模式（默认） / 双池分流模式（可选挂旧加速工具承接大流量）。
- **轻适配区（按 [methodology.md](./references/methodology.md) 临场转换，不新增冗余脚本）**：
  - 用户偏好 Shadowrocket / Surge / v2rayN / Clash Party；本机探测到 Tailscale 或特殊内网段；未来自行扩展自有域名订阅。
- **明确不做（Anti-Scope）**：
  - 不部署 3X-UI / S-UI 等重型 Web 面板；不做家宽链式出口、中转机、OpenWrt 软路由、多人共享/商业代搭；不堆砌冷门协议全家桶；不代填银行卡或绕过 CAPTCHA。

---

## 三、标准执行状态机（Phase 0 → Phase 5）

按顺序推进，禁止跳步；**按需加载对应 `references/` 文档以节省上下文**。所有对外发言以 [user-handoff-scripts.md](./references/user-handoff-scripts.md) 为准。

### Phase 0：静默探测 + 开场选择题
1. **静默只读探测（不打扰用户）**：
   - 检测宿主机 OS 与架构（macOS / Windows / Linux）、已装工具（`python3`、`gcloud`、`ssh`、`brew`/`winget`）、是否已装 Clash Verge Rev、是否装有 Tailscale（**仅当检测到时才加 `--with-tailscale`**）。
   - 准备私有目录 `~/.config/pure-egress`（`0700`）与工作目录 `~/pure-egress`。
2. **发送「节点 0」开场选择题**（来自 [user-handoff-scripts.md](./references/user-handoff-scripts.md)），拿到 Track（A/B/C）、设备清单、分流模式后立即进入 Phase 1。

### Phase 1：获取纯净 Linux 服务器（三轨合流）

- **Track A（GCP 免费美区）** → 先阅读 [gcp-free-tier.md](./references/gcp-free-tier.md)：
  1. 自动安装 `gcloud`（Mac 用 `brew install --cask google-cloud-sdk`，Win 用 `winget`），拉起登录后按**节点 A1** 引导点确认；如未开通结算按**节点 A2** 引导。
  2. **绑卡受阻熔断切轨**：若用户在节点 A2 遇到**红色预付款要求（如 JP¥5,000 / 几十美元）**、借记卡/虚拟卡被拒或支付风控报错，**立即按「节点 A2-切轨」叫停付款并引导无痛切换 Track C**，绝不怂恿用户硬交预付款或办虚拟卡。
  3. 执行 `./scripts/gcp_guard.sh precheck --region us-west1 --machine-type e2-micro --disk-size 30 --disk-type pd-standard --network-tier STANDARD`。
  4. 开启默认子网 Private Google Access，建两条最小权限防火墙（`tcp:443,udp:443` 与仅限 IAP 网段 `35.235.240.0/20` 的 `tcp:22`，均关闭日志），创建 `e2-micro` Debian 12 实例。
  5. **强制自检**：`./scripts/gcp_guard.sh verify --project <PROJECT_ID> --zone us-west1-b --instance pure-egress-us` 必须全绿；随后按**节点 A3** 引导完成 \$1/\$5/\$10 邮件提醒。
  6. 后续 SSH/SCP **一律加 `--tunnel-through-iap`**。

- **Track C（AI 动态选机顾问）** → 先阅读 [vps-selection-guide.md](./references/vps-selection-guide.md)：
  1. 按 7 条硬标准（含反 SEO 软文与零返利链接）实时联网调研，输出 3 档日常语言对比表，按**节点 C1** 引导用户下单。
  2. 用户提供 IP 与安全连接入口后，无缝转入 **Track B**，并在部署完毕后第一时间执行买后 24 小时验货止损检查。

- **Track B（自带 VPS）**：
  1. 只读预检目标机器：`uname -a`、`systemd-detect-virt`、内存/磁盘、`ss -tuln | grep ':443\b'`（若 443 被占则先汇报冲突，不盲目覆盖）。
  2. 如本机无外网代理导致拉不到客户端安装包，可临时建立一次性 `ssh -D` 隧道仅用于从官网拉包，装完即关（见 [pitfalls-and-faq.md](./references/pitfalls-and-faq.md)）。

### Phase 2：统一服务端调优与 `sing-box` 双栈部署（Track A/B/C 共用）

1. 上传并远程执行 [server_bootstrap.sh](./scripts/server_bootstrap.sh)（自动识别默认网卡与 Debian/Ubuntu，完成 BBR + 真 `fq` + `zram` + Docker CE + 锁定镜像 `v1.14.6` + Hy2 十年期 ECDSA 证书）。
2. **零密钥生成与管道持久化**（本机执行，绝不回显私钥）：
   ```bash
   python3 scripts/render_configs.py init \
     --secrets ~/.config/pure-egress/secrets.json \
     --host "<SERVER_IPV4>" --provider "<gcp|vps>"

   <SSH_CMD> "sudo docker run --rm ghcr.io/sagernet/sing-box:v1.14.6 generate reality-keypair" \
     | python3 scripts/render_configs.py set-reality --secrets ~/.config/pure-egress/secrets.json
   ```
3. 渲染并上传服务端配置 → 离线检查（**必须挂载 `/etc/sing-box:/etc/sing-box:ro`**）→ 原子移入 `/etc/sing-box/config.json`（`0600`）→ 启动 `--restart=unless-stopped --network=host` 容器并验证 `running` 与 `:443` TCP/UDP 监听：
   ```bash
   python3 scripts/render_configs.py render \
     --secrets ~/.config/pure-egress/secrets.json \
     --templates ./templates --out ~/.config/pure-egress/rendered --server
   ```

### Phase 3：按需渲染并下发客户端配置（严格按勾选设备执行）

```bash
python3 scripts/render_configs.py render \
  --secrets ~/.config/pure-egress/secrets.json \
  --templates ./templates --out ~/.config/pure-egress/rendered \
  --desktop <mac|windows|all> --mobile <ios|android|all> [--with-tailscale]
```
- **Mac**：自动装 Clash Verge Rev → 必跑 `verge-mihomo -t` 校验 → 自动导入配置并打开软件窗口 → 按**节点 D1** 引导用户点 3 下。
- **Windows**：装好软件、放好配置文件 → 按**节点 D2** 引导用户点 4 下。
- **iOS**：按**节点 M1** 分两小步引导（先免费下 `sing-box` 并保护主 iCloud，再通过 Mac AirDrop 或下方 `serve-once` 导入）。
- **Android**：使用 `android-singbox.json`（放行 `play.googleapis.com`），通过文件或下方 `serve-once` 按**节点 M2** 引导导入。
- **一次性局域网安全传文件（无需手写临时服务器）**：
  ```bash
  python3 scripts/render_configs.py serve-once \
    --file ~/.config/pure-egress/rendered/ios-singbox.json --timeout 180
  ```
  *(脚本自动探测局域网 IP、生成随机路径，被手机拉取 1 次或满 180 秒立刻自动退出。)*
- **双池分流（若选）**：仅合并旧加速工具中**严格同区域的健康节点**（严禁混入其他地区）填入 `Bulk-Media` 与 `Overflow-Select`，失败自动回退 `Auto-Proxy`。

### Phase 4：四项端到端实测验收（全部通过才算完工）

1. **服务端健康**：容器 `running`、`tcp/udp 443` 监听、`bbr` + `fq` + `zram` 生效；Track A 确认 `private.googleapis.com` 解析为 `199.36.153.8–11` 且 `gcp_guard.sh verify` 全绿。
2. **纯净出口校验**：`curl -sS https://chatgpt.com/cdn-cgi/trace | grep -E '^(ip|loc|colo)='` → `ip` 等于自建服务器公网 IP 且 `loc` 为目标地区。
3. **AI 连通与国内直连**：海外 AI API 畅通；`curl -sS https://myip.ipip.net` 显示本机真实宽带 IP。
4. **省流防漏校验**：桌面端或 iOS 测试 `clients2.google.com` 快速被拦截；手机端按**节点 V1** 让用户 10 秒体验确认。

### Phase 5：交付日常体检与收尾清理

1. 将 [doctor.sh](./scripts/doctor.sh) 复制到 `~/pure-egress/doctor.sh` 并赋可执行权限；告知用户后续只需说 **「帮我体检一下网络和流量」** 即可 5 秒巡检。
2. 删除桌面临时中转副本，确认 `~/.config/pure-egress/secrets.json` 权限为 `0600`。
3. 遇到异常或用户有安全/费用疑问，查阅 [pitfalls-and-faq.md](./references/pitfalls-and-faq.md) 用日常大白话回复。
