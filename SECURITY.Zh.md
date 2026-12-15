<div align="right">
  <a href="SECURITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="SECURITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="SECURITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# 安全策略 — Hoàng Đức Dot

## 受支持的版本

只有 `main` 分支上的最新版本会获得安全修复。报告前请先更新（`~/dotfiles/install.sh --update`）。

## 私下报告

**不要为安全问题创建公开 issue。** 请使用 GitHub 的私有漏洞报告功能：

1. 打开 [hoangducdt-dot](https://github.com/hoangducdt/hoangducdt-dot/security) 仓库的 **Security** 标签页。
2. 选择 **Report a vulnerability**（Security Advisories）并提交报告。

请包含：版本（commit）、复现步骤、影响（谁能做什么），以及你想到的修复方式。附加日志前请先删除个人信息
（日志中有网络地址、磁盘和网卡名称）。可以用英语或越南语撰写。

外壳的问题（状态栏、Settings、`pkexec` 辅助程序、AI 标签页的 API 密钥）请报告到
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/security) 仓库。

## 范围

属于范围内：

- **安装程序如何使用 root 权限**：`install.sh`（一次 `sudo -v`、保持会话、结束时 `sudo -k`）、`modules/*.sh` 中的
  每条 `as_root` 命令、为浏览文件夹而临时以只读方式挂载的磁盘、安装程序与界面之间的运行目录和 FIFO。
- **写入系统文件和配置的脚本**：`/etc/pacman.conf`、`/etc/fstab`、SDDM 配置、网络（`/etc/systemd/network`、
  NetworkManager）、防火墙、systemd 服务、`lib/common.sh`（`link_home`、`backup`、`root_write`）、
  `scripts/restore.sh`、`scripts/onedrive.sh`、`scripts/steam-libraries.sh`。
- **下载的代码和软件包**：AUR 软件包（不带 sudo 凭据构建，不显示 PKGBUILD）、fisher、Claude Code 安装程序、外壳的克隆
  （`SELL_REPO`/`SELL_REF`）以及壁纸仓库。
- **私人数据**：`~/.local/state/hoangducdt-dot/logs/` 中的日志、`~/.dotfiles-backup/` 中的备份。

不属于范围：CachyOS、niri、Quickshell、SDDM 或 AUR 软件包中的问题（请向相应项目报告）；本文档和各部分警告中已写明的
风险（例如 `docker` 组等同于 root、安装时不显示 AUR 的 PKGBUILD）。

## 响应

本项目由一人在业余时间维护。目标：约 7 天内确认收到，约 14 天内完成评估，并尽快修复严重问题。修复进入 `main`
时会通知你；之后发布安全公告，并按你的意愿致谢。

## 安全设计

- **下载的代码无法复用 sudo 凭据。** 密码只在 TTY 上输入一次；sudo 凭据属于该终端，只在 `install.sh` 运行期间保持，
  结束时被清除（`sudo -k`）。从互联网获取的第三方代码（构建时的 AUR 软件包、Claude Code 安装程序、fisher、rustup）
  与 TTY 分离运行（`untrusted`：独立会话，无标准输入，不接收安装程序的 `DOT*` 变量），因此无法使用该凭据；它返回时，
  它在会话中（以及在它自己的 systemd scope 中，如果有用户 systemd）遗留的所有进程都会被停止。该代码仍以你自己的账户运行，
  所以可以修改你的任何文件——因此在你输入密码之后、第一个模块之前，安装程序会把自己复制到 `/run` 下仅 root 可写的目录，
  并从该副本继续运行：持有凭据的 TTY 绝不会以 root 身份 source、运行或复制一个在下载的代码运行之后你的账户还能修改的文件
  （`install.sh --update` 在拉取新版本后立即这样做）。外壳自己的安装程序（姊妹项目）因为要安装软件包而带着凭据运行——但
  使用的是 root 自己下载的副本，版本正是来自 `SELL_REPO` 的克隆所在的那个 commit，而不是主目录中的克隆；请用 `SELL_REF`
  固定其版本。安装程序的所有 git 命令都与 TTY 分离运行，并忽略你的 git 配置（`~/.gitconfig`：钩子、`core.hooksPath`、
  `core.fsmonitor`、模板）。AUR 软件包：PKGBUILD 只在与 TTY 分离的 `makepkg` 中运行，不用 `--syncdeps`；依赖按
  `.SRCINFO` 从仓库安装，再由安装程序自己对构建出的软件包执行 `pacman -U`——恶意 PKGBUILD 在构建时只有你的用户权限
  （安装的软件包仍是你信任的代码：其脚本以 root 运行）。
- **限制。** 下载的代码的某个进程若自行逃逸（通过 D-Bus / `systemd-run --user`），仍可在安装期间修改你的文件，但碰不到
  TTY 所运行的 root 副本。已以你的账户运行过的代码可能影响之后由你自己启动的运行（例如修改登录 shell 的配置来截获
  sudo 密码）——如果你怀疑某个 AUR 软件包或已安装的程序是恶意的，请把该账户视为已被入侵。
- **root 服务自动重建 quickshell。** pacman 钩子 `/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook`
  在 Qt 更新而 quickshell 仍基于旧 Qt 构建时启动 `hoangducdt-quickshell-rebuild.service`（root，不询问密码）。
  root 不使用登录账户可控制的任何内容：`git`/`makepkg` 以 `nobody` 身份在 root 新建的目录中运行；PKGBUILD
  取已安装版本对应的标签；依赖名经检查后才交给 pacman（放在 `--` 之后）；构建出的包仅在名为 `quickshell`、
  无安装脚本、所有文件位于 `/usr` 下且无 setuid/setgid 文件时才安装。
- **固定版本并校验 sha256。** fisher 固定在某一版本，运行前校验 sha256；外壳下载的 whisper 模型同样校验 sha256。微软的 .NET SDK（编程模块）按微软发布列表中的 sha512 校验
  （与下载文件在同一服务器——只能发现损坏 / 被截断的文件，不能代替签名），并通过 `https` 下载且有时间限制；
  安装器在持有 sudo 票据期间，不运行 `~/.dotnet`、主目录中的 Claude Code 或 Codex 里的任何程序。`SELL_REF`（tag 或 commit）可以安装确定的已发布外壳版本，而不是分支上的最新代码。
- **可撤销的内容会被备份。** `$HOME` 中被替换的文件会移到 `~/.dotfiles-backup/<时间>/`，系统文件在每次安装首次
  修改前保存，二者都记录在 `manifest.tsv` 中；`install.sh --restore` 根据该列表撤销一次安装。**不**备份的有：
  已安装/已移除的软件包，以及 README “不会撤销”列表中的改动（显示管理器、防火墙、docker 组、登录 shell、服务、
  外壳自身的安装）。`--dry-run` 只打印，不做任何更改。
- **输入在使用前经过检查。** 挂载点只能在 `/mnt` 或 `/media` 下，UUID 只能是十六进制字符，网卡名称和 IP 地址都会
  校验；Windows 磁盘（NTFS/BitLocker）绝不会自动挂载。
- **私人数据受到保护。** 日志文件夹只有所有者可读（`700`）；临时运行目录用 `mktemp -d` 创建（随机名称，仅所有者可访问），
  绝不使用可猜测的路径；为浏览而挂载的磁盘使用 `ro,nosuid,nodev,noexec`，并在安装开始前卸载。
- **仓库中没有机密。** 没有提交任何密钥、令牌或密码；`config.env` 只包含默认值，原机器专用的文件（`home.local`）不会被链接。
