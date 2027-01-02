<div align="right">
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="CONTRIBUTING.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="CONTRIBUTING.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# 为 Hoàng Đức Dot 做贡献

感谢你愿意参与。本页说明如何搭建开发环境、运行检查以及提交改动。外壳（状态栏、面板、Settings…）位于单独的仓库
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell)；与外壳相关的改动请提交到那里。

## 搭建环境

需要 `git`、`nodejs`（运行测试）、`shellcheck` 和 `qt6-declarative`（`qmllint`）；试用图形安装程序还需要
`quickshell`（仓库版本）。

```sh
git clone https://github.com/<你的账户>/hoangducdt-dot
cd hoangducdt-dot
./install.sh --list                                  # 各部分
./install.sh --dry-run                               # 试运行整个安装程序，不做任何更改
./install.sh --tui --dry-run                         # 文字界面，试运行
DOT=$PWD DOT_INSTALLER_AUTOSTART=1 qs -p installer   # 在当前会话中运行图形安装程序（演示 = 试运行）
```

**绝不要在正在使用的机器上运行真实模块。** 请在虚拟机或新装的 CachyOS "No Desktop" 上测试真实安装。

## 检查

```sh
node --test 'tests/*.test.js'                                           # 引擎 + 每个模块以 --dry-run 运行，假命令，隔离的 HOME
shellcheck -S warning install.sh engine/*.sh lib/*.sh modules/*.sh scripts/*.sh dev/*.sh .githooks/* home/.local/share/hoangducdt-dot/fetch/kitten
npx eslint .   # JavaScript（eslint.config.js；临时安装：npm i --no-save eslint@9 @eslint/js@9 globals）
ruff check .   # Python（ruff.toml）
actionlint     # GitHub Actions 工作流
/usr/lib/qt6/bin/qmllint installer/*.qml                                  # CI 只拦截语法错误
scripts/smoke-installer.sh                                                  # 无头 niri 中的安装程序窗口：每个步骤，“安装”等待 AUR 审查
npx markdownlint-cli2 "**/*.md"                                           # 配置：.markdownlint-cli2.yaml
```

请以普通用户运行测试（安装程序拒绝以 root 运行，CI 也是这样运行的）。CI 会对每个 pull request 运行以上全部步骤。

## 规则

1. **先写测试，修复根本原因。** 先写能复现问题的测试（看到它失败），再修复；不要隐藏警告，不要猜测。
2. **模块中的所有系统改动都通过 `lib/common.sh`**（`as_root`、`run`、`pkg_install`、`pkg_remove_present`、`backup`、
   `root_write`、`root_append`、`link_home`），这样 `--dry-run` 不会触碰任何东西，且每个改动都记录在 `manifest.tsv`
   中供 `--restore` 使用。移除软件包时要比较**确切名称**（一个 `-bin` 包可能 "provides" 另一个名称）。
3. **从互联网下载的代码绝不使用 sudo 凭据**：通过 `untrusted` 运行（与 TTY 分离），固定版本，并在可能时校验 sha256。
4. AUR 助手是 **paru**（不用 yay）；唯一的终端是 **kitty**；shell 是 **fish**。
5. **界面字符串用越南语编写**，通过 `I18n.tr("…")`（QML）/ `t "…"`（bash），并在 `lib/i18n.tsv` 中添加一行
   越南语⇥英语⇥中文。新模块的头部需要 `# title[en]/[zh]`、`# desc[en]/[zh]`、`# label[en]/[zh]`（缺少时测试会报错）。
   有风险的部分要在 `# warn:` 中写明。
6. 安装程序界面遵循外壳的风格（`installer/Ui.qml`）。
7. **测试中绝不触碰真实配置。** `home/` 中的文件是机器上实际运行的配置（符号链接或副本）；在副本上用
   `niri validate -c` 检查 niri 改动。
8. **结构性改动**（新目录、新模块、主要流程）：在同一个提交中更新 `AGENTS.md` 中的查找表和
   [docs/architecture.md](docs/architecture.Zh.md) 中的流程图。
9. **每项任务一个条目**：在 [ROADMAP.md](ROADMAP.Zh.md) 中添加条目，并根据 [docs/_TEMPLATE.md](docs/_TEMPLATE.Zh.md)
   创建 `docs/X.Y-名称.md`（最多约 120 行；更大时拆分为子条目）。完成后在该文件中记录说明并勾选 `[x]`。
10. 文档、代码和软件包列表只描述本项目。
11. **三语文档：** 仓库根目录（`CHANGELOG.md`、`CREDITS.md` 除外）和 `docs/` 中的所有文档，包括 `ROADMAP.md`，
    都有越南语（`X.md`，原文）、英语（`X.En.md`）和中文（`X.Zh.md`）三个版本。修改其中一个，就在同一个提交中修改全部三个；三者不一致时
    `tests/translations.test.js` 会报错。
12. **代码中不写注释**（包括测试、脚本和工作流）：代码应自我说明，原因写在文档、提交信息或测试名称中。
    `node .agentkit/tools/comments.js` 列出注释，`--fix` 删除；`tests/agent-kit.test.js` 会拦截。

## 提交

- 摘要行使用祈使语气，说明**做了什么**；正文说明**为什么**（必要时说明如何验证）。例如：
  `fix(drives): skip a mount point already used in fstab`。
- 使用你自己的 git 身份提交（`git config user.name` / `user.email`）；不要把具体的姓名或邮箱写进仓库。
- 每个提交是一项完整的任务：测试和文档随改动一起提交。

## Pull request

1. Fork 仓库，从 `main` 创建分支。
2. 运行全部[检查](#检查)；图形安装程序的改动请附上截图；模块改动请说明在哪里做过真实安装（虚拟机、新机器），
   还是只做过 `--dry-run`。
3. 以可审阅状态（不是草稿）打开 pull request：描述问题、修复方式、验证方法以及对应的 ROADMAP 条目。
4. CI 必须通过。审阅者可能要求补充测试或拆分改动。

## 发布

1. 小修改不需要审计；需要时只审计改动的部分。在大量新功能之后，或项目所有者要求时，在两个仓库上运行完整审计（`docs/4.3-pre-release-audit.md`），结果必须为 `READY`。发布页面注明审计范围。
2. `CHANGELOG.md`：把 "Chưa phát hành"（未发布）改为标签名和日期，再新建一个空的未发布部分。
3. 给 `hoangducdt-dot` 和 `hoangducdt-sell` **两者**的发布提交打上**同一个标签**（例如 `v1.0.0`，最好签名：
   `git tag -s`），然后推送标签。处于某个标签的安装程序会安装同名标签的外壳（`modules/20-sell.sh`）——
   按标签安装永远不会运行分支上的最新代码。

## 提问

提问、想法、分享配置：[Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions)。错误报告和具体的功能请求：请提交 [GitHub issue](https://github.com/hoangducdt/hoangducdt-dot/issues)（附上去除个人信息后的
`~/.local/state/hoangducdt-dot/logs/install-latest.log`）。安全问题**不要**发到公开 issue——见 [SECURITY.Zh.md](SECURITY.Zh.md)。

参与本项目即表示你同意遵守行为准则：[CODE_OF_CONDUCT.Zh.md](CODE_OF_CONDUCT.Zh.md)。

提交贡献即表示你同意改动以本项目的 MIT 许可证发布。
