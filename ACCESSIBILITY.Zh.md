<div align="right">
  <a href="ACCESSIBILITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ACCESSIBILITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ACCESSIBILITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# 无障碍 — Hoàng Đức Dot

## 目标

让每个人都能完成安装：如果图形界面不适合你，仍可以用文本界面或配置文件安装。本项目**尚未**经过独立的无障碍审查，
也不声明符合任何标准。

本文档说明的是**安装程序**。安装后 shell 的无障碍功能（大字体、高对比度、减少动态效果、Orca、放大镜……）见：
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/blob/main/ACCESSIBILITY.Zh.md)。

## 已支持

- **文本界面**（`install.sh --tui`）：输入数字开关各个部分，用键盘回答每个选项，不需要鼠标。
- **无人值守安装**（`install.sh --config <文件>` 或 `--all`）：事先在文本文件中准备好选择。
- **预览**（`--dry-run`、`--plan`）：以文本列出将要更改的内容，不做任何更改。
- **纯文本日志**位于 `~/.local/state/hoangducdt-dot/logs/`，可用你习惯的工具阅读。
- **三种语言**：越南语、英语、中文（`--lang vi|en|zh`）。

## 环境

全新安装的 CachyOS，从 TTY 运行；也可以在现有会话的终端中运行。以上命令可通过 SSH 使用，因此可以从另一台已有你的辅助工具的电脑上安装（**尚未**用屏幕阅读器验证）。

## 已知限制

- 图形安装界面需要鼠标：按钮还不能用键盘操作，也未向屏幕阅读器提供名称和角色。请使用 `--tui`。
- 图形安装界面还没有大字体、高对比度或减少动态效果的选项。
- 安装程序不会为 TTY 配置屏幕阅读器或盲文。登录后可从 shell 的设置中安装 Orca。
- 登录界面尚未用辅助工具检查过。

## 报告障碍

如果有无法使用的地方，请提交[无障碍 issue](https://github.com/hoangducdt/hoangducdt-dot/issues/new?template=accessibility.yml)。
请说明：想做什么、卡在哪里、使用的辅助工具（名称、版本）。越南语、英语、中文均可；无需说明你的健康状况。

维护者会查看这些报告；本项目由志愿者维护，因此不承诺修复时间。

## 贡献时

- 新选项必须在图形界面、文本界面和 `--config` 中都能使用。
- 不要只用颜色传达信息：同时加上图标或文字。
- 无障碍功能有变动时，在同一个提交中更新本文档。
