<div align="right">
  <a href="ROADMAP.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ROADMAP.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ROADMAP.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# 项目路线图 — hoangducdt-dot（dotfiles + 安装器）

> - 工作方式、文档阅读方式、大小限制：`AGENTS.md`。新项模板：`docs/_TEMPLATE.md`。
> - `[ ]` 表示未完成。完成并测试通过后标记 `[x]`，并把该行移到 `docs/DONE.md`；日志写在该项的文件中。
> - `CRITICAL`/`HIGH`/`MEDIUM`/`LOW` 标签按 `docs/4.3-pre-release-audit.md`；从高到低处理。不要给旧项重新编号。

---

## 1. 核心架构与系统安装（Shell / Installer）

- [ ] `5.15` `HIGH` Sell 的登录界面取代 SDDM（已在虚拟机和实体机上试过；还剩发布）→ `docs/5.15-sell-login-screen.Zh.md`
- [ ] `5.14` `LOW` Qt 应用外观：比较 `gtk3`、`xdgdesktopportal`、`qt6ct`，让 Sell 的文件选择器也出现在 Qt 应用中 → `docs/5.14-qt-platform-theme.Zh.md`
- [ ] `4.44` `LOW` 采用 agent-kit 模板（还剩移除旧的 git-guard）→ `docs/4.44-agent-kit.Zh.md`

## 2. Niri 配置与 Wayland 会话（Dotfiles）

- *（无进行中的工作——已完成：`docs/DONE.md`）*

## 3. Quickshell 界面（Shell UI 与模块）

- *（无进行中的工作——已完成：`docs/DONE.md`）*

## 4. 审计修复

- *（无进行中的工作——已完成：`docs/DONE.md`）*

## 5. 优化与发布前审核

- *（审计 `4.3` / 第 6 轮（shell + 共同部分的修复：`4.30*`）+ 历史重置 `4.3.1`（已完成，在 shell 仓库）：`../hoangducdt-sell/ROADMAP.Zh.md`）*
