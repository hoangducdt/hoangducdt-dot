<div align="right">
  <a href="README.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="README.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="README.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Hoàng Đức Dot

[![CI](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml)
![License](https://img.shields.io/badge/license-MIT-green)

> 一条命令在 CachyOS "No Desktop" 上安装**整个系统**：niri + [Hoàng Đức Sell](https://github.com/hoangducdt/hoangducdt-sell)
外壳、kitty、fish、字体、越南语输入法、应用程序，以及风格统一的登录界面和锁屏。安装程序提供分步的图形界面
（文字界面作为后备），能自动识别磁盘、网卡和 GPU。完成后重启即可得到完整的系统。

| 选择要安装的部分 | 本机设置 | 摘要 |
| --- | --- | --- |
| ![第 1 步](docs/screenshots/installer-step0.jpg) | ![第 3 步](docs/screenshots/installer-step2.jpg) | ![摘要](docs/screenshots/installer-step4.jpg) |

![安装后的外壳（打开应用启动器、仪表盘、系统面板）](https://raw.githubusercontent.com/hoangducdt/hoangducdt-sell/main/docs/screenshots/demo.gif)

## 系统要求

- **CachyOS**，经测试的版本是 **"No Desktop"**（`packages/base-reference.txt`）。内核 `linux-cachyos`、
  引导程序 limine、btrfs + snapper **建议使用，但不是必需**：缺少时安装程序只发出警告，并跳过依赖它们的部分
  （安装前的快照、启动菜单中的快照条目）。如果机器上已有其他桌面，安装程序会在继续之前再次询问。
- 一个具有 `sudo` 权限的普通账户（不要以 root 运行——安装程序会自行调用 sudo），并且已联网。
- 安装程序会自行安装所需的组件：**niri ≥ 26.04**、**官方仓库中的 Quickshell 0.3.2**（若你选择，也可用
  AUR 的 `quickshell-git`，见 [`QS_BUILD`](#quickshell-版本qs_build)）、用于 AUR 软件包的 **paru**（来自 CachyOS 仓库；除非你选择移除，否则 yay 保持不变）。
- 安装任何东西之前，安装程序会检查机器并**一次**列出所有缺少的项：在系统不是 CachyOS、没有 pacman、仓库中的 niri 低于 26.04、
  或 `/` 剩余空间不足 15 GB 时停止（首次安装——已安装过的机器上 `--repair` / `--resume` / `--config` 只发出警告）；缺少内核 `linux-cachyos`、limine、btrfs、snapper，内存低于 4 GB，使用电池运行，或以 BIOS 启动时只发出警告。
  仍想在其他系统上安装（风险自负）：`DOT_PREFLIGHT=warn ~/dotfiles/install.sh`。

## 安装前：创建快照

安装程序会修改许多系统文件（见[系统上的改动](#系统上的改动)）。`--restore` 可以撤销其中大部分，但最可靠的
回退方式是 btrfs 快照。有 btrfs + snapper 的机器（需有 `root` 配置，用 btrfs 安装的 CachyOS 自带）上，
**安装程序会在每次正式安装前自动创建快照**，并把快照编号记在备份旁边；没有的话它只说明一次，然后继续安装。
想自己再创建一个快照：

```sh
sudo snapper -c root create -d "before hoangducdt-dot"
```

## 在新机器上安装

1. 安装 CachyOS，选择 **No Desktop**。
2. 在 TTY 登录并联网（Wi-Fi 用 `nmtui`），然后：

   ```sh
   sudo pacman -S --needed git
   git clone https://github.com/hoangducdt/hoangducdt-dot ~/dotfiles
   ~/dotfiles/install.sh --dry-run    # 预览，不做任何更改
   ~/dotfiles/install.sh
   ```

3. 输入一次 sudo 密码。图形安装程序随即打开：
   - 每一步是一组（**系统 → 应用程序 → 本机设置 → AI**）：逐项开启/关闭，已开启部分的选项直接显示在其下方
     （要挂载的磁盘、网络、软件包选择、GPU、文件夹…）；
   - 文件夹输入框带有 **选择** 按钮，可浏览各个磁盘（包括尚未挂载的——以只读方式打开查看）；
   - **摘要** 步骤列出将要安装的全部内容；点击 **安装** 即一次运行完毕，带进度条、各部分状态和日志；完成后点击
     **重启**。
4. 多显示器：拖动标题栏（或点击箭头）把安装程序移到想用的屏幕上。

如果图形界面无法打开，安装程序会自动切换到**文字界面**（输入数字开关各部分，然后逐项回答选项；回车 = 保持默认）。

| 命令 | |
| --- | --- |
| `install.sh` | 图形界面（cage + Quickshell），文字界面作为后备 |
| `install.sh --gui` | 同 `install.sh`（显式指定图形界面） |
| `install.sh --tui` | 文字界面 |
| `install.sh --all` | 不提问，安装所有默认开启的部分，使用 `config.env` 中的值 |
| `install.sh --dry-run` | 只打印将要执行的操作（可与上面的命令组合）；单独的日志 `dry-run-latest.log`，不动正式安装的日志 |
| `install.sh --lang en` | 安装程序语言：`vi`、`en`、`zh`（默认取自 `$LANG`；两种界面都可在第一步选择） |
| `install.sh --list` | 列出各部分 |
| `install.sh --plan [<id>,…]` | 打印这些部分（默认：已开启的部分）将更改的系统上所有文件、目录、服务、用户组和防火墙规则的列表；不更改任何东西 |
| `install.sh --update` | 更新仓库和外壳并重新链接配置（见[更新](#更新)） |
| `install.sh --rollback` | 回到最近一次 `--update` 之前（仓库、外壳、链接） |
| `install.sh --resume` | 继续上次安装中未完成的部分（失败或被中断），使用已保存的选项 |
| `install.sh --repair <id>` | 使用已保存的选项重新运行一个或几个部分（例如 `login,home`，id 见 `install.sh --list`） |
| `install.sh --repair <id> --set KEY=值` | 更改一个已保存的选项，然后重新运行该部分（例如 `--repair onedrive --set ONEDRIVE_DIR=~/Cloud`） |
| `install.sh --config <文件>` | 无提问安装：文件包含 `MODULES=base,…` 行（id 见 `install.sh --list`）和选项的 `名称=值` 行，`#` 开头为注释 |
| `install.sh --aur-review [<软件包>…]` | 阅读并审阅将要构建的 AUR 软件包的 PKGBUILD（见 [AUR 软件包](#aur-软件包不带-sudo-凭据构建pkgbuild-可事先审阅)） |
| `install.sh --report` | 生成用于报告错误的文件（已隐藏主机名、用户名、IP、密码） |
| `install.sh --version` | 安装程序及已安装外壳的版本（更改记录：`CHANGELOG.md`） |
| `install.sh --doctor` | 快速检查 niri、外壳和 Qt，并汇总外壳日志中的警告 |
| `install.sh --restore [<安装批次>]` | 撤销某一次安装（见[卸载 / 恢复](#卸载--恢复)） |
| `install.sh --uninstall` | 移除安装程序和外壳添加的内容，从新到旧撤销每次安装；安装添加的软件包仅列出并附带卸载命令 |

日志：`~/.local/state/hoangducdt-dot/logs/install-latest.log`（进度：`~/.local/state/hoangducdt-dot/logs/install-events-latest.log`，图形界面：
`~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`），仅你的账户可读。

## 在虚拟机中试用

想在不动真机的情况下预览：使用 QEMU/KVM 虚拟机（virt-manager、GNOME Boxes）或 VirtualBox，
**UEFI**、4 核、≥ 8 GB 内存、≥ 40 GB 磁盘，并开启 3D 加速（virt-manager 中为 virtio-gpu + OpenGL；VirtualBox 中为
VMware SVGA — niri 需要 OpenGL ES；虚拟机没有 3D 加速时 niri 可能无法启动 — 未验证）。

1. 下载 CachyOS ISO，按 **No Desktop** 安装，文件系统 btrfs，引导程序 limine（CachyOS 安装器的默认值）。
2. 为虚拟机创建快照（虚拟化软件的快照 — 可立即回退，从头再试）。
3. 按[在新机器上安装](#在新机器上安装)操作。安装程序会自动识别虚拟机并安装客户机工具（复制粘贴、
   随窗口调整屏幕大小）。
4. 试试卸载：`~/dotfiles/install.sh --uninstall --dry-run`，然后去掉 `--dry-run`。

## 各部分

| 部分 | 默认 | 内容 |
| --- | --- | --- |
| 核心系统 | 始终 | 启用 multilib、`pacman -Syu`、核心软件包（`packages/core.txt`）、paru；选项（默认保持不变）：移除其他终端、zsh、yay（`packages/remove.txt`），构建 AUR 软件包前审阅 PKGBUILD（`AUR_REVIEW`） |
| GPU 驱动 | 开 | 自动识别 NVIDIA / AMD / Intel（`packages/nvidia.txt`、`amd.txt`、`intel.txt`） |
| 语言、时间和键盘 | 关 | 系统语言、时区（网络时间）、niri / SDDM / 控制台的键盘布局；留空 = 保持 |
| Hoàng Đức Sell 外壳 | 开 | 克隆外壳并运行其 `scripts/install.sh`（所有软件包组）；可选固定 Quickshell（`QS_PIN`） |
| 用户配置 | 始终 | 把 `home/` 放入 `$HOME`（旧文件 → `~/.dotfiles-backup/`），外壳的 niri 片段 |
| 外观与 fish | 开 | 深色 GTK、光标、等宽字体；fish 插件（fisher）；选项（默认保持不变）：fish 作为登录 shell（`LOGIN_SHELL`） |
| 登录界面 | 开 | 使用外壳主题的 SDDM（未安装外壳时跳过） |
| Lotus 输入法 | 开 | fcitx5 + Lotus |
| 应用程序 / 游戏 / 编程 | 开 / 关 / 关 | 整组安装或逐个选择软件 |
| 壁纸 | 关 | [hoangducdt-wallpapers](https://github.com/hoangducdt/hoangducdt-wallpapers) 下载到 `~/Pictures` |
| KDE Connect | 关 | 连接手机（通知、剪贴板、文件传输、媒体控制）；登录时启动守护进程，仅对私有网络开放 1714–1764 TCP/UDP 端口 |
| 有线网络 | 关 | 选择网卡、DHCP 或静态 IP、DNS（用于所有连接，包括 Wi-Fi）、DNS-over-TLS |
| 数据盘 | 关 | 选择识别到的磁盘及挂载位置 → 按 UUID 写入 `/etc/fstab`（`nofail`） |
| Docker | 关 | Docker + Docker Compose，数据文件夹（镜像、容器、卷）可自选；之后可在外壳的 设置 → Docker 中更改 |
| Steam 库 | 关 | 游戏库文件夹（输入或选择） |
| OneDrive | 关 | shell 内置的 OneDrive：选择磁盘和文件夹（默认 `~/OneDrive`），仅在打开文件时下载。在设置中登录 |
| Google Drive | 关 | shell 内置的 Google Drive：选择磁盘和文件夹（默认 `~/GoogleDrive`），仅在打开文件时下载。在设置中登录 |
| 定期备份 | 关 | restic：每天将主文件夹备份到你选择的文件夹（最好在另一个磁盘上），保留 7 天 / 4 周 / 6 个月 |
| Ollama / Claude Code / Codex / Antigravity | 关 / 关 / 关 / 关 | 本地 AI 模型（按 GPU 使用 CUDA / ROCm / Vulkan，模型文件夹可自选）；Claude Code CLI；Codex CLI（`openai-codex`）+ ChatGPT 应用（`chatgpt-desktop`）；Google Antigravity（`antigravity`）+ 命令行（`antigravity-cli`） |
| RGB 灯光 | 关 | OpenRGB + 每次启动加载 `i2c-dev` 模块（通过 SMBus 的内存 / 主板）——当前登录用户的所有程序都能读写 I2C / SMBus 总线；在 shell 的 设置 → RGB 灯光 中开启并选择灯效 |
| 打印机 | 关 | CUPS（打印时运行）、添加打印机窗口、Gutenprint + HP 驱动、发现网络打印机 |
| 指纹传感器 | 检测到读取器时自动开启 | `fprintd`（+ `python-gobject`）用于通过指纹解锁锁屏；在设置 → 通知与电源中添加 / 删除手指 |
| 笔记本：盖子 | 有电池时开启 | 合上盖子：挂起 / 休眠（本机支持时）/ 锁定 / 不操作，分别设置电池和电源；扩展坞：忽略 |
| 安全启动（自有密钥） | 关 | sbctl：仅当固件处于 Setup Mode——创建并登记密钥（含 Microsoft 密钥），签名引导程序/内核，pacman 自动重新签名 |
| 系统服务 | 始终 | NetworkManager、bluetooth、power-profiles、ufw（可选）、psd（可选）、pkgfile、plocate（文件搜索）；SSD TRIM、SMART、固件检查、内存不足保护、无交换时启用 zram |

"本机设置" 各部分的默认值在 `config.env` 中（留空 = 在安装程序中输入）。带有警告的部分（`modules/NN-*.sh`
中的 `# warn:` 行）会在安装前于安装程序中显示该警告。

### 使用其他外壳

> **与 Hoàng Đức Sell 外壳搭配最佳。** 本安装程序专为本项目自己的外壳打造和优化：主题、快捷键、登录界面、
> 更新和 `--doctor` 都与它配合。使用其他外壳也可以，但会失去上述部分。

**Hoàng Đức Sell 外壳**部分可以取消勾选：安装程序仍会安装 niri、kitty、fish、字体、输入法、应用和配置，但不克隆外壳，
也不安装外壳的 SDDM 主题（登录界面部分自动跳过并显示 ⚠），`--update` 只更新配置，`--doctor` 跳过外壳检查。
你选择的外壳自行负责状态栏、通知、锁屏和 polkit 代理：让它从 `~/.config/niri/cfg/autostart.local.kdl`
启动（每台机器独有的文件，不在仓库中）。此时 `config.kdl` include 的 `sell-*.kdl` 文件保持为空；少数快捷键调用
`qs -c hoangducdt ipc …`（Mod+Shift+S、Mod+Ctrl+Return、Mod+Alt+L、媒体键），不会有任何作用——请在
`~/.config/niri/cfg/keybinds.kdl` 中修改。

## 系统上的改动

安装之前，两种界面都会显示**系统上的更改**框：你的选择将更改的文件、目录、服务、用户组、登录 shell 和防火墙规则的准确列表
（文字界面在列表之后再次询问 `[y/N]`）。无需打开界面即可预览：`~/dotfiles/install.sh --plan`（或 `--plan sell,drives`）。
列表中的一切，`--restore` 都会原样恢复，精确到每个字节和文件权限（自动测试覆盖整个
安装 → 撤销的往返过程）；已安装的软件包只会列出并附上移除命令，不会自动移除。

| 部分 | 改动 | `--restore` |
| --- | --- | --- |
| 核心系统 | 向 `/etc/pacman.conf` 添加 `[multilib]`（若尚无） | 恢复旧文件 |
| 核心系统 | 仅当你选择时：移除 alacritty、konsole、foot、wezterm、gnome-terminal、xterm（`REMOVE_TERMINALS`）、zsh（`REMOVE_ZSH`：登录 shell 若是 zsh 则先改为 fish）、yay（`REMOVE_YAY`） | 软件包不重新安装；仅当旧 shell 仍存在时登录 shell 才改回 |
| 外观与 fish | 仅当你选择 `LOGIN_SHELL=fish`：登录 shell 改为 fish | 改回旧 shell |
| Hoàng Đức Sell 外壳 | 仅当你选择与现有版本不同的 `QS_BUILD=git` / `release`：在 `quickshell` 与 `quickshell-git` 软件包之间切换 | 软件包不会切换回去（下次用 `QS_BUILD`） |
| Hoàng Đức Sell 外壳 | 仅当你选择 `QS_PIN=yes`：把 `quickshell` 加入 `/etc/pacman.conf` 的 `IgnorePkg` | 恢复旧文件 |
| 用户配置 | `$HOME` 中同名文件移到 `~/.dotfiles-backup/<时间>/` | 放回 |
| 登录界面 | 外壳的 SDDM 主题（`/usr/share/sddm/themes/hoangducdt`、`/etc/sddm.conf.d/hoangducdt.conf`）、`/etc/sddm.conf.d/zz-hoangducdt-wayland.conf`、`/etc/systemd/system/sddm.service.d/hoangducdt-tty-fallback.conf`（SDDM 彻底失败 → tty1 上的文字登录）、root 辅助程序 `/usr/lib/hoangducdt/sddm-install`；停用其他显示管理器（GDM、LightDM…），启用 `sddm.service` | 全部恢复（主题、conf、`zz-hoangducdt-wayland.conf`、drop-in、辅助程序、服务） |
| Lotus 输入法 | 服务 `fcitx5-lotus-server@<用户>` 读取键盘并通过 `/dev/uinput` 发送按键 | 服务重新关闭 |
| 编程 | 启用 Docker，把你加入 `docker` 组（等同于 root 权限）；选择 `dotnet-sdk` 时：.NET SDK 11、10 为 Arch 软件包，9 为 AUR 软件包（微软构建）；另把微软 SDK 10.0.4xx（由 root 下载并校验 sha512）装到 `/usr/share/dotnet`，与 Arch 的 SDK 并存——只装 `sdk/` 和 `sdk-manifests/`，运行时用 Arch 的（Arch 软件包只有 1xx 版本段——项目固定 SDK 10.0.4xx，C# Dev Kit 需要 10.0.400 或更高）；清单在 `/usr/share/dotnet/.hoangducdt-dot-sdk10`，`--restore` / `--uninstall` 会移除；移除旧版本写入的 `~/.dotnet` 环境文件 | docker 服务和用户组恢复原状；移除微软 SDK 10.0.4xx，保留 Arch / AUR 软件包的 SDK |
| 有线网络 | `/etc/systemd/network/10-lan.link`（重命名网卡）、启用 `systemd-resolved`、修改或创建 NetworkManager 配置 `Wired`、全局 DNS `/etc/NetworkManager/conf.d/zz-hoangducdt-dns.conf` 和 `/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf`（所有域名都经过所选 DNS，除你选择的提供商外没有备用 DNS） | `10-lan.link`、resolved、`Wired` 配置恢复原状、移除全局 DNS |
| 数据盘 | 向 `/etc/fstab` 添加 `UUID=… <挂载点> auto nosuid,nodev,nofail,x-gvfs-show 0 0` 行（NTFS/BitLocker 默认跳过，除非你选择） | 恢复旧文件 |
| Docker | 选择文件夹时：`/etc/systemd/system/var-lib-docker.mount`、`var-lib-containerd.mount` 以及两个服务的 `zz-hoangducdt-data.conf`；启用 `docker.service`，将你加入 `docker` 组 | `--restore` 删除单元并停用服务；文件夹中的数据保留 |
| 系统服务 | 启用 NetworkManager、bluetooth、power-profiles-daemon；`ufw` 防火墙（选项 `FIREWALL`，默认开启：阻止所有传入连接，`sshd` 已启用时自动放行 SSH，为外壳的“通过局域网接收文件”仅对私有网络开放 53317 TCP/UDP 端口）；仅补上本机缺少的：`fstrim.timer`（SSD）、`smartd` + `fwupd-refresh.timer`（非虚拟机）、`systemd-oomd`（未使用 earlyoom 时）、`/etc/systemd/zram-generator.conf`（没有交换空间时）、`pkgfile-update.timer`、`plocate-updatedb.timer`（btrfs 上：`/etc/updatedb.conf` 中 `PRUNE_BIND_MOUNTS = "no"`） | 服务和防火墙恢复原状（删除添加的规则） |

### AUR 软件包：不带 sudo 凭据构建，PKGBUILD 可事先审阅

AUR 软件包由用户提交，未经 Arch/CachyOS 审核；被恶意修改的 PKGBUILD 可以在构建时以你的权限运行任意代码。安装程序不让这样的构建使用它的
sudo 凭据：`paru -G` 只下载 PKGBUILD，依赖从仓库安装（读取 `.SRCINFO`，不运行 PKGBUILD），`makepkg` 与 TTY
分离运行（无法使用凭据，不用 `--syncdeps`），然后由安装程序自己对构建出的软件包执行 `pacman -U`。通过安装程序安装外壳时，
外壳的 AUR 软件包（输入法组）也按这种方式构建。不过，安装的
软件包仍然是你信任的代码（软件包的脚本在安装时以 root 运行）。按当前的 CachyOS 仓库，来自 AUR 的软件包有：

| 部分 | AUR 软件包 |
| --- | --- |
| 核心系统 | `nautilus-open-any-terminal`、`fcitx5-lotus-bin` |
| Lotus 输入法 | `fcitx5-lotus-bin` |
| 应用程序 | `microsoft-edge-stable-bin`、`ghost-downloader-git` |
| 游戏 | `proton-ge-custom-bin` |
| 编程 | `visual-studio-code-bin`、`rider`、`playwright-cli`、`powershell-bin` |
| Codex | `chatgpt-desktop` |
| Antigravity | `antigravity`、`antigravity-cli` |

用图形界面安装：“摘要”页有一个“将构建的 AUR 软件包”框 — 正是所选部分和软件的 AUR 软件包（包括外壳的）。选择
**先阅读并批准 PKGBUILD**（开启 `AUR_REVIEW=yes`），然后逐个软件包点击 **阅读**：文件列表、PKGBUILD 和其他文件
（下次只显示有变化的部分）直接显示在窗口中，再点击 **批准** 或 **不批准**。用文字界面安装：首次安装时，安装程序会在 TTY 上询问
“构建前逐个阅读并批准软件包的 PKGBUILD？[Y/n]”；回车表示**是**：立即打开下面的审阅流程（包括外壳的 AUR 软件包）并开启
`AUR_REVIEW=yes`；答案会被保存，以后不再询问。无人值守安装（`--all`、`--config`）不询问，`AUR_REVIEW` 默认为 `no`。
随时都可以重新审阅或追加审阅：

```sh
~/dotfiles/install.sh --aur-review            # 安装程序将构建的所有 AUR 软件包（包括它们需要的 AUR 软件包）
~/dotfiles/install.sh --aur-review rider      # 只审阅几个软件包
```

每个软件包会在 `$PAGER` 中显示文件列表、PKGBUILD 和其他文本文件（`.install`、补丁…）；下次只显示
自上次审阅以来改动的部分。回答 `y` 表示通过：恰好这些文件的哈希会写入
`~/.local/state/hoangducdt-dot/aur-approved.tsv`。然后选择选项**审阅 PKGBUILD**（`AUR_REVIEW=yes`，
核心系统部分）进行安装：未审阅的软件包，或审阅之后 PKGBUILD 已变化的软件包，不会被构建 — 安装程序会报告名称，
审阅后用 `install.sh --repair <部分>` 再次运行该部分。选择一次之后，`--update`、`--repair`
会保持该选择。构建失败的软件包只会被报告，不会让整个部分失败。

### 固定外壳版本（`SELL_REF`）

"Hoàng Đức Sell 外壳" 部分把 `SELL_REPO` 克隆到 `SELL_DIR`（`~/.local/share/hoangducdt-sell`）。若安装程序处于某个发布标签，外壳取同名标签；否则取主分支的
最新版本。若要安装另一个确定版本（tag 或 commit），在 `config.env` 中或运行时设置 `SELL_REF`：

```sh
SELL_REF=<tag-或-commit> ~/dotfiles/install.sh
```

固定版本后，外壳的克隆是分离 HEAD 的检出，其中直接 `git pull` 会失败；请用
`git -C ~/.local/share/hoangducdt-sell fetch --tags && git -C ~/.local/share/hoangducdt-sell checkout <tag>` 更新。

### Quickshell 版本（`QS_BUILD`）

选项 `QS_BUILD`（Hoàng Đức Sell 外壳部分）：`auto`（默认）保留已安装的版本，尚未安装则安装发布版；
`release` 使用仓库中的 `quickshell` 0.3.2 软件包；`git` 使用 AUR 的 `quickshell-git`（按 AUR 软件包一节所述方式构建，
`AUR_REVIEW` 适用）。两个软件包相互冲突，所以安装程序分两步切换：只有新软件包构建 / 下载完成后才移除旧软件包，
新软件包安装失败则重新安装旧软件包。外壳在两个版本上都经过测试（每周 CI）；git 版本跟随 Quickshell 的主分支，
因此 API 可能走在前面 — 遇到错误就改回 `QS_BUILD=release` 并执行 `install.sh --repair sell`。使用 git 版本时，
Qt 变化后机器不会自行重新构建（无人在场时不运行 AUR 的 PKGBUILD）：外壳会提示运行 `scripts/rebuild-quickshell.sh`。

### 固定 Quickshell（`QS_PIN`）

外壳是为 **Quickshell 0.3.2** 编写的。默认情况下 `quickshell` 与其他软件包一样升级；当机器运行的不是 0.3 版本时，
外壳会在 **设置 → 关于 → 安装后待完成的事项** 中提示（并在启动时通知），同时说明如何回退
到 0.3.2。选择 `QS_PIN=yes`（Hoàng Đức Sell 外壳部分），安装程序会把 `quickshell` 加入
`/etc/pacman.conf` 的 `IgnorePkg`（仅限发布版）：`pacman -Syu` 不再升级它；Qt 变化时，机器会自行重新构建当前已安装的版本（服务
`hoangducdt-quickshell-rebuild`）。取消固定：以 `QS_PIN=no` 重新运行该部分（移除安装程序添加的固定），从 `IgnorePkg` 行中删除 `quickshell`，或对该次安装执行 `--restore`。

## 快捷键

仓库的 niri 配置（`home/.config/niri/cfg/keybinds.kdl`）与外壳的按键一起使用（外壳生成
`~/.config/niri/sell-binds.kdl`，不会占用这里已绑定的按键）。完整列表：Settings → 快捷键，或 `Mod+Shift+Esc`。

| 按键 | 作用 |
| --- | --- |
| Mod+Return | kitty |
| Mod+B / Mod+E | Firefox / Nautilus |
| Mod+Space（或 Mod+Ctrl+Return） | 启动器 |
| Mod+Shift+S | 外壳的 Settings（这里 `Mod+,` 用于把窗口并入列） |
| Mod+Alt+L | 锁屏 |
| Mod+Shift+Q | 电源菜单 |
| Mod+S / Mod+D / Mod+A / Mod+I | 系统面板 / 仪表盘 / 快捷操作 / AI 聊天 |
| Mod+V | 剪贴板历史 |
| Mod+Shift+Return | 壁纸选择 |
| Mod+Shift+Esc | niri 的快捷键一览 |
| Mod+Shift+N | 开关勿扰模式（外壳） |
| Mod+Shift+P | 关闭屏幕（OLED / 隐私） |
| Mod+Q | 关闭窗口 |
| Mod+O | 概览 |
| Mod+1…9 / Mod+Ctrl+1…9 | 切换到工作区 / 把列移到工作区 |
| Mod+H/J/K/L 或方向键 | 移动焦点 |
| Mod+T / Mod+F / Mod+Shift+F | 浮动窗口 / 最大化列 / 全屏 |
| Print / Ctrl+Print / Alt+Print | 截取区域 / 整个屏幕 / 窗口（外壳） |
| Ctrl+Shift+1 / 2 / 3 | 截取区域 / 整个屏幕 / 窗口（niri） |
| Mod+Alt+R | 录制屏幕的一个区域 |
| Alt+Tab | 切换窗口 |
| Mod+Esc | 全屏应用占用键盘时夺回按键 |
| Ctrl+Alt+Delete | 退出 niri |

这里 `Mod+Shift+R` 和 `Mod+Ctrl+R` 是 niri 调整列/窗口大小的按键，因此录屏和重新加载外壳没有按键（使用状态栏上的
录制按钮，或自行绑定按键）。

## 更新

```sh
~/dotfiles/install.sh --update   # 仓库（git pull --rebase；冲突的本地修改保存在 git stash 中）、外壳、重新链接 home/、niri validate
paru -Syu                        # 软件包
```

`home.copy` 中列出的文件（niri、kitty、fish、GTK、starship、fcitx5 配置，`mimeapps.list`）是**复制**而不是链接的，
因为外壳和应用会修改它们：首次放置之后，`$HOME` 中的副本归你所有，`--update` 不会覆盖。仓库有这类文件的新版本时，
`--update` 会提示一次，并给出查看更改的 `diff -u` 命令；想要时请从 `home/` 手动复制。其余文件是指向仓库的符号链接：
在机器上修改即修改仓库。

`--update` 也会更新外壳（`git pull`，若已固定则切换到 `SELL_REF`）及其必需软件包和链接；外壳的可选软件包组保持你的设置
（已移除的组不会被重新安装）。

## 卸载 / 恢复

每次安装都会把改动记录在 `~/.dotfiles-backup/<时间>/manifest.tsv` 中。每次运行（包括安装程序的“重试”按钮和
`install.sh --update`）都是一次独立的安装，有各自的备份文件夹；`--restore <安装批次>` 只撤销那一次——想回到更早，
请从最新到最旧依次撤销。

```sh
~/dotfiles/install.sh --restore --dry-run         # 查看撤销最近一次安装会做什么
~/dotfiles/install.sh --restore                   # 撤销最近一次安装
~/dotfiles/install.sh --restore 20260101-120000   # 撤销指定的一次安装
```

`--restore` 从最新的改动开始倒序执行：放回 `$HOME` 中的旧文件，删除指向仓库的链接，删除未修改过的副本（修改过的
副本保留为 `<文件>.da-sua`），放回或删除系统文件（`pacman.conf`、`fstab`、安装程序创建的 SDDM/网络文件；若你在安装后
改过某个文件，其当前版本保留在 `/var/lib/hoangducdt-dot/backups/<安装记录>.da-sua/`）。它也会撤销非文件的改动：服务恢复到
之前的启用/停用状态（sddm 和原显示管理器、ufw、docker、systemd-resolved、ollama、NetworkManager、bluetooth、
power-profiles-daemon、pkgfile-update.timer、plocate-updatedb.timer、`fcitx5-lotus-server@<用户>`），把你从 `docker` 组移出（仅当该次安装
添加过），删除该次安装添加的防火墙规则（ssh、Steam 局域网、KDE Connect、LocalSend；若 ufw 原本关闭则重新关闭），删除该次安装添加到 `~/.config/niri/cfg/autostart.local.kdl` 的自启动行（KDE Connect…），删除该次安装创建的 `Wired`
配置或放回被修改前的旧文件（随后 `nmcli con reload`），外壳的 SDDM 主题恢复原状，登录 shell 在旧 shell 仍存在时改回
（通常已不存在：zsh 已被移除，此时保留当前 shell）。然后运行 `sudo systemctl daemon-reload` 并重启。以下内容**不会**撤销
（如有需要请手动处理）：

```sh
chsh -s <原 shell>                                                          # 登录 shell：旧 shell 已被移除时，先重新安装（pacman -S）
bash ~/.local/share/hoangducdt-sell/scripts/install.sh --uninstall         # 外壳自身的部分：符号链接、niri include、加入 kitty/GTK/fish 的行
sudo plymouth-set-default-theme -R bgrt                                    # 外壳的开机（Plymouth）主题
sudo rm -r /usr/lib/hoangducdt /usr/share/polkit-1/actions/org.hoangducdt.sell.policy   # 外壳的 root 辅助程序及其 polkit 规则
```

已安装的软件包保持不变；已移除的软件包不会自动重新安装。若要完全回退，请使用安装前创建的快照。
每次安装都会在其备份文件夹中保留安装前后的软件包列表；该次安装新增的软件包：
`comm -13 packages-before.txt packages-after.txt`。

## 故障排除

- **图形界面打不开**：安装程序会自动切换到文字界面；原因记录在 `~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`。也可以直接运行
  `install.sh --tui`。
- **某个部分失败**：查看 `~/.local/state/hoangducdt-dot/logs/install-latest.log`；在图形安装程序中点击 "重试失败的部分"。无法构建的 AUR 软件包
  只会被报告——之后用 `paru -S <软件包>` 安装。
- **重启后看不到状态栏**：用 `qs log -c hoangducdt` 查看错误；如果日志提示 Qt 版本不匹配，系统会在每次 Qt 更新后
  在后台自动重新构建 quickshell（`journalctl -u hoangducdt-quickshell-rebuild`）；仍不匹配则手动重新构建：设置 →
  关于 → 安装后待完成的事项，或运行本仓库中的 `scripts/rebuild-quickshell.sh`（重新安装 quickshell 软件包无法解决：仍是基于旧
  Qt 构建的版本）。在 kitty 中手动运行 `qs -n -c hoangducdt` 可立即看到错误。
- **niri 无法启动 / 报告配置错误**：`niri validate -c ~/.config/niri/config.kdl`；外壳每次修改 `config.kdl` 都会在
  `~/.local/state/hoangducdt/niri-backups/` 中留下备份。
- **SDDM 起不来（黑屏）**：SDDM 在 30 秒内崩溃超过 2 次时，tty1 会自动打开文字登录；否则按 Ctrl+Alt+F2。
  登录后查看 `journalctl -b -u sddm`；暂时不用 SDDM：`sudo systemctl disable sddm`（下次启动进入 TTY，输入
  `niri-session` 进入桌面），修好后 `sudo systemctl enable sddm`。
- **完全进不了图形界面**：在 TTY（Ctrl+Alt+F2）登录并阅读 `~/.local/state/hoangducdt-dot/logs/install-latest.log`。

## 结构

```text
install.sh          入口：一次 sudo，临时挂载磁盘供浏览，打开界面，运行引擎
engine/run.sh       --list / --options / --detect / --run ids --set KEY=VALUE [--dry-run]
lib/common.sh       模块用的函数（pacman + 与 TTY 分离的 AUR 构建、备份 + manifest、链接、--dry-run），lib/detect.sh（磁盘、网卡、GPU）
lib/i18n.tsv        越南语/英语/中文翻译（界面 + lib/i18n.sh）；模块用 "# title[en]:"、"# desc[zh]:"、"# label[en]: KEY | …" 翻译
lib/tui.sh          文字界面
installer/          图形界面（Quickshell）
modules/NN-<id>.sh  每个部分：头部（# title/desc/warn/default/group/required/option）+ main()
packages/*.txt      按组划分的软件包列表
home/               配置文件，一一链接到 $HOME（home.copy：复制而非链接；home.local：原机器专用）
scripts/restore.sh  撤销一次安装（install.sh --restore）
lib/plan.sh         安装前系统上的更改列表（install.sh --plan，两种界面中的框）
config.env          各选项的默认值
tests/              node --test 'tests/*.test.js'（引擎，每个模块用假命令以 dry-run 运行）
```

添加一个部分：创建 `modules/NN-<id>.sh`，写好头部（选项用 `# option: KEY | kind | 默认值 | 标签`）和 `main()`，
所有改动都使用 `lib/common.sh` 的 `as_root`/`run`/`pkg_install`。两种界面会自动显示新部分。详情：
[CONTRIBUTING.Zh.md](CONTRIBUTING.Zh.md)；提问：
[Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions)；报告安全问题：[SECURITY.Zh.md](SECURITY.Zh.md)；行为准则：[CODE_OF_CONDUCT.Zh.md](CODE_OF_CONDUCT.Zh.md)；无障碍：[ACCESSIBILITY.Zh.md](ACCESSIBILITY.Zh.md)。

## 安装之后

- 外壳的 Settings：`Mod+Shift+S`。快捷键：Settings → 快捷键；登录/锁屏：Settings → 登录。
- 显示器：niri 会自动识别；在 Settings → 显示器 中调整。
- Discord、Steam 只有在你**登录过**账号之后才会在登录时自动启动（最小化到托盘）——第一次请从启动器打开。
- 符号链接形式的配置：在机器上修改即修改仓库（`git -C ~/dotfiles commit -am "…"`）；`home.copy` 中的文件是本机
  自己的副本，不在仓库中。

## 许可证

MIT——见 [LICENSE](LICENSE)。
