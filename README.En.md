<div align="right">
  <a href="README.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="README.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="README.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Hoàng Đức Dot

[![CI](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/hoangducdt/hoangducdt-dot/actions/workflows/ci.yml)
![License](https://img.shields.io/badge/license-MIT-green)

> Installs **a whole system** on CachyOS "No Desktop" with one command: niri + the
[Hoàng Đức Sell](https://github.com/hoangducdt/hoangducdt-sell) shell, kitty, fish, fonts, a
Vietnamese input method, apps, and a login screen and lock screen in the same style. The installer
has a step-by-step graphical interface (with a text fallback) and detects drives, network cards and
GPUs by itself. Once it is done, reboot into a complete system.

| Pick what to install | This machine | Summary |
| --- | --- | --- |
| ![Step 1](docs/screenshots/installer-step0.jpg) | ![Step 3](docs/screenshots/installer-step2.jpg) | ![Summary](docs/screenshots/installer-step4.jpg) |

![The shell after installing (opening the app launcher, the dashboard, the system panel)](https://raw.githubusercontent.com/hoangducdt/hoangducdt-sell/main/docs/screenshots/demo.gif)

## Requirements

- **CachyOS**; the tested edition is **"No Desktop"** (`packages/base-reference.txt`). The kernel `linux-cachyos`,
  limine bootloader, btrfs + snapper are **recommended, not required**: if missing, the installer only warns
  and skips the parts that depend on them (the snapshot before installing, the snapshot entries in the boot
  menu). On a machine that already has another desktop the installer asks again before going on.
- A normal account with `sudo` rights (do not run it as root — the installer calls sudo itself) and a
  network connection.
- The installer installs what it needs: **niri ≥ 26.04**, **Quickshell 0.3.2 from the repo** (or
  `quickshell-git` from the AUR if you choose it, see [`QS_BUILD`](#quickshell-build-qs_build)), **paru** for AUR packages (from the CachyOS repo; yay is left alone unless you choose to remove it).
- Before installing anything, the installer checks the machine and lists **everything** missing at once: it stops when the
  system is not CachyOS, there is no pacman, the niri in the repo is older than 26.04, or `/` has less than 15 GB free (a first install — on a machine installed before, `--repair` / `--resume` / `--config` are only warned); it only warns about a missing
  kernel `linux-cachyos`, limine, btrfs, snapper, less than 4 GB of RAM, running on battery, or a BIOS boot. To install
  on another system anyway (at your own risk): `DOT_PREFLIGHT=warn ~/dotfiles/install.sh`.

## Before installing: take a snapshot

The installer changes many system files (see [What changes on the system](#what-changes-on-the-system)).
`--restore` undoes most of it, but the surest way back is a btrfs snapshot. On a machine with btrfs + snapper
(a `root` config, present on CachyOS installed with btrfs) **the installer takes a snapshot itself** before every
real install and records the snapshot number next to the backup; without them it says so once and installs
anyway. To take one more snapshot yourself:

```sh
sudo snapper -c root create -d "before hoangducdt-dot"
```

## Installing on a new machine

1. Install CachyOS and pick **No Desktop**.
2. Log in on the TTY, get a network connection (`nmtui` for Wi-Fi), then:

   ```sh
   sudo pacman -S --needed git
   git clone https://github.com/hoangducdt/hoangducdt-dot ~/dotfiles
   ~/dotfiles/install.sh --dry-run    # preview, changes nothing
   ~/dotfiles/install.sh
   ```

3. Type the sudo password once. The graphical installer opens:
   - each step is a group (**System → Applications → This machine → AI**): turn each part on or off; the
     options of a part that is on show right under it (drives to mount, network, packages, GPU,
     folders…);
   - folder fields have a **Choose** button to browse drives (even unmounted ones — opened read-only
     to look);
   - the **Summary** step lists everything that will be installed; **Install** runs it all in one go,
     with a progress bar, the state of each part and a log; when done press **Restart**.
4. Several screens: drag the title bar (or press the arrows) to move the installer to the screen you
   want.

If the graphical interface cannot open, the installer switches to the **text interface** by itself
(type numbers to toggle parts, then answer each option; Enter = keep the default).

| Command | |
| --- | --- |
| `install.sh` | graphical interface (cage + Quickshell), text fallback |
| `install.sh --gui` | same as `install.sh` (the graphical interface, asked for explicitly) |
| `install.sh --tui` | text interface |
| `install.sh --all` | no questions: installs every part that is on by default, with the values in `config.env` |
| `install.sh --dry-run` | only prints what it would do (combines with the commands above); its own log `dry-run-latest.log`, the real install's logs untouched |
| `install.sh --lang en` | installer language: `vi`, `en`, `zh` (default from `$LANG`; both interfaces let you choose at the first step) |
| `install.sh --list` | lists the parts |
| `install.sh --plan [<id>,…]` | prints the list of every file, directory, service, group and firewall rule on the system that those parts (default: the parts that are on) would change; changes nothing |
| `install.sh --update` | updates the repo and the shell, re-links the config (see [Updating](#updating)) |
| `install.sh --rollback` | goes back to before the last `--update` (repo, shell, links) |
| `install.sh --resume` | continues the parts of the last install that did not finish (failed or cut off), with the saved picks |
| `install.sh --repair <id>` | runs one or a few parts again (e.g. `login,home`, ids from `install.sh --list`) with the saved picks |
| `install.sh --repair <id> --set KEY=value` | changes one saved option, then runs that part again (e.g. `--repair onedrive --set ONEDRIVE_DIR=~/Cloud`) |
| `install.sh --config <file>` | installs without a question: the file has a `MODULES=base,…` line (ids from `install.sh --list`) and `NAME=value` lines for the options, `#` starts a comment |
| `install.sh --aur-review [<package>…]` | read and review the PKGBUILDs of the AUR packages that will be built (see [AUR packages](#aur-packages-built-without-the-sudo-ticket-pkgbuilds-can-be-reviewed-beforehand)) |
| `install.sh --report` | writes a report file to attach to a bug report (host, user, IPs, passwords masked) |
| `install.sh --version` | the installer's version and the installed shell's (changes: `CHANGELOG.md`) |
| `install.sh --doctor` | quick check of niri, the shell and Qt, plus the warnings in the shell's log |
| `install.sh --restore [<run>]` | undoes one install run (see [Uninstall / restore](#uninstall--restore)) |
| `install.sh --uninstall` | takes away what the installer and the shell added, undoing every run newest first; the packages the runs added are only listed, with the command to remove them |

Logs: `~/.local/state/hoangducdt-dot/logs/install-latest.log` (progress: `~/.local/state/hoangducdt-dot/logs/install-events-latest.log`, graphical interface:
`~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`), readable by your account only.

## Trying it in a virtual machine

To preview without touching a real machine: a QEMU/KVM virtual machine (virt-manager, GNOME Boxes) or VirtualBox,
**UEFI**, 4 cores, ≥ 8 GB RAM, ≥ 40 GB disk, with 3D acceleration on (virtio-gpu + OpenGL in virt-manager; VMware SVGA in
VirtualBox — niri needs OpenGL ES; without 3D acceleration in the virtual machine niri may not start — not verified).

1. Download the CachyOS ISO, install it as **No Desktop**, btrfs file system, limine bootloader (the defaults of the CachyOS installer).
2. Take a snapshot of the virtual machine (the hypervisor's snapshot — going back is instant, to try again from the start).
3. Follow [Installing on a new machine](#installing-on-a-new-machine). The installer detects the virtual machine and installs the guest tools (copy/paste,
   resizing the screen with the window).
4. Try the removal: `~/dotfiles/install.sh --uninstall --dry-run`, then without `--dry-run`.

## Parts

| Part | Default | What it does |
| --- | --- | --- |
| Core system | always | enables multilib, `pacman -Syu`, core packages (`packages/core.txt`), paru; options (default: leave as is): remove other terminals, zsh, yay (`packages/remove.txt`), review the PKGBUILD before building AUR packages (`AUR_REVIEW`) |
| GPU driver | on | detects NVIDIA / AMD / Intel (`packages/nvidia.txt`, `amd.txt`, `intel.txt`) |
| Language, time & keyboard | off | system language, time zone (network time), keyboard layout for niri / the login screen / the console; empty = keep |
| Hoàng Đức Sell shell | on | clones the shell and runs its `scripts/install.sh` (every package group); option to pin Quickshell (`QS_PIN`) |
| User config | always | puts `home/` into `$HOME` (old files → `~/.dotfiles-backup/`), the shell's niri fragments |
| Look & fish | on | dark GTK, cursor, mono font; fish plugins (fisher); option (default: leave as is): fish as the login shell (`LOGIN_SHELL`) |
| Login screen | on | the shell's own login screen, built on the computer, with a rescue screen (skipped when the shell is not installed) |
| Lotus input method | on | fcitx5 + Lotus |
| Apps / Games / Development | on / off / off | the whole group or pick each program |
| Wallpapers | off | [hoangducdt-wallpapers](https://github.com/hoangducdt/hoangducdt-wallpapers) into `~/Pictures` |
| KDE Connect | off | connect your phone (notifications, clipboard, file sharing, media control); daemon started at login, ports 1714–1764 TCP/UDP opened to private networks only |
| Wired network | off | pick the card, DHCP or static IP, DNS (for every connection, Wi-Fi too), DNS-over-TLS |
| Data drives | off | pick the detected drives and where to mount them → `/etc/fstab` by UUID (`nofail`) |
| Docker | off | Docker + Docker Compose, with the data folder (images, containers, volumes) you choose; changeable later in the shell's Settings → Docker |
| Steam libraries | off | game library folders (typed or picked) |
| OneDrive | off | the shell's OneDrive: pick the drive and folder (`~/OneDrive` by default), files download only when opened. Sign in under Settings |
| Google Drive | off | the shell's Google Drive: pick the drive and folder (`~/GoogleDrive` by default), files download only when opened. Sign in under Settings |
| Scheduled backup | off | restic: home every day into a folder you choose (best on another drive), keeps 7 days / 4 weeks / 6 months |
| Ollama / Claude Code / Codex / Antigravity | off / off / off / off | local AI models (CUDA / ROCm / Vulkan by GPU, model folder of your choice); the Claude Code CLI; the Codex CLI (`openai-codex`) + the ChatGPT app (`chatgpt-desktop`); Google Antigravity (`antigravity`) + its CLI (`antigravity-cli`) |
| RGB lighting | off | OpenRGB + the `i2c-dev` module at every boot (RAM / motherboards on SMBus) — every program of the logged-in user can read / write the I2C / SMBus buses; turn it on and pick the effects in the shell's Settings → RGB lighting |
| Printers | off | CUPS (runs when something prints), the add-printer window, Gutenprint + HP drivers, network printers found |
| Fingerprint sensor | on automatically when a reader is present | `fprintd` (+ `python-gobject`) to unlock the lock screen by fingerprint; add / delete fingers in Settings → Notifications & Power |
| Laptop: lid | on when there is a battery | closing the lid: suspend / hibernate (when the machine can) / lock / nothing, on battery and plugged in; docked: ignored |
| Secure Boot (own keys) | off | sbctl: only with the firmware in Setup Mode — keys made and enrolled (Microsoft's too), bootloader / kernels signed, re-signed by pacman |
| System services | always | NetworkManager, bluetooth, power-profiles, ufw (optional), psd (optional), pkgfile, plocate (file search); SSD TRIM, SMART, firmware checks, out-of-memory guard, zram when there is no swap |

The defaults of the "This machine" parts are in `config.env` (empty = typed in the installer). A part
with a warning (the `# warn:` line of `modules/NN-*.sh`) shows that warning in the installer before
anything is installed.

### Using another shell

> **Best with the Hoàng Đức Sell shell.** This installer is built and tuned for the project's own shell: theme,
> keybinds, login screen, updates and `--doctor` all fit it. Another shell still works, but loses those
> parts.

The **Hoàng Đức Sell shell** part can be unchecked: the installer still installs niri, kitty, fish, fonts, the
input method, apps and configuration, but does not clone the shell and does not install the shell's login screen
(the Login screen part skips itself and shows ⚠), `--update` only updates the configuration, and `--doctor`
skips the shell check. The shell you choose takes care of the bar, notifications, screen lock and polkit agent
itself: start it from `~/.config/niri/cfg/autostart.local.kdl` (a per-machine file, not in the repo). The
`sell-*.kdl` files that `config.kdl` includes are then left empty; a few keybindings call
`qs -c hoangducdt ipc …` (Mod+Shift+S, Mod+Ctrl+Return, Mod+Alt+L, the media keys) and do nothing — change them
in `~/.config/niri/cfg/keybinds.kdl`.

## What changes on the system

Before installing, both interfaces show a **Changes to the system** box: the exact list of files, directories,
services, groups, login shell and firewall rules that your choices will change (the text interface asks `[y/N]` again
after the list). Preview without opening the interface: `~/dotfiles/install.sh --plan` (or `--plan sell,drives`).
Everything in that list is put back by `--restore` exactly as before, down to every byte and file permission (an automated test covers the whole
install → undo round trip); installed packages are only listed with the command to remove them, never removed automatically.

| Part | Change | `--restore` |
| --- | --- | --- |
| Core system | adds `[multilib]` to `/etc/pacman.conf` (when missing) | puts the old file back |
| Core system | only when you choose it: removes alacritty, konsole, foot, wezterm, gnome-terminal, xterm (`REMOVE_TERMINALS`), zsh (`REMOVE_ZSH`: if the login shell is zsh it is switched to fish first), yay (`REMOVE_YAY`) | packages not reinstalled; login shell back only if the old shell still exists |
| Look & fish | only when you choose `LOGIN_SHELL=fish`: the login shell is switched to fish | back to the old shell |
| Hoàng Đức Sell shell | only when you choose `QS_BUILD=git` / `release` different from the installed one: switches between the `quickshell` and `quickshell-git` packages | packages not switched back (`QS_BUILD` next time) |
| Hoàng Đức Sell shell | only when you choose `QS_PIN=yes`: adds `quickshell` to `IgnorePkg` in `/etc/pacman.conf` | puts the old file back |
| User config | same-named files in `$HOME` moved to `~/.dotfiles-backup/<time>/` | puts them back |
| Login screen | the shell's login screen (`/usr/lib/hoangducdt/login`, the `sell-login` service, its PAM, D-Bus and polkit files and system accounts), the root helper `/usr/lib/hoangducdt/login-ctl`; takes the place of the login screen in use (SDDM, GDM, LightDM…) from the next start, `getty@tty1` enabled; the `sddm` package is removed once a sign-in works | the shell's screen is turned off and the one before comes back (SDDM is installed again if it was removed, which needs a network); while a session opened from it is running, the command that removes it for good after a restart is printed |
| Lotus input method | the `fcitx5-lotus-server@<user>` service reads the keyboard and sends keys through `/dev/uinput` | service switched off again |
| Development | enables Docker, adds you to the `docker` group (the same as root); with `dotnet-sdk` picked: .NET SDKs 11 and 10 as Arch packages, 9 as an AUR package (Microsoft's build); plus Microsoft's SDK 10.0.4xx (downloaded and sha512-checked by root) in `/usr/share/dotnet` next to Arch's — `sdk/` and `sdk-manifests/` only, on Arch's runtimes (Arch's packages have only the 1xx band — projects pin SDK 10.0.4xx, C# Dev Kit needs 10.0.400 or later); listed in `/usr/share/dotnet/.hoangducdt-dot-sdk10`, removed again by `--restore` / `--uninstall`; the `~/.dotnet` environment files an older version wrote are removed | docker service and group back as before; Microsoft's SDK 10.0.4xx removed, the SDKs of Arch / AUR packages kept |
| Wired network | `/etc/systemd/network/10-lan.link` (renames the card), enables `systemd-resolved`, changes or creates the NetworkManager profile `Wired`, global DNS `/etc/NetworkManager/conf.d/zz-hoangducdt-dns.conf` and `/etc/systemd/resolved.conf.d/zz-hoangducdt-dns.conf` (every name goes through the DNS picked, with no fallback besides the providers you pick) | `10-lan.link`, resolved, the `Wired` profile back as before, the global DNS removed |
| Data drives | adds `UUID=… <mount point> auto nosuid,nodev,nofail,x-gvfs-show 0 0` lines to `/etc/fstab` (NTFS/BitLocker skipped unless you pick them) | puts the old file back |
| Docker | with a folder chosen: `/etc/systemd/system/var-lib-docker.mount`, `var-lib-containerd.mount` and both services' `zz-hoangducdt-data.conf`; turns `docker.service` on, adds you to the `docker` group | `--restore` removes the units and turns the service off; the data in the folder stays |
| System services | enables NetworkManager, bluetooth, power-profiles-daemon; the `ufw` firewall (option `FIREWALL`, on by default: blocks every incoming connection, opens SSH by itself when `sshd` is enabled, opens port 53317 TCP/UDP to private networks only for the shell's "Receive files over LAN"); only what the machine lacks: `fstrim.timer` (SSD), `smartd` + `fwupd-refresh.timer` (not in a VM), `systemd-oomd` (when earlyoom isn't there), `/etc/systemd/zram-generator.conf` (when there is no swap), `pkgfile-update.timer`, `plocate-updatedb.timer` (on btrfs: `PRUNE_BIND_MOUNTS = "no"` in `/etc/updatedb.conf`) | services and firewall back as before (added rules removed) |

### AUR packages: built without the sudo ticket, PKGBUILDs can be reviewed beforehand

AUR packages are contributed by users and not vetted by Arch/CachyOS; a maliciously changed PKGBUILD can run any
code with your rights while it builds. The installer keeps that build away from its sudo ticket: `paru -G` only fetches
the PKGBUILD, dependencies come from the repos (read from `.SRCINFO`, the PKGBUILD is not run), `makepkg` runs detached from
the TTY (it cannot use the ticket; no `--syncdeps`), then the installer itself runs `pacman -U` on the package built. The shell's
AUR packages (the input method group) are built this way too when the shell is installed through the installer. The package you
install is still code you trust (its scriptlet runs as root when installed). With the current CachyOS
repos, the packages that come from the AUR are:

| Part | AUR packages |
| --- | --- |
| Core system | `fcitx5-lotus-bin` |
| Lotus input method | `fcitx5-lotus-bin` |
| Apps | `microsoft-edge-stable-bin` |
| Games | `proton-ge-custom-bin` |
| Development | `visual-studio-code-bin`, `rider`, `stably-orca-bin`, `playwright-cli`, `powershell-bin` |
| Codex | `chatgpt-desktop` |
| Antigravity | `antigravity`, `antigravity-cli` |

Installing with the graphical interface: the **Summary** page has an "AUR packages to build" box — exactly the AUR packages of the
chosen parts and software (including the shell's). Choose **Read and approve the PKGBUILDs first** (turns on `AUR_REVIEW=yes`), then
press **Read** on each package: the file list, the PKGBUILD and the other files (next time only what changed) appear right in the
window, then press **Approve** or **Don't approve**. Installing with the text interface: on the first install the installer asks on the TTY
"Read and approve each package's PKGBUILD before it is built? [Y/n]"; Enter means **yes**: it opens the review below right away (including
the shell's AUR packages) and turns on `AUR_REVIEW=yes`; the answer is saved and not asked again. An unattended install
(`--all`, `--config`) does not ask and `AUR_REVIEW` defaults to `no`. You can review again or review more at any time:

```sh
~/dotfiles/install.sh --aur-review            # every AUR package the installer will build (including the AUR packages they need)
~/dotfiles/install.sh --aur-review rider      # only a few packages
```

For each package it shows the file list, the PKGBUILD and the other text files (`.install`, patches…) in `$PAGER`; next time it shows only
what changed since the last review. Answer `y` to approve: the hash of exactly those files is written to
`~/.local/state/hoangducdt-dot/aur-approved.tsv`. Then install with the option **Review PKGBUILDs** (`AUR_REVIEW=yes`,
Core system part): a package not reviewed, or whose PKGBUILD changed since the review, is not built — the installer reports the name,
review it and run that part again with `install.sh --repair <part>`. Once chosen, `--update` and `--repair`
keep it. A package that fails to build is only reported; it does not fail the whole part.

### Pinning the shell version (`SELL_REF`)

The "Hoàng Đức Sell shell" part clones `SELL_REPO` into `SELL_DIR` (`~/.local/share/hoangducdt-sell`).
An installer checked out at a release tag takes the shell's tag of the same name; otherwise the latest
version of the main branch. To install exactly another version (a tag or a commit), set `SELL_REF` in `config.env` or when running:

```sh
SELL_REF=<tag-or-commit> ~/dotfiles/install.sh
```

When pinned, the shell clone is a detached checkout, so a plain `git pull` in it fails; update with
`git -C ~/.local/share/hoangducdt-sell fetch --tags && git -C ~/.local/share/hoangducdt-sell checkout <tag>`.

### Quickshell build (`QS_BUILD`)

The `QS_BUILD` option (Hoàng Đức Sell shell part): `auto` (default) keeps the installed build, and installs the release
build when there is none; `release` uses the repo's `quickshell` 0.3.2 package; `git` uses `quickshell-git` from the AUR (built the way described in
the AUR packages section, `AUR_REVIEW` applies). The two packages conflict, so the installer switches in two steps: the old package is only removed once
the new one is built / downloaded, and if installing the new one fails the old one is installed again. The shell is tested on both builds (weekly CI); the
git build follows Quickshell's main branch so it may be ahead of the API — if you hit an error go back to `QS_BUILD=release` and
`install.sh --repair sell`. With the git build, when Qt changes the machine does not rebuild by itself (an AUR PKGBUILD is not run when
nobody is there): the shell reminds you to run `scripts/rebuild-quickshell.sh`.

### Pinning Quickshell (`QS_PIN`)

The shell is written for **Quickshell 0.3.2**. By default `quickshell` is upgraded like any package; when the machine runs a release other than 0.3,
the shell reports it in **Settings → About → Left to do after the install** (plus a notification at startup) together with how to go back
to 0.3.2. Choose `QS_PIN=yes` (Hoàng Đức Sell shell part) and the installer adds `quickshell` to `IgnorePkg` in
`/etc/pacman.conf` (release build only): `pacman -Syu` no longer upgrades it; when Qt changes the machine rebuilds exactly the installed version by itself (service
`hoangducdt-quickshell-rebuild`). To unpin: run that part again with `QS_PIN=no` (removes the pin the installer added), remove `quickshell` from the `IgnorePkg` line, or `--restore` that install run.

## Keybindings

The repo's niri config (`home/.config/niri/cfg/keybinds.kdl`) goes together with the shell's keys (the
shell generates `~/.config/niri/sell-binds.kdl` and never takes a key bound here). The full list:
Settings → Shortcuts, or `Mod+Shift+Esc`.

| Key | Action |
| --- | --- |
| Mod+Return | kitty |
| Mod+B / Mod+E | Firefox / Sell's file manager |
| Mod+Space (or Mod+Ctrl+Return) | Launcher |
| Mod+Shift+S | Shell Settings (`Mod+,` here moves a window into the column) |
| Mod+Alt+L | Lock the screen |
| Mod+Shift+Q | Power menu |
| Mod+S / Mod+D / Mod+A / Mod+I | System panel / dashboard / quick actions / AI chat |
| Mod+V | Clipboard history |
| Mod+Shift+Return | Wallpaper picker |
| Mod+Shift+Esc | niri's shortcut overlay |
| Mod+Shift+N | Toggle Do Not Disturb (shell) |
| Mod+Shift+P | Turn off the screens (OLED / privacy) |
| Mod+Q | Close the window |
| Mod+O | Overview |
| Mod+1…9 / Mod+Ctrl+1…9 | Go to workspace / move the column to workspace |
| Mod+H/J/K/L or arrows | Move focus |
| Mod+T / Mod+F / Mod+Shift+F | Floating window / maximise column / fullscreen |
| Print / Ctrl+Print / Alt+Print | Screenshot of a region / the screen / a window (shell) |
| Ctrl+Shift+1 / 2 / 3 | Screenshot of a region / the screen / a window (niri) |
| Mod+Alt+R | Record a region of the screen |
| Alt+Tab | Window switcher |
| Mod+Esc | Take the keyboard back when a fullscreen app grabs it |
| Ctrl+Alt+Delete | Quit niri |

`Mod+Shift+R` and `Mod+Ctrl+R` are niri's column/window size keys here, so screen recording and
reloading the shell have no key (use the record button on the bar, or bind a key yourself).

## Updating

```sh
~/dotfiles/install.sh --update   # the repo (git pull --rebase; local edits that clash are kept in git stash), the shell, re-link home/, niri validate
paru -Syu                        # packages
```

The files listed in `home.copy` (the niri, kitty, fish, GTK, starship, fcitx5 configs,
`mimeapps.list`) are **copied**, not linked, because the shell and the apps edit them: after the first
placement the copy in `$HOME` is yours and `--update` does not overwrite it. When the repo has a new
version of such a file, `--update` says so once, with a `diff -u` command to see what changed; to take
it, copy it by hand from `home/`. The other files are symlinks into the repo: editing them on the
machine edits the repo.

`--update` also updates the shell (`git pull`, or moves to `SELL_REF` when pinned) with its required
packages and links; the shell's optional package groups stay as you left them (removed ones are not
installed again).

## Uninstall / restore

Every install run records its changes in `~/.dotfiles-backup/<time>/manifest.tsv`. Each run (including the
installer's "Retry" button and `install.sh --update`) is its own install run with its own backup folder;
`--restore <run>` undoes only that run — to go back further, restore runs from newest to oldest.

```sh
~/dotfiles/install.sh --restore --dry-run         # what undoing the latest run would do
~/dotfiles/install.sh --restore                   # undo the latest run
~/dotfiles/install.sh --restore 20260101-120000   # undo a given run
```

`--restore` goes back from the newest change: it puts old files in `$HOME` back, removes the links
into the repo, deletes unchanged copies (a copy you edited is kept as `<file>.da-sua`), and puts back
or deletes system files (`pacman.conf`, `fstab`, the network files the installer created; when you changed one
after the install, its current version is kept in `/var/lib/hoangducdt-dot/backups/<run>.da-sua/`). It also
undoes the non-file changes: services go back to their previous state (the old login screen,
ufw, docker, systemd-resolved, ollama, NetworkManager, bluetooth, power-profiles-daemon,
pkgfile-update.timer, plocate-updatedb.timer, `fcitx5-lotus-server@<user>`), you are removed from the `docker` group (only if this
run added you), the firewall rules the run added (ssh, Steam LAN, KDE Connect, LocalSend) are deleted (ufw is switched off if it
was off before), the autostart line the run added to `~/.config/niri/cfg/autostart.local.kdl` (KDE Connect…) is removed,
a `Wired` profile the run created is deleted and one it modified gets its old file back
(then `nmcli con reload`), the shell's login screen is turned off, and the login shell goes back to
the old one if it still exists (it usually doesn't: zsh was removed, so the current shell is kept). Then
run `sudo systemctl daemon-reload` and reboot. It does **not** undo (do it by hand if needed):

```sh
chsh -s <old-shell>                                                        # login shell, when the old shell was removed: reinstall it first (pacman -S)
bash ~/.local/share/hoangducdt-sell/scripts/install.sh --uninstall         # the shell's part: symlink, niri includes, lines added to kitty/GTK/fish
sudo plymouth-set-default-theme -R bgrt                                    # the shell's boot (Plymouth) theme
sudo rm -r /usr/lib/hoangducdt /usr/share/polkit-1/actions/org.hoangducdt.sell.policy   # the shell's root helpers + their polkit rule
```

Installed packages stay installed; removed packages are not reinstalled. To go back completely, use
the snapshot taken before installing.
Each run keeps the package lists from before and after it in its backup folder; the packages that run
added: `comm -13 packages-before.txt packages-after.txt`.

## Troubleshooting

- **The graphical interface does not open**: the installer switches to the text interface by
  itself; the reason is in `~/.local/state/hoangducdt-dot/logs/installer-gui-latest.log`. You can also run `install.sh --tui`
  directly.
- **A part failed**: see `~/.local/state/hoangducdt-dot/logs/install-latest.log`; in the graphical installer press "Retry failed
  parts". An AUR package that does not build is only reported — install it later with
  `paru -S <package>`.
- **No bar after rebooting**: `qs log -c hoangducdt` shows the errors; if the log reports a Qt version
  mismatch, the machine rebuilds quickshell in the background after every Qt update
  (`journalctl -u hoangducdt-quickshell-rebuild`); still mismatched → rebuild it: Settings → About → Left
  to do after the install, or `scripts/rebuild-quickshell.sh` in this repo (reinstalling the quickshell package does not fix
  it: it is the same build on the old Qt). Running `qs -n -c hoangducdt` by hand in kitty shows the errors
  right away.
- **niri does not start / reports a config error**: `niri validate -c ~/.config/niri/config.kdl`; each
  time the shell edits `config.kdl` a backup goes to `~/.local/state/hoangducdt/niri-backups/`.
- **The login screen fails**: it opens again in a simple version, then a text rescue screen; when a new version fails twice in a row the
  computer goes back to the one before. Still black: press Ctrl+Alt+F3, log in and read `journalctl -b -u sell-login`; back to the login
  screen from before: `sudo /usr/lib/hoangducdt/login-ctl off`, then restart; install it again: `install.sh --repair login`.
- **No graphical session at all**: log in on a TTY (Ctrl+Alt+F2) and read
  `~/.local/state/hoangducdt-dot/logs/install-latest.log`.

## Layout

```text
install.sh          entry point: sudo once, mounts drives temporarily for browsing, opens the interface, runs the engine
engine/run.sh       --list / --options / --detect / --run ids --set KEY=VALUE [--dry-run]
lib/common.sh       helpers for modules (pacman + AUR builds off the TTY, backup + manifest, links, --dry-run), lib/detect.sh (drives, cards, GPU)
lib/i18n.tsv        Vietnamese/English/Chinese translations (interface + lib/i18n.sh); modules translate with "# title[en]:", "# desc[zh]:", "# label[en]: KEY | …"
lib/tui.sh          text interface
installer/          graphical interface (Quickshell)
modules/NN-<id>.sh  one part each: header (# title/desc/warn/default/group/required/option) + main()
packages/*.txt      package lists by group
home/               config files, linked 1-1 into $HOME (home.copy: copied instead of linked; home.local: the original machine's own)
scripts/restore.sh  undoes an install run (install.sh --restore)
lib/plan.sh         list of changes to the system before installing (install.sh --plan, the box in both interfaces)
config.env          default values of the options
tests/              node --test 'tests/*.test.js'  (engine, every module run dry with fake commands)
```

Adding a part: create `modules/NN-<id>.sh` with a header (`# option: KEY | kind | default | label` for
options) and `main()`, and use `as_root`/`run`/`pkg_install` from `lib/common.sh` for every change.
Both interfaces show the new part by themselves. Details: [CONTRIBUTING.En.md](CONTRIBUTING.En.md);
questions:
[Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions); reporting a security issue: [SECURITY.En.md](SECURITY.En.md); code of conduct: [CODE_OF_CONDUCT.En.md](CODE_OF_CONDUCT.En.md); accessibility: [ACCESSIBILITY.En.md](ACCESSIBILITY.En.md).

## After installing

- Shell Settings: `Mod+Shift+S`. Shortcuts: Settings → Shortcuts; login/lock screen: Settings →
  Login.
- Displays: niri detects them; adjust in Settings → Displays.
- Discord and Steam start at login (minimised to the tray) only **once** you have signed in to
  them — open them from the launcher the first time.
- Symlinked config: editing it on the machine edits the repo (`git -C ~/dotfiles commit -am "…"`);
  the files in `home.copy` are the machine's own copies, not in the repo.

## License

MIT — see [LICENSE](LICENSE).
