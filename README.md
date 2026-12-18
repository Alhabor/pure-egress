# pure-egress

> **让你的 AI 助手替你全自动搭好一套「个人独享、稳定干净」的海外网络环境。**  
> 适配 **WorkBuddy、Antigravity、Codex、Claude Code** —— 你不需要懂任何代码或网络知识，只需要在必须由你本人点确认的地方配合几下。

---

## 一、它能帮你解决什么问题？

- **告别“本地区未开放”和动不动封号**：不再和成百上千人挤同一条公共线路，拥有一条只属于你自己的纯净海外通道，让 ChatGPT、Gemini、Claude、Muse 等 AI 工具稳定流畅。
- **平时上网、用银行 App 互不干扰**：手机和电脑都会做好智能分流——微信、支付宝、银行、淘宝、政务网全部走你原本的国内网络，既不卡顿也不经过外部服务器。
- **全程由 AI 代劳，省心且安全**：不用花几百块钱找陌生人代搭，也不用把账号密码交给别人；所有钥匙只保存在你自己的电脑上。

---

## 二、怎么开始？（3 步搞定）

### 第 1 步：把 `pure-egress` 装进你正在用的 AI 助手

- **如果你用的是 WorkBuddy（桌面端）**：
  1. 下载本仓库 Releases 里的 **`pure-egress-skill.zip`** 压缩包（不用解压）；
  2. 打开 WorkBuddy，点左侧的 **「技能中心」**（或「专家·技能·连接器」）；
  3. 点 **「导入本地技能 / 上传技能」**，选中刚才下载的 `.zip` 文件即可。
- **如果你用的是 Antigravity / Codex / Claude Code**：
  - 直接在聊天框里把下面这句话发给你的助手，让它自己装好就行：
    > 「帮我安装这个技能仓库：`https://github.com/Alhabor/pure-egress`」
  - *(如果你熟悉终端命令，也可以用页面底部「开发者说明」里的命令行一键安装。)*

### 第 2 步：把下面这句话原样复制发给你的 AI 助手

> **「使用 `pure-egress` 帮我从头到尾搭好一套个人独享的干净海外网络。凡是你能自动安装的软件、准备好的服务器、写好的配置和测试，全部帮我做好；只有在必须由我本人点登录、确认、输密码或点允许的地方，再一步一步告诉我点哪里，尽量用直观的按钮名称说明。」**

### 第 3 步：跟着助手提示配合 3～4 次点击

整个过程中，你大概只需要做这几件事（每一步助手都会按屏幕按钮一步一步提醒你）：
1. **做 3 道日常选择题**：选免费方案还是帮你挑一台海外服务器、勾选要用的电脑/手机设备；
2. **登录账号与开启防扣费提醒**（如果选免费 Google 云方案，会在网页上点一次 1 美元邮件提醒，彻底放心）；
3. **在电脑上输一次开机解锁密码**（允许软件开启系统级加速）；
4. **如果也要配手机**：下载官方免费软件，点一下“允许”并刷脸/确认即可。

搭好之后，平时想检查状态或剩余流量，只要跟助手说一句：
> **「用 `pure-egress` 帮我体检一下网络和流量。」**

---

## 三、3 种服务器方式，按你的情况自由选

开始时助手会让你 3 选 1，不用提前纠结：

| 方式 | 适合谁 | 费用预期 |
| :--- | :--- | :--- |
| **方式一 · 用自己的 Google 账号开免费美国节点** | 普通 Google 账号和 Pro/Ultra 会员都能用；推荐有实体外币信用卡做验证（部分借记卡可尝试但易触发预付款）、平时不大量下 4K 视频 | 按安全配置平时 **\$0/月**（会带你设好 **\$1 / \$5 / \$10 邮件提醒**；若触发预付款红框可随时一键切到方式二） |
| **方式二 · 让助手按当下行情帮你挑一台服务器** | 没有实体外币信用卡、不想绑 Google 卡、想要日本/新加坡/更大流量、或需要用 **支付宝/微信** 付款 | 按你自己的预算选（通常每年几十到几百元，无任何推广返利链接） |
| **方式三 · 用你手里已有的海外服务器** | 自己本来就有现成的海外云主机 | 直接复用，无需新花钱 |

支持按需选择任意组合的设备：**苹果电脑（Mac）、Windows 电脑、苹果手机（iPhone/iPad）、安卓手机**，没有的设备直接跳过，绝不强行要求。

---

## 四、你可能最关心的 3 个问题

### 1. 手机装完之后，银行 App、微信、支付宝安全吗？
**安全，而且比市面上买来的商业加速软件更安全。**
- 手机端只对明确列出的海外网站与 AI 软件走加速，**国内银行、支付宝、微信、淘宝、政务网 100% 走你手机原本的网络，压根不经过你的服务器**；
- 就算走加速的海外流量，也只经过你自己名下的独立服务器，没有陌生商家中间人。

### 2. 选 Google 免费方案，真的不会偷偷扣大钱吗？
助手在建服务器前后会自动做 5 项免费规则核对，并带你把 Google 官方的 **1 美元邮件预警** 设好（同时把容易遮挡提醒的促销赠金勾选项取消）。  
**需要提前说明的是**：云厂商的免费规则与地区流量政策以官方实时账单为准，且邮件提醒只发通知、不会自动关机；建议第一个月顺手看一眼账单，一旦收到 1 美元提醒邮件，随时找助手处理即可把风险控制在几块钱以内。

### 3. 手机端一定要用苹果手机吗？需要花钱买 App 吗？
**都不需要。** 苹果手机（iPhone/iPad）和安卓手机都原生完整支持，不需要为了用 AI 专门买苹果手机；电脑端与手机端默认全部使用免费开源或官方免费的客户端软件。如果你以前已经花钱买过其他顺手的软件，直接告诉助手，它也可以按同样的分流原则帮你转换过去。

### 4. 没有实体外币信用卡，或者激活 Google 免费试用时弹出“要求先交预付款”怎么办？
部分国内银行的外币借记卡或特定结算地区（如日区）在激活 Google Cloud 结算时，可能会弹出要求先付一笔一次性预付款（例如 JP¥5,000）的红色提示。**遇到这种情况请直接停下来，不要点支付**（预付款通常无法原路退回卡里），也没必要专门去办虚拟卡——直接告诉助手切换成 **方式二**，按你的预算挑一台支持支付宝/微信的独立海外服务器，同样全程自动搭好。

---

<details>
<summary><strong>给开发者与进阶用户：技术架构、CLI 安装与设计边界（点此展开）</strong></summary>

### 设计哲学与甜点区边界
本项目将个人自建代理经验抽象为「6 条不变方法论 + 80/20 甜点区实现」，刻意保持克制：
- **核心引擎**：锁版本单容器 `ghcr.io/sagernet/sing-box:v1.14.6`，443 同端口双栈（VLESS+XTLS-Vision+Reality TCP 主力 + Hysteria2 UDP 备选），零域名依赖；`BBR + 真 fq + 384M zram` 自动适配 Debian 12 / Ubuntu 22.04+ 默认网卡。
- **零密钥入上下文**：[scripts/render_configs.py](./scripts/render_configs.py) 基于纯 Python 3 标准库（零 pip 依赖），通过管道写入 `0600` 本地凭据、程序化断言客户端配置无私钥残留，并内置 `serve-once` 一次性局域网临时传输。
- **五层防封号分流**：桌面端统一 Clash Verge Rev（Mihomo v1.19.33+），移动端统一官方 `sing-box` 严格白名单（`final: direct`），内置 `.gov.cn` 绕过 Fake-IP、`oaistatic` QUIC 拦截与大包分流、`livekit` 实时语音路由、安卓自动放行 `play.googleapis.com`、按需探测 Tailscale。
- **刻意不做（Non-Goals）**：不部署 3X-UI / S-UI 等重型面板；不做链式家宽代理、中转机、OpenWrt 软路由、多人共享计费；不堆叠冷门协议；不代填银行卡或绕过 CAPTCHA。相关需求建议使用 `CatEacc/vps-singbox-runbook`、`Hankxuezhang/vps-reality-deploy`、`free-dam-man/homeline-residential-exit-skill` 或 `cqc0101/openwrt-proxy-skills`。

### 命令行安装与本地打包
```bash
# CLI 一键安装（发布至 GitHub 后替换为你的用户名）
npx skills add Alhabor/pure-egress

# 或手动克隆到对应技能目录
git clone https://github.com/Alhabor/pure-egress.git ~/.agents/skills/pure-egress   # Antigravity / Codex
git clone https://github.com/Alhabor/pure-egress.git ~/.claude/skills/pure-egress   # Claude Code

# 打包 WorkBuddy / 通用技能包 ZIP（输出到 dist/pure-egress-skill.zip）
bash scripts/package_zip.sh
```

### 仓库结构
```text
pure-egress/
├── README.md                          # 人类入口（零术语）+ 折叠技术说明
├── SKILL.md                           # Agent 主入口（精简状态机与六条铁律）
├── LICENSE                            # MIT
├── references/
│   ├── user-handoff-scripts.md        # 逐按钮级人机协作话术剧本
│   ├── methodology.md                 # 五层防封号分流哲学与非标客户端适配原则
│   ├── gcp-free-tier.md               # Track A：GCP Always Free 红线、PGA 与预算护栏
│   ├── vps-selection-guide.md         # Track C：实时选机 7 条硬标准与 24h 验货闸门
│   └── pitfalls-and-faq.md            # 实战踩坑清单与安全 FAQ
├── templates/
│   ├── server-singbox.json            # 锁版本 sing-box v1.14.6 双栈模板
│   ├── desktop-mihomo.yaml            # Mac / Windows Clash Verge Rev 统一模板
│   └── mobile-singbox.json            # iOS / Android 官方 sing-box 白名单模板
└── scripts/
    ├── server_bootstrap.sh            # Debian 12 / Ubuntu 22.04+ 幂等调优与初始化
    ├── render_configs.py              # 零依赖 Python 密钥/渲染/serve-once 传文件工具
    ├── gcp_guard.sh                   # GCP Always Free 建机前预检 + 建机后只读审计
    ├── doctor.sh                      # 日常只读体检（红线 + 容器 + 4 项纯净度探活）
    └── package_zip.sh                 # 一键生成 WorkBuddy / 通用技能包 ZIP
```

</details>

---

## 五、免责声明与开源协议

本项目基于 **MIT License** 开源，仅作为云主机网络配置、加密隧道与智能分流的技术方法论与自动化工具，**仅供个人学习、科研与合法合规自用**。使用者须自行遵守所在地法律法规及所选云服务商的服务条款（ToS），并自行承担账号合规与云资源费用风险。**严禁将本项目用于商业代搭、节点转售、多人共享分发或任何违法违规用途。**
