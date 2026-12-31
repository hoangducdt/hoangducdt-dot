<div align="right">
  <a href="DONE.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="DONE.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="DONE.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot（dotfiles + 安装器）— 已完成

> 已完成并通过测试的工作，从 `ROADMAP.md` 移到这里（结构相同）。开始新工作时无需阅读；
> 每项工作的日志在它自己的 `docs/X.Y-*.md` 文件中。未完成的工作：`../ROADMAP.md`。

---

## 1. 核心架构与系统安装（Shell / 安装器）

- [x] `1.1` 结构、引擎与通用工具函数 → `docs/1.1-core-utils.md`
- [x] `1.2` 安装器：界面、TUI、安装前检查 → `docs/1.2-deps-check.md`
- [x] `1.3` Dotfiles 符号链接与安全的备份/回滚 → `docs/1.3-symlink-rollback.md`
- [x] `1.4` 引擎：错误不被吞掉、干净停止、不挂起 → `docs/1.4-engine-errors.md`
- [x] `1.5` 从 Internet 下载的代码不在 sudo 票据下运行 → `docs/1.5-supply-chain.md`
- [x] `1.6` 高风险模块：ollama、磁盘、有线网络 → `docs/1.6-risky-modules.md`

## 2. Niri 配置与 Wayland 会话（Dotfiles）

- [x] `2.1` Niri 的输入、快捷键与基础布局配置 → `docs/2.1-niri-base.md`
- [x] `2.2` 自启动、polkit、portal 与越南语输入法 → `docs/2.2-session-services.md`
- [x] `2.3` GPU 兼容（AMD/NVIDIA/Intel、混合）与显示器 → `docs/2.3-display-gpu.md`

## 3. Quickshell 界面（Shell UI 与模块）

- [x] `3.1` Quickshell shell（hoangducdt-sell 仓库）→ `docs/3.1-qs-bar-core.md`

## 4. 优化与发布前检验

- [x] `4.1` 分离核心配置与个人定制（Local Overrides）→ `docs/4.1-local-overrides.md`
- [x] `4.2` 安装文档、快捷键与故障排查 → `docs/4.2-docs-onboarding.md`
- [x] `4.3` 发布前审计 — 5 位独立评审 → `docs/4.3-pre-release-audit.md`
- [x] `4.4` CI：按 SHA 固定 action → `docs/4.4-ci-pinning.md`
- [x] `4.5` 在新机器上真实安装（2026-12-03：18/18 个模块，另一台机器上的 mDNS，失败部分的重试按钮）→ `docs/4.5-real-install.md`
- [x] `4.5.1` 第一次真实安装的错误：磁盘、Steam、Ollama、进程、日志 → `docs/4.5.1-real-install-fixes.md`
- [x] `4.5.2` 第二次真实安装的错误：密钥库（XDG_CURRENT_DESKTOP niri:GNOME）→ `docs/4.5.2-real-install-2-fixes.md`
- [x] `4.8` 提交署用户的名，云端机器上也一样（git-guard）→ `docs/4.8-git-guard.md`
- [x] `4.9` OneDrive：安装完成后 OneDriveGUI 中就有配置文件 → `docs/4.9-onedrive-profile.md`
- [x] `4.10` 保留安装时所选的选项，供之后运行的脚本使用 → `docs/4.10-keep-picks.md`
- [x] `4.11` 重装时 Ollama 复用旧的模型库 → `docs/4.11-ollama-models-store.md`
- [x] `4.2.1` 4.2 遗留的小型代码工作 → `docs/4.2.1-small-code-leftovers.md`
- [x] `5.3` 安装界面中软件名称前的应用图标（2026-12-03）→ `docs/5.3-app-icons.md`
- [x] `5.4` 用 Nautilus 打开文件夹 + 将 XDG 文件夹固定在侧边栏顶部（2026-12-04）→ `docs/5.4-nautilus-folders.md`
- [x] `5.2` `--doctor` 命令：检查清单 + 汇总日志警告（2026-12-03）→ `docs/5.2-doctor.md`
- [x] `5.1` 新版 shell 无法启动时更新自动回滚 + `--rollback`（2026-12-03）→ `docs/5.1-update-rollback.md`
- [x] `4.12` 第 3 轮审计的修复（安装器）— HIGH、MEDIUM、LOW 于 2026-12-05 完成 → `docs/4.12-audit3-fixes.md`
- [x] `4.7` 其余的稳健性、安全与性能改进（2026-12-05 完成）→ `docs/4.7-hardening.md`
- [x] `5.0` 安装器功能提议 — A/B/C 全部选定（2026-12-05）→ `5.5`、`5.6`、`5.7`
- [x] `5.5` 安装器：可靠与恢复 — 快照、--resume、flock、preflight、日志、镜像…（2026-12-05）→ `docs/5.5-reliability.md`
- [x] `5.6` 安装器：应该有 — --update 预览、--config、--report、.pacnew、NVIDIA 挂起、打印机、语言/时间、笔记本合盖…（2026-12-05）→ `docs/5.6-installer-extras.md`
- [x] `5.7` 安装器：可以加 — --uninstall、--repair、--version/CHANGELOG、restic 备份、Secure Boot、LTS 内核、虚拟机、时间、完成时的截图…（2026-12-05）→ `docs/5.7-installer-optional.md`
- [x] `4.13` 全新安装后的错误：绝不让用户自己构建 quickshell（安装时及 Qt 更新后自动构建；不再 `sudo -k`）；OneDrive 的 `drive_id` 为空（2026-12-05）→ `docs/4.13-clean-install-fixes.md`
- [x] `4.14` 第 4 轮审计的修复 — dot：CRITICAL 构建 quickshell 的 root 服务 + MEDIUM（2026-12-05）→ `docs/4.14-audit4-fixes.md`
- [x] `4.14.1` 第 4 轮审计 — dot LOW（2026-12-05）→ `docs/4.14.1-audit4-low.md`
- [x] `4.15` `HIGH` AUR 包在单独的 TTY 中构建（用不到 sudo 票据），安装器对构建好的包执行 `pacman -U` — 11/11 个包已真实验证（2026-12-06）→ `docs/4.15-aur-no-sudo-ticket.md`
- [x] `4.16` `MEDIUM` 修复 2026-12-05 调查中发现的问题：SDDM helper 从 root 所有的副本运行、Node 22 测试命令、以 root 运行时的测试（2026-12-06）→ `docs/4.16-survey-fixes.md`
- [x] `5.8` 可选的 KDE Connect 模块：端口 1714–1764 仅限私有网络，登录时启动守护进程（2026-12-06）→ `docs/5.8-kdeconnect.md`
- [x] `5.9` 面向社区发布：README 截图/GIF、tag `v1.0.0` + CHANGELOG + Release、Discussions（2026-12-15）→ `docs/5.9-community-release.md`
- [x] `5.10` 面向 2026-12-14 shell 功能批次的安装器部分：plocate 数据库 + `plocate-updatedb.timer`（`@` 文件搜索），检测到读取器时指纹模块安装 `fprintd`（2026-12-14，未在真机验证）→ `docs/5.10-sell-batch-support.md`
- [x] `5.11` OneDrive：仅保留 shell 内置的 OneDrive — OneDrive 模块安装 shell 的 `onedrive` 组，移除对旧客户端、OneDriveGUI 和 rclone 的支持，并在已安装旧版的机器上禁用它们（2026-12-19，尚未通过实际安装验证）→ `docs/5.11-sell-onedrive.md`
- [x] `5.12` 安装程序中的 Docker 部分：选择数据文件夹，在挂载磁盘后运行（2026-12-25；代码 + 测试，尚未真实安装）→ `docs/5.12-docker-part.Zh.md`
- [x] `5.13` 安装程序跟上 shell 自带的应用：移除已有应用取代的软件包、PNG 用 shell 打开、`sell-drive`（2026-12-31；真机全新安装） → `docs/5.13-follow-sell-apps.Zh.md`
- [x] `4.17` 语言规则 + 三个版本同步的文档 — 共同工作，日志在 shell 仓库（2026-12-06）→ `../hoangducdt-sell/docs/4.23-three-languages.md`
- [x] `4.18` 安装前检查系统：报告所有缺失项（CachyOS、内核、limine、btrfs、snapper、niri ≥ 26.04），不半途安装（2026-12-06）→ `docs/4.18-preflight-system.md`
- [x] `4.19` 移除终端/zsh/yay 与更改登录 shell 变为可选项，默认保持不变（2026-12-06）→ `docs/4.19-optional-removals.md`
- [x] `4.20` 构建 AUR 软件包前审阅 PKGBUILD（`--aur-review`、`AUR_REVIEW=yes`，包括 shell 的 AUR 软件包）（2026-12-06）→ `docs/4.20-aur-review.md`
- [x] `4.21` 固定 Quickshell 0.3.2（`QS_PIN`、`IgnorePkg`）（2026-12-06）→ `docs/4.21-quickshell-pin.md`
- [x] `4.24` 将安装程序与其他外壳搭配使用：外壳部分为可选，缺少外壳时 `--update`/`--doctor`/登录界面不会出错（2026-12-06）→ `docs/4.24-other-shell.md`
- [x] `4.25` 安装时选择 Quickshell 版本：发布版或 `quickshell-git`（`QS_BUILD`），分两步切换软件包（2026-12-06）→ `docs/4.25-quickshell-build-choice.md`
- [x] `4.26` 安装前系统上的更改列表（`--plan`，两种界面中的框）+ 安装 → `--restore` 往返测试（2026-12-06）→ `docs/4.26-system-changes-plan.md`
- [x] `4.27` 审阅 AUR 的 PKGBUILD：首次安装时询问（回车 = 是）（2026-12-06）→ `docs/4.27-aur-review-ask.md`
- [x] `4.23` SDDM 崩溃超过启动限制 → tty1 上的文字登录（drop-in `OnFailure=getty@tty1`），已在虚拟机上检查（2026-12-06）→ `docs/4.23-sddm-tty-fallback.md`
- [x] `4.22` 在干净的 CachyOS 虚拟机上真实检查“社区就绪”这一批改动，包括图形界面 — 发现并修复 11 个错误，干净重装 9/9 个部分用时 625 秒（2026-12-06）→ `docs/4.22-community-vm-check.md`
- [x] `4.28` 第 5 轮审计修复——安装器：10 个 HIGH（未推送的私有 `.pyc`、`--restore`、AUR 审阅、更新、壁纸、游戏、pacman 锁、后台构建、doctor、备份）（2026-12-07）→ `docs/4.28-audit5-fixes.md`
- [x] `4.28.1` 第 5 轮审计修复——安装器：16 个 MEDIUM/LOW（last-run、pacman 锁、测试虚拟机、按所选语言显示的消息、Ollama、OneDrive、Qt hook、重新构建的软件包、试运行日志、README/CHANGELOG、窄窗口）（2026-12-07）→ `docs/4.28.1-audit5-medium-low.md`
- [x] `4.29` 在安装界面中审阅 AUR 的 PKGBUILD — 基础部分：`aur-review.sh --gui-*`，用窗口安装时不在 TTY 上询问（2026-12-07）→ `docs/4.29-aur-review-gui.md`
- [x] `4.29.1` 在安装界面中审阅 AUR 的 PKGBUILD — “摘要”页上的框：阅读 / 批准 / 不批准（2026-12-07）→ `docs/4.29.1-aur-review-gui-ui.md`
- [x] `4.31` 第 6 轮审计修复 — 安装器（Steam 正在运行却报告 ok、文字界面应用已保存的选择而非显示的值、`options.env` 的 `eval`、`--restore` 清单、字体总是"缺失"、`--doctor` 误报）（2026-12-10）→ `docs/4.31-audit6-fixes.md`
- [x] `4.35` 修复第 9 轮审计问题——安装程序（安装程序从仅 root 可写的副本运行、`untrusted` 杀掉遗留进程、git 忽略用户配置、外壳安装程序来自 root 自己获取的 commit、.NET PATH、AurReview 记住“不审阅”）（2026-12-15，测试先失败；尚未在真机上验证）→ `docs/4.35-audit9-fixes.md`
- [x] `4.36` 第 10 次审核修复 — 安装器：HIGH 3、MEDIUM 5、LOW 4（Qt 钩子、未识别 GPU 时的 Vulkan、.NET、预检、首次登录自启动、LocalSend ufw、`untrusted` 中断、`dot_seal`）（2026-12-17，测试先失败；本机跑完全部 CI 检查） → `docs/4.36-audit10-fixes.Zh.md`
- [x] `4.37` 第 11 轮审计修复——安装程序：HIGH、MEDIUM、LOW（经 systemd-resolved 的 DNS、git-guard、CI npm、RGB 的 I2C 访问、OneDrive 登录步骤…）（2026-12-20，测试先失败；本机跑完全部 CI 检查） → `docs/4.37-audit11-fixes.Zh.md`
- [x] `4.38` 第 12 次审计修复——安装器：HIGH 2、MEDIUM 8、LOW 10（root 不运行主文件夹中的文件、.NET SDK、更新时外壳的新软件包、`--repair --set`…）（2026-12-22） → `docs/4.38-audit12-fixes.Zh.md`
- [x] `4.43` `HIGH` v1.0.5 之前的四方审查 — 安装器部分（壁纸、复制型 home 文件）（2026-12-31；真机全新安装，真实更新未验证） → `docs/4.43-review-v105.Zh.md`
- [x] `4.42` `HIGH` 修复仓库工具：`comments.js` 卡死并破坏代码、git-guard 启用其他仓库的 hook、Windows clone 中 hook 损坏（2026-12-27，有测试）→ `docs/4.42-repo-tool-fixes.Zh.md`
- [x] `4.41` 多 agent 讨论室（`scripts/agent-room`）与多个会话协作的规则（2026-12-27，有测试）→ `docs/4.41-agent-room.Zh.md`
- [x] `4.40` 第 14 次审计修复——安装器的 Docker 部分：HIGH 1、MEDIUM 6、LOW 3（`--restore` 可移除 Docker unit 并说明数据位置、标记文件为链接、再次运行不再误报、`docker-buildx`…）（2026-12-25，有测试） → `docs/4.40-audit14-fixes.Zh.md`
- [x] `4.39` 第 13 次审计修复——安装器：HIGH 5、MEDIUM 4、LOW 11（`fstab` 末尾无换行、用户自己在 `~/Pictures` 的 git 仓库、取消选择 Docker 仍启用、`--restore` 保留后来的更改…）（2026-12-23，有测试） → `docs/4.39-audit13-fixes.Zh.md`
- [x] `4.34` 修复第 8 轮审计问题——安装程序（“安装”按钮被锁定、主目录中的程序在持有 sudo 票据的 TTY 上运行、PATH、.NET、Antigravity、fprintd 总是被安装）（2026-12-15，测试先失败）→ `docs/4.34-audit8-fixes.md`
- [x] `4.33` 修复第 7 轮审计问题——安装程序 `HIGH`（下载失败时 Claude 仍显示 ✓、指纹读取器）+ tag / Release `v1.0.0`（2026-12-15）→ `docs/4.33-audit7-fixes.md`
