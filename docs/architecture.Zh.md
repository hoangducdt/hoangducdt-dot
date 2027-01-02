<div align="right">
  <a href="architecture.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="architecture.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="architecture.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# 架构 — hoangducdt-dot

安装器的运行流程。查找文档或代码目录：`AGENTS.md` 中的查找表。
Shell：`../hoangducdt-sell`（独立仓库，由 `modules/20-sell.sh` 安装；此处测试只检查与它的接口）。

## 安装流程

```mermaid
flowchart TD
    A["用户在 TTY 上运行 install.sh"] --> B["sudo -v，保持 sudo 会话"]
    B --> SEAL["lib/trust.sh dot_seal：把安装程序复制到 /run（仅 root 可写），从那里继续运行；下载的代码通过 untrusted / ugit 运行"]
    SEAL --> PF["lib/preflight.sh：有网络？机器、目标系统（CachyOS、niri ≥ 26.04）？机器已有桌面？"]
    PF -->|"有 ✗ 行"| STOP["停止，尚未安装任何东西"]
    PF --> C["pacman -Syu + 最小组件：cage、quickshell、字体、paru"]
    C --> D{"界面在 15 秒内启动？"}
    D -->|是| E["cage 中的 installer/：选择模块 + 选项"]
    BR["install.sh 临时挂载未挂载的磁盘（只读，$RUN/drives）"] -->|"drives.list"| E
    E -->|"drives.js：临时位置 ≠ 已挂载；位于未挂载磁盘上的文件夹 → 禁止安装"| E
    D -->|否| F["lib/tui.sh：文字选择"]
    AQ["首次：审阅 AUR 的 PKGBUILD？（TTY）→ aur-review.sh"] --> F
    AR["AurReview.qml（摘要）：aur-review.sh --gui-list/fetch/show/approve"] -->|"阅读 · 批准"| E
    PLAN["engine/run.sh --plan → lib/plan.sh：将更改的文件、服务、用户组…"] -->|"框：系统上的更改"| E
    PLAN --> F
    E -->|FIFO select| G["engine/run.sh --run ids"]
    F --> G
    CFG["config.env + lib/config.sh"] --> G
    DET["lib/detect.sh：GPU、笔记本/台式机"] --> G
    G --> H["modules/NN-*.sh 按数字顺序"]
    H --> COM["lib/common.sh：as_root、pkg_install、backup、link_home"]
    PK["packages/*.txt"] --> COM
    REV["install.sh --aur-review / “摘要”页：aur-approved.tsv"] -->|"AUR_REVIEW=yes：只构建已审阅的软件包"| COM
    COM -->|"--dry-run：只打印"| LOG
    COM --> SYS["系统：pacman/paru 软件包、systemd 服务、Sell 登录界面、fstab、DNS"]
    COM --> HOME["~ ：来自 home/ 的符号链接（home.copy：复制），旧版本已备份"]
    COM --> MAN["$BACKUP/manifest.tsv"]
    MAN -->|"install.sh --restore / --uninstall"| RST["scripts/restore.sh：撤销"]
    UPD["install.sh --update → lib/update.sh：快照 → sell,home → 试运行 shell"] -->|"shell 无法启动 / --rollback"| RST
    COM --> SELL["../hoangducdt-sell：shell qs -c hoangducdt"]
    H -->|"stdout → tee ~/.local/state/hoangducdt-dot/logs → lines：重绘的行 → @status"| LOG["FIFO events → installer/ 显示 · 日志（~/.local/state/hoangducdt-dot）"]
    G -->|"@done ok/fail"| LOG
```
