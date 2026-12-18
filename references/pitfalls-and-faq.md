# 实战避坑手册、安全 FAQ 与可选进阶

---

## 一、实战高频踩坑清单（Agent 务必提前规避）

1. **GCP `gcloud compute ssh` 超时无响应**
   - **原因**：为了彻底防公网 22 端口暴力扫描，Track A 防火墙仅对 GCP IAP 网段放行 SSH。
   - **解法**：所有 `gcloud compute ssh` 和 `gcloud compute scp` **必须加上 `--tunnel-through-iap`**。
2. **`sing-box check` 报错找不到 `hy2.crt` / `hy2.key`**
   - **原因**：容器离线检查候选配置文件时未挂载证书目录。
   - **解法**：执行 `check` 时必须同时挂载 `-v /etc/sing-box:/etc/sing-box:ro`。
3. **Mihomo v1.19.33+（新版 Clash Verge Rev）报 `global-client-fingerprint` 无效**
   - **原因**：新版 Mihomo 移除了顶层 `global-client-fingerprint` 字段。
   - **解法**：删除顶层该字段，将 `client-fingerprint: chrome` 写在 `GCP-Reality`（`Pure-Reality`）节点内部（`templates/desktop-mihomo.yaml` 已原生适配）。
4. **安卓手机装完后 Google Play 商店打不开 / 无法更新 App**
   - **原因**：误把 Mac/iOS 用于省流的 `play.googleapis.com -> REJECT` 复制给了安卓机。
   - **解法**：用 `render_configs.py --mobile android` 生成安卓专属配置，它会自动保留 `play.googleapis.com` 走 `Auto-Proxy`，绝不拦截。
5. **GCP 错选 `PREMIUM` 网络层或 `pd-balanced` 硬盘导致莫名扣费**
   - **解法**：建机前后严格跑 `scripts/gcp_guard.sh precheck` 与 `verify`；且预算告警必须**取消勾选 `Promotions & others`**，只勾选 `Free tier`，确保 \$1 越界当天就能收到邮件提醒。
6. **GCP 90 天免费试用到期未点升级被停机**
   - **解法**：到期前在控制台点击「Upgrade / 升级到正式账号」，Always Free 免费额度会无缝延续，无需重搭。
7. **非 GCP VPS 误用 `169.254.169.254` DNS 或 `private.googleapis.com` 导致解析失败**
   - **原因**：`169.254.169.254` 与 `private.googleapis.com` 属于 GCP 内部网络能力，在普通第三方 VPS 上不可用。
   - **解法**：`render_configs.py init --provider vps` 会自动切换为公共 DNS（`1.1.1.1` / `8.8.8.8`）并移除 GCP PGA 重写规则，严禁跨 Track 混用服务端模板。
8. **Windows 宿主机无 `brew` / 无 AirDrop**
   - **解法**：Windows 上用 `winget` 或官网安装包安装 `gcloud` 与 Clash Verge Rev；传手机配置时用文件直传（微信文件传输助手/数据线）或 Agent 临时起一个存活 180 秒的局域网一次性 HTTP 服务（传完即关）。
9. **国内政务网站（如 `gsxt.gov.cn` 企业信用信息公示系统）打开卡死或报错**
   - **原因**：部分 `.gov.cn` 政务网站对代理出口或 Clash Fake-IP 敏感。
   - **解法**：默认模板已把 `+.gov.cn` 加入 `fake-ip-filter`、`nameserver-policy`（国内 DoH）以及 Layer 0 最高优先级 `DIRECT`；如遇其他国内特殊行业网站异常，按同一方式加白名单直连即可。
10. **ChatGPT / Codex 桌面端更新极慢（几十 KiB/s）或实时语音（LiveKit/WebRTC）提示“连接不良”**
    - **原因**：① `oaistatic.com` 走代理侧 `UDP:443` 触发 QUIC-over-TCP 拥塞；② 实时语音依赖 `livekit.cloud` / `livekit.io` 未走主节点；③ 部分公司/家庭普通电信 163 宽带晚高峰对海外直连存在高丢包（此时属物理链路丢包，可用 `doctor.sh` 对比本地直连丢包率快速区分）。
    - **解法**：默认模板已阻断 `oaistatic.com`/`oaiusercontent.com` 的代理侧 `UDP:443`、将 `persistent.oaistatic.com` 大包分流至 `Bulk-Media`，并把 `livekit.cloud`/`livekit.io` 锁入 `Auto-Proxy`。
11. **Clash Verge Rev 自动升级后断网，或切换网络（Wi-Fi ↔ 有线 / 休眠唤醒）后报 `tls handshake eof`**
    - **原因**：① Clash Verge Rev 升级主版本后，后台系统服务常进入 **`Service is NeedsReinstall`** 状态导致内核停摆；② 跨网段切换或休眠唤醒后，旧 Fake-IP / DNS 缓存与僵死连接池未及时清空。
    - **解法**：① 升级 Clash Verge Rev 后若断网，打开「设置 → 服务模式」点一次**重新安装服务**；② 切网后偶尔断流时，在 Clash Verge 中清空 Fake-IP/DNS 缓存并断开旧连接（或重启核心）即可秒恢复。
12. **纯中国大陆内网“无梯冷启动”怎么下 Clash Verge Rev？**
    - **解法**：如果是 Track B / C 用户且本机完全没有旧梯子导致 GitHub 下载慢，拿到海外 VPS SSH 后，Agent 可先临时建立一条一次性本地隧道（`ssh -N -D 127.0.0.1:10808 <user>@<vps>`）仅用于从官方渠道拉取客户端安装包，装完立刻关闭临时隧道，无需依赖任何第三方野机场。
13. **激活 GCP 结算时弹出红色横幅要求“至少支付 JP¥5,000 预付款”，或纠结“账号是日本区要不要改成美国区”**
    - **原因**：① 结算资料国家（如日本）与借记卡/风控叠加，触发了 GCP 强制预付费门槛（该笔钱充入云余额，通常不原路退款）；② 很多人误以为账号必须改美区才能开美国免费机。
    - **解法**：① **遇到预付款红框立刻停手、不要点立即支付**，直接改走 Track C（支持支付宝/微信的独立海外 VPS），也无需专门去办虚拟卡；② 免费服务器机房（`us-west1` 等美国三区）与 Google 账号/结算国家互不绑定，不要为了建服务器盲目改动主账号地区与支付资料。

---

## 二、普通用户最常问的安全与隐私 FAQ（大白话版）

### Q1：手机上装了这套自建代理，银行 App、微信、支付宝安全吗？
**比市面上任何第三方商业 VPN/机场都安全得多，原因有两层**：
1. **银行与国内 App 压根不走这条线路**：手机端采用的是**严格白名单模式（`final: direct`）**，只有访问 ChatGPT、Gemini、Claude、Google、YouTube、GitHub 等明确列出的海外站点时才走你的服务器；银行、支付宝、微信、淘宝、抖音 100% 走你原本的手机运营商/Wi-Fi 原生直连。
2. **就算走代理的流量，也只经过你自己的服务器**：商业机场的节点归陌生商家控制，且往往几百上千人共享；自建方案服务器在你自己名下、密钥只保存在你本机、且全程端到端 TLS 加密，没有第三方中间人能窥探。

### Q2：为什么这套方案能解决 AI 提示“本地区未开放”或容易封号？
绝大多数 AI 封号与地区拦截，是因为**商业机场 IP 被成百上千人共用、触发了风控黑名单**，或者**登录验证走 A 地区、对话 API 走 B 地区**。本方案为你提供**单人独享纯净出口**，并把 AI 网站 + 登录验证码（Auth0/Cloudflare/reCAPTCHA）+ 支付页面 100% 锁死在同一出口，彻底消除风控分裂。

### Q3：如果别人收我几百块“代搭”呢？自己弄难不难？
**完全没必要花冤枉钱，也不要把自己的云账号/银行卡交给陌生人代搭。** 这套 Skill 的目的就是让你的 AI Agent 替你干完所有技术活，你本人只需要在登录、绑卡、点授权时配合点几下即可，所有账号和密钥都牢牢掌握在你自己手里。

### Q4：合法合规与免责边界是什么？
本项目为技术中性的个人云端网络代理与智能分流配置方法论，**仅限个人学习、科研与合法合规的跨区域网络开发自用**。请严格遵守所在地法律法规及所选云服务商的服务条款（ToS）；**严禁将本方案用于任何商业代搭、节点转售、多人共享分发或违法违规用途**。

---

## 三、可选进阶思路（默认不启用，保持零域名零负担）

当前零域名方案已 100% 完整可用。若你未来自己买了个人域名并托管在免费 Cloudflare 上，可再让 Agent 按需扩展：
1. **私人加密远程订阅（Cloudflare Workers + KV）**：多台设备自动定时拉取最新规则，改一次规则全端生效；
2. **个人流量与纯净度巡检看板**：定时上报服务器出站统计与 AI 出口探活结果，并在网页端查看月度余量趋势。
