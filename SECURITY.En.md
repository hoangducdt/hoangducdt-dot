<div align="right">
  <a href="SECURITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="SECURITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="SECURITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Security policy — Hoàng Đức Dot

## Supported versions

Only the latest version on the `main` branch gets security fixes. Please update
(`~/dotfiles/install.sh --update`) before reporting.

## Reporting privately

**Do not open a public issue for a security problem.** Use GitHub's private vulnerability reporting:

1. Go to the **Security** tab of the
   [hoangducdt-dot](https://github.com/hoangducdt/hoangducdt-dot/security) repo.
2. Choose **Report a vulnerability** (Security Advisories) and send the report.

Please include: the version (commit), steps to reproduce, the impact (who can do what), and a fix if
you have one in mind. Do not attach logs without removing private details first (they hold network
addresses, drive and card names). English or Vietnamese are both fine.

Problems in the shell (bar, Settings, the `pkexec` helpers, the AI tab's API keys) go to the
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/security) repo.

## Scope

In scope:

- **How the installer uses root**: `install.sh` (`sudo -v` once, keep-alive, `sudo -k` at the end),
  every `as_root` command in `modules/*.sh`, the temporary read-only drive mounts for browsing
  folders, the run directory and FIFOs between the installer and its interface.
- **Scripts that write system files and configs**: `/etc/pacman.conf`, `/etc/fstab`, the SDDM config,
  networking (`/etc/systemd/network`, NetworkManager), the firewall, systemd services, `lib/common.sh`
  (`link_home`, `backup`, `root_write`), `scripts/restore.sh`, `scripts/onedrive.sh`,
  `scripts/steam-libraries.sh`.
- **Downloaded code and packages**: AUR packages (built without the sudo ticket, PKGBUILD not shown), fisher, the Claude
  Code installer, the shell clone (`SELL_REPO`/`SELL_REF`) and the wallpaper repo.
- **Private data**: the logs in `~/.local/state/hoangducdt-dot/logs/`, the backups in `~/.dotfiles-backup/`.

Out of scope: bugs in CachyOS, niri, Quickshell, SDDM or AUR packages (report them to that project);
risks already documented here and in each part's warning (for example the `docker` group being the
same as root, AUR PKGBUILDs not being shown during the install).

## Response

This project is maintained by one person in their spare time. The aim: acknowledge within about 7
days, assess within about 14 days, and fix serious problems as soon as possible. You will be told
when the fix is on `main`; the advisory is published after that, crediting you if you wish.

## Security design

- **Downloaded code cannot reuse the sudo ticket.** The password is typed once on the TTY; the sudo ticket belongs to that
  terminal, is kept alive only while `install.sh` runs and is dropped (`sudo -k`) when it ends. Third-party code fetched
  from the Internet (AUR packages while building, the Claude Code installer, fisher, rustup) runs detached from the TTY
  (`untrusted`: its own session, no stdin, does not receive the installer's `DOT*` variables), so it cannot use that
  ticket; when it returns, every process it left behind in the session (and in its own systemd scope, when there is a
  user systemd) is stopped. That code still runs as your own account, so it can modify any of your files — that is why,
  right after you type the password and before the first module, the installer copies itself to a root-only directory
  in `/run` and continues from that copy: the TTY holding the ticket never sources, runs or copies as root a file that
  your account could change after downloaded code has run (`install.sh --update` does the same right after pulling the
  new version). The shell's own installer (the sibling project) runs with the ticket because it installs packages — but
  from a copy that root itself fetched, at exactly the commit of the clone from `SELL_REPO`, not from the clone in your
  home folder; pin it with `SELL_REF`. Every git command of the installer runs detached from the TTY and ignores your
  git configuration (`~/.gitconfig`: hooks, `core.hooksPath`, `core.fsmonitor`, templates). AUR packages: the PKGBUILD
  runs only inside `makepkg` detached from the TTY, without `--syncdeps`; dependencies come from the repos per
  `.SRCINFO`, and the installer itself runs `pacman -U` on the package built — a malicious PKGBUILD gets only your
  user's rights while it builds (the package you install is still code you trust: its scriptlet runs as root).
- **Limits.** A process of downloaded code that escapes by itself (via D-Bus / `systemd-run --user`) can still modify
  your files during the install, but cannot touch the root copy that the TTY runs. Code that has run as your account can
  affect a later run that you start yourself (for example by changing the login shell's configuration to capture the
  sudo password) — if you suspect an AUR package or an installed program is malicious, treat that account as compromised.
- **A root service rebuilds quickshell.** The pacman hook `/etc/pacman.d/hooks/hoangducdt-quickshell-qt.hook`
  starts `hoangducdt-quickshell-rebuild.service` (root, no password asked) when Qt is updated and
  quickshell was built on the old Qt. Root uses nothing the login account controls: `git`/`makepkg` run
  as `nobody` in a fresh folder of root's; the PKGBUILD is the tag of the version installed; dependency
  names are checked before pacman gets them (after `--`); the built package is installed only when it is
  named `quickshell`, has no scriptlet, keeps every file under `/usr` and has no setuid/setgid file.
- **Pinned versions and sha256 checks.** fisher is pinned to one version and checked against its
  sha256 before it runs; the whisper model the shell downloads is checked against its sha256 too. Microsoft's
  .NET SDK (Development module) is checked against sha512 from Microsoft's release list (same server as the
  download — it only catches a damaged / truncated file, it cannot replace a signature) and downloaded over
  `https` with a time limit; the installer runs no program in `~/.dotnet`, Claude Code or Codex in the home
  folder while it holds the sudo ticket. `SELL_REF` (a tag or commit) installs exactly a released shell instead of the latest code on the
  branch.
- **What can be undone is backed up.** Files replaced in `$HOME` are moved to
  `~/.dotfiles-backup/<time>/`, system files are saved before a run's first change to them, and both are
  recorded in `manifest.tsv`; `install.sh --restore` undoes a run from that list. **Not** backed up:
  installed/removed packages and the changes in the README's "not undone" list (display manager,
  firewall, docker group, login shell, services, the shell's own install). `--dry-run` only prints and changes nothing.
- **Input is checked before use.** Mount points only under `/mnt` or `/media`, UUIDs only hex
  characters, card names and IP addresses validated; Windows drives (NTFS/BitLocker) are never mounted
  automatically.
- **Private data is protected.** The log folder is readable by its owner only (`700`); the temporary
  run directory is made with `mktemp -d` (random name, owner-only), never a guessable path; drives
  mounted for browsing are `ro,nosuid,nodev,noexec` and unmounted before the install runs.
- **No secrets in the repo.** No key, token or password is committed; `config.env` only holds
  defaults, and the original machine's own files (`home.local`) are not linked.
