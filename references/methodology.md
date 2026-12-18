# 核心方法论：五层防封号分流与跨端适配原则

这份文档记录的是比具体配置文件更长寿的**设计原则**。当用户使用非标客户端（Shadowrocket / Surge / v2rayN / Clash Party 等）或遇到特殊网络环境时，Agent 应严格按以下方法论现场推导与转换，而不是机械套用不匹配的模板。

---

## 一、为什么这套协议组合是当前“个人独享甜点区”？

| 维度 | 选型 | 放弃什么 & 为什么 |
| :--- | :--- | :--- |
| **核心引擎** | `sing-box`（锁版本单容器） | 放弃 3X-UI / S-UI 等 Web 面板：面板多占 150–300MB 内存（1GB 小机易 OOM），且多暴露一个 Web 攻击面；单人独享完全不需要面板。 |
| **主协议（TCP 443）** | **VLESS + XTLS-Vision + Reality** | 放弃 VMess / Shadowsocks：Reality 无需买域名、无需申请 TLS 证书，直接复用大站真实 TLS 握手指纹，抗主动探测能力极强且延迟低。 |
| **备协议（UDP 443）** | **Hysteria2**（同端口 UDP + 自签十年期 ECDSA） | 与 TCP 443 完美共存零冲突；在酒店/校园网/晚高峰丢包严重时提供高速 UDP 兜底，平时由客户端 `fallback` 优先走稳定的 TCP Reality。 |
| **内核底座** | `TCP BBR + 真 fq + 384M zram` | 许多 Debian/Ubuntu 云镜像默认用 `fq_codel`（导致 BBR 无法满血 pacing），必须显式切为真 `fq`；`zram` 压缩内存可在 0 磁盘磨损下保住 512MB–1GB 小机不 OOM。 |

---

## 二、五层防封号与零浪费分流模型（核心架构）

不要把所有流量粗暴“全局代理”，也不要把 AI 流量和脏机场混跑。所有桌面与移动端规则按以下 **5 层自上而下匹配**：

### Layer 0：防环路、政务直连与本地网段（`DIRECT`）
- **必含**：服务器自身公网 IP（`<SERVER_IP>/32`，防止代理死循环）、RFC1918 私有网段（`10/8`、`172.16/12`、`192.168/16`、`169.254/16`、`GEOIP,PRIVATE`）。
- **国内政务域名强制绕过 Fake-IP（实网血泪坑）**：如国家企业信用信息公示系统等 `*.gov.cn` 政务网站在 Fake-IP 或代理下极易卡死或登录失败；必须同时加入 `fake-ip-filter`、`nameserver-policy`（国内 DoH）以及 Layer 0 `DOMAIN-SUFFIX,gov.cn,DIRECT`。
- **按需注入（不污染默认配置）**：只有当 Phase 0 在本机探测到 Tailscale（或 ZeroTier / 企业内网）时，才把 `ts.net`、`100.64.0.0/10`、`fd7a:115c:a1e0::/48` 加入 `DIRECT` 与 `route-exclude-address` / `fake-ip-filter`。

### Layer 1：稳态修复与流量黑洞（`REJECT`）
- **代理侧拦截 `UDP:443`（QUIC）**：针对 Google / OpenAI（含 `oaistatic.com` / `oaiusercontent.com`）/ Anthropic 等海外代理域名阻断 `UDP:443`，让浏览器和 AI 客户端瞬间回落到稳态 TCP HTTP/2，彻底消除“QUIC-over-TCP 拥塞塌方”（实测修复 `oaistatic.com` QUIC 后，ChatGPT/Codex 桌面更新速率从 ~30 KiB/s 提升至 6+ MB/s），且**不影响微信/国内 App 的正常 UDP 语音视频**。
- **桌面端重型安装包分流**：将 `persistent.oaistatic.com` 精确导向 `Bulk-Media`，保护主节点流量配额，同时保持 `chatgpt.com`/`openai.com` 鉴权与对话锁死 `Auto-Proxy`。
- **桌面端屏蔽后台静默大流量更新器**：拦掉 `clients2.google.com`、`update.googleapis.com`、`optimizationguide-pa.googleapis.com`（Chrome 静默拉几 GB 本地模型/组件），避免不知不觉刷爆免费或有限流量。
- **平台差异红线**：
  - macOS / Windows / iOS 可安全拦截 `play.googleapis.com`；
  - **Android 严禁拦截 `play.googleapis.com`**，必须走 `Auto-Proxy`，否则 Google Play 商店无法登录与下载！

### Layer 2：防封号核心区（100% 锁死 `Auto-Proxy` 自建独享）
AI 平台封号或“本地区未开放”的核心诱因只有两个：**IP 被万人共享污染**，或 **登录验证 IP 与对话 API IP 分裂（风控跳变）**。因此以下 4 类域名**必须锁死在同一条纯净独享节点**：
1. **海外 AI 平台、IDE 与实时语音**：OpenAI / ChatGPT / Sora / **LiveKit 实时语音（`livekit.cloud`、`livekit.io`）**、Anthropic / Claude、Google / Gemini / DeepMind / Antigravity、xAI / Grok、Perplexity、Cursor、Windsurf、OpenRouter、ElevenLabs、Midjourney、Poe、Meta AI / Muse 等。
2. **身份认证与人机验证（极其容易漏配！）**：`auth0.com`、`challenges.cloudflare.com`、`turnstile.cloudflare.com`、`hcaptcha.com`、`arkoselabs.com`、`okta.com`、`recaptcha.net`。
3. **支付与跨境金融**：`stripe.com`、`paypal.com`、`wise.com`、`revolut.com`（防止支付风控触发锁卡/锁号）。
4. **高价值账号与密码库**：`google.com` / `gmail.com`、`proton.me`、`linkedin.com`、`cloudflare.com`、`notion.so`、`1password.com`、`bitwarden.com`。

### Layer 3：大流量缓冲池（`Bulk-Media`）
专门承接 YouTube、Google Drive / Photos、大文件下载等高耗流域名：
- **单核模式（默认，零依赖）**：`Bulk-Media -> Auto-Proxy`（全部走自建节点，最干净省心；配合服务端 PGA 内网与国内直连，日常 200GB/月足够）。
- **双池模式（可选，适合重度 4K 视频/大下载用户）**：把用户现有未到期商业机场中的**严格同区域健康节点**（例如主节点为美区时，**100% 仅保留美国节点**，严禁因为香港/日本/新加坡/韩国延迟低就私自混入，彻底杜绝跨区 IP 漂移）放进 `Bulk-Airport`，通过 `fallback: [Bulk-Airport, Auto-Proxy]` 接入 `Bulk-Media`——既省下自建机流量，又在机场到期或挂掉时无感切回自建，且**绝不污染 Layer 2 核心账号**。

### Layer 4：国内日常、银行 App 与大厂 CDN 直连（`DIRECT`）
- **必直连**：中国大陆网站与 IP（`GEOSITE,cn` / `GEOIP,CN`）、国内银行与支付、微信/飞书/钉钉/B站/网盘/音乐客户端进程、Apple / iCloud、Microsoft / Windows Update、Steam CN、国内大模型 API（DeepSeek / 阿里云 / 火山引擎 / 智谱 / 月之暗面 / 硅基流动等）以及 BT/P2P 进程（防海外 VPS 收到 DMCA 版权投诉封机！）。

---

## 三、桌面端 vs 移动端：为什么路由策略必须分化？

| 维度 | 桌面端（Mac / Windows · Clash Verge Rev） | 移动端（iOS / Android · 官方 `sing-box`） |
| :--- | :--- | :--- |
| **兜底策略** | **规则黑名单兜底**（`MATCH -> Overflow-Select`） | **严格白名单兜底**（`final: "direct"`） |
| **原因** | 桌面端开发者/办公常访问大量长尾海外文档、包管理源、学术站，用国内直连 + 海外兜底体验最顺滑。 | 手机 95% 流量是微信、支付宝、银行、外卖、导航、抖音。严格白名单确保**所有国内与银行 App 100% 不碰代理**，零耗电、零卡顿、零流量浪费，并彻底消除金融安全焦虑。 |
| **DNS 策略** | `fake-ip` + 国内 DoH（`223.5.5.5`）默认 + `googleapis.cn/google.cn` 强制走代理 DoH（`1.1.1.1`），杜绝 DNS 泄露与污染。 | 国内 DoH（`223.5.5.5`）为 `final`，仅白名单海外域名走代理 DoH（`1.1.1.1` via `Auto-Proxy`）。 |

---

## 四、轻适配指南（用户坚持用其他客户端时如何转换）

如果用户已经付费购买了 **Shadowrocket、Surge、Stash、Loon、v2rayN 或 Clash Party**，不需要强迫他换软件，Agent 按以下映射直接导出配置即可：

1. **所有客户端共享同一组服务端出站参数**（从 `~/.config/pure-egress/secrets.json` 读取，绝不导出 `private_key`）：
   - **VLESS-Reality**：`server=<host>`、`port=443`、`uuid=<uuid>`、`flow=xtls-rprx-vision`、`tls=true`、`sni=www.apple.com`、`fingerprint=chrome`、`reality.public_key=<public_key>`、`reality.short_id=<short_id>`。
   - **Hysteria2**：`server=<host>`、`port=443`、`password=<hy2_password>`、`sni=www.bing.com`、`alpn=h3`、`skip-cert-verify=true`（自签证书）。
2. **规则转换铁律**：
   - 桌面类（Clash Party / Stash / Surge Mac / v2rayN）：保持五层规则顺序，开启 TUN / 增强模式，阻断代理侧 `UDP:443`。
   - 手机类（Shadowrocket / Loon / Surge iOS）：同样优先采用“国内 + 银行直连、Layer 2 AI 与认证强锁自建节点”的策略，绝不让 AI 登录与对话落在不同出口。
3. **验证标准不变**：无论换成什么客户端，都必须跑通 `SKILL.md` Phase 4 的四项实测验收。
