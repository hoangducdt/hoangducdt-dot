<div align="right">
  <a href="DONE.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="DONE.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="DONE.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot (dotfiles + installer) — Done

> Work that is finished and tested, moved here from `ROADMAP.md` (same structure). No need to read it when starting new work;
> the log of each item is in its own `docs/X.Y-*.md` file. Unfinished work: `../ROADMAP.md`.

---

## 1. Core architecture & system install (Shell / Installer)

- [x] `1.1` Structure, engine & shared utility functions → `docs/1.1-core-utils.md`
- [x] `1.2` Installer: UI, TUI, pre-install checks → `docs/1.2-deps-check.md`
- [x] `1.3` Dotfile symlinks & safe backup/rollback → `docs/1.3-symlink-rollback.md`
- [x] `1.4` Engine: errors not swallowed, clean stop, no hangs → `docs/1.4-engine-errors.md`
- [x] `1.5` Code downloaded from the Internet does not run under the sudo ticket → `docs/1.5-supply-chain.md`
- [x] `1.6` High-risk modules: ollama, disks, wired network → `docs/1.6-risky-modules.md`

## 2. Niri configuration & Wayland session (Dotfiles)

- [x] `2.1` Niri input, keybindings & basic layout configuration → `docs/2.1-niri-base.md`
- [x] `2.2` Autostart, polkit, portal & Vietnamese input method → `docs/2.2-session-services.md`
- [x] `2.3` GPU compatibility (AMD/NVIDIA/Intel, hybrid) & displays → `docs/2.3-display-gpu.md`

## 3. Quickshell interface (Shell UI & Modules)

- [x] `3.1` Quickshell shell (hoangducdt-sell repo) → `docs/3.1-qs-bar-core.md`

## 4. Optimization & pre-release verification

- [x] `4.1` Separate core configuration from personal customization (Local Overrides) → `docs/4.1-local-overrides.md`
- [x] `4.2` Install docs, shortcuts & troubleshooting → `docs/4.2-docs-onboarding.md`
- [x] `4.3` Pre-release Audit — 5 independent reviewers → `docs/4.3-pre-release-audit.md`
- [x] `4.4` CI: pin actions by SHA → `docs/4.4-ci-pinning.md`
- [x] `4.5` Real install on a fresh machine (2026-12-03: 18/18 modules, mDNS on another machine, Retry button for failed parts) → `docs/4.5-real-install.md`
- [x] `4.5.1` Bugs from the first real install: disks, Steam, Ollama, processes, log → `docs/4.5.1-real-install-fixes.md`
- [x] `4.5.2` Bugs from the second real install: key store (XDG_CURRENT_DESKTOP niri:GNOME) → `docs/4.5.2-real-install-2-fixes.md`
- [x] `4.8` Commits under the user's name, also on cloud machines (git-guard) → `docs/4.8-git-guard.md`
- [x] `4.9` OneDrive: after install there is a profile in OneDriveGUI → `docs/4.9-onedrive-profile.md`
- [x] `4.10` Keep the options chosen at install time for scripts that run later → `docs/4.10-keep-picks.md`
- [x] `4.11` Ollama reuses the old model store on reinstall → `docs/4.11-ollama-models-store.md`
- [x] `4.2.1` Small code leftovers of 4.2 → `docs/4.2.1-small-code-leftovers.md`
- [x] `5.3` App icons before the software name in the install UI (2026-12-03) → `docs/5.3-app-icons.md`
- [x] `5.4` Folders open with Nautilus + pin XDG folders at the top of the sidebar (2026-12-04) → `docs/5.4-nautilus-folders.md`
- [x] `5.2` `--doctor` command: checklist + gathering log warnings (2026-12-03) → `docs/5.2-doctor.md`
- [x] `5.1` Update rolls back automatically when the new shell does not start + `--rollback` (2026-12-03) → `docs/5.1-update-rollback.md`
- [x] `4.12` Fixes from audit round 3 (installer) — HIGH, MEDIUM, LOW done 2026-12-05 → `docs/4.12-audit3-fixes.md`
- [x] `4.7` Remaining robustness, security & performance improvements (done 2026-12-05) → `docs/4.7-hardening.md`
- [x] `5.0` Installer feature proposals — A/B/C all chosen (2026-12-05) → `5.5`, `5.6`, `5.7`
- [x] `5.5` Installer: reliability & recovery — snapshot, --resume, flock, preflight, log, mirror… (2026-12-05) → `docs/5.5-reliability.md`
- [x] `5.6` Installer: nice to have — --update preview, --config, --report, .pacnew, NVIDIA suspend, printer, language/time, laptop lid… (2026-12-05) → `docs/5.6-installer-extras.md`
- [x] `5.7` Installer: could add — --uninstall, --repair, --version/CHANGELOG, restic backup, Secure Boot, LTS kernel, virtual machine, time, screenshot when done… (2026-12-05) → `docs/5.7-installer-optional.md`
- [x] `4.13` Bugs after a clean install: never make the user build quickshell (build automatically at install + after Qt updates; no more `sudo -k`); OneDrive empty `drive_id` (2026-12-05) → `docs/4.13-clean-install-fixes.md`
- [x] `4.14` Fixes from audit round 4 — dot: CRITICAL root service building quickshell + MEDIUM (2026-12-05) → `docs/4.14-audit4-fixes.md`
- [x] `4.14.1` Audit round 4 — dot LOW (2026-12-05) → `docs/4.14.1-audit4-low.md`
- [x] `4.15` `HIGH` AUR packages build on a separate TTY (cannot use the sudo ticket), the installer runs `pacman -U` on the built package — verified for real on 11/11 packages (2026-12-06) → `docs/4.15-aur-no-sudo-ticket.md`
- [x] `4.16` `MEDIUM` Fixes from the 2026-12-05 survey: SDDM helper runs from the root-owned copy, Node 22 test command, tests when run as root (2026-12-06) → `docs/4.16-survey-fixes.md`
- [x] `5.8` Optional KDE Connect module: ports 1714–1764 private network only, daemon at login (2026-12-06) → `docs/5.8-kdeconnect.md`
- [x] `5.9` Community release: README screenshots/GIFs, tag `v1.0.0` + CHANGELOG + Release, Discussions (2026-12-15) → `docs/5.9-community-release.md`
- [x] `5.10` Installer part for the shell feature round of 2026-12-14: plocate database + `plocate-updatedb.timer` (`@` file search), fingerprint module installs `fprintd` when a reader is present (2026-12-14, not verified on a real machine) → `docs/5.10-sell-batch-support.md`
- [x] `5.11` Only the shell’s OneDrive remains — the OneDrive module installs the shell’s `onedrive` group, drops the old client, OneDriveGUI and rclone, and disables them on existing installations (2026-12-19, not yet verified with a real installation) → `docs/5.11-sell-onedrive.md`
- [x] `5.12` Docker part in the installer: choose the data folder, run after the drives are mounted (2026-12-25; code + tests, no real install yet) → `docs/5.12-docker-part.En.md`
- [x] `5.13` The installer keeps up with the shell's own apps: drop packages an app replaces, PNG opens in the shell, `sell-drive` (2026-12-31; clean install on a real machine) → `docs/5.13-follow-sell-apps.En.md`
- [x] `4.17` Language rule + three synchronized documentation versions — shared work, log in the shell repo (2026-12-06) → `../hoangducdt-sell/docs/4.23-three-languages.md`
- [x] `4.18` Pre-install system check: reports everything missing (CachyOS, kernel, limine, btrfs, snapper, niri ≥ 26.04), never half-installs (2026-12-06) → `docs/4.18-preflight-system.md`
- [x] `4.19` Removing terminals/zsh/yay and changing the login shell become options, default: leave as is (2026-12-06) → `docs/4.19-optional-removals.md`
- [x] `4.20` Review the PKGBUILD before building AUR packages (`--aur-review`, `AUR_REVIEW=yes`, including the shell's AUR packages) (2026-12-06) → `docs/4.20-aur-review.md`
- [x] `4.21` Pin Quickshell 0.3.2 (`QS_PIN`, `IgnorePkg`) (2026-12-06) → `docs/4.21-quickshell-pin.md`
- [x] `4.24` Use the installer with another shell: the shell part is optional, `--update`/`--doctor`/the login screen do not break when the shell is missing (2026-12-06) → `docs/4.24-other-shell.md`
- [x] `4.25` Choose the Quickshell build at install: release or `quickshell-git` (`QS_BUILD`), two-step package switch (2026-12-06) → `docs/4.25-quickshell-build-choice.md`
- [x] `4.26` List of changes to the system before installing (`--plan`, box in both interfaces) + install → `--restore` round-trip test (2026-12-06) → `docs/4.26-system-changes-plan.md`
- [x] `4.27` AUR PKGBUILD review: asked on the first install (Enter = yes) (2026-12-06) → `docs/4.27-aur-review-ask.md`
- [x] `4.23` SDDM dying past its start limit → a text login on tty1 (drop-in `OnFailure=getty@tty1`), checked on a VM (2026-12-06) → `docs/4.23-sddm-tty-fallback.md`
- [x] `4.22` Real check of the "community-ready" batch on a clean CachyOS VM, the graphical interface included — 11 bugs found and fixed, a clean reinstall of 9/9 parts in 625 s (2026-12-06) → `docs/4.22-community-vm-check.md`
- [x] `4.28` Audit round 5 fixes — installer: 10 HIGH (unpushed private `.pyc`, `--restore`, AUR review, update, wallpapers, games, pacman lock, background build, doctor, backup) (2026-12-07) → `docs/4.28-audit5-fixes.md`
- [x] `4.28.1` Audit round 5 fixes — installer: 16 MEDIUM/LOW (last-run, pacman lock, test VM, messages in the chosen language, Ollama, OneDrive, Qt hook, rebuilt package, dry-run logs, README/CHANGELOG, narrow window) (2026-12-07) → `docs/4.28.1-audit5-medium-low.md`
- [x] `4.29` Reviewing AUR PKGBUILDs in the installer UI — the groundwork: `aur-review.sh --gui-*`, no TTY question when installing with the window (2026-12-07) → `docs/4.29-aur-review-gui.md`
- [x] `4.29.1` Reviewing AUR PKGBUILDs in the installer UI — the box on the Summary page: Read / Approve / Don't approve (2026-12-07) → `docs/4.29.1-aur-review-gui-ui.md`
- [x] `4.31` Fixes for audit round 6 — installer (Steam running reports ok, the text UI applies the saved choice instead of the displayed value, `options.env` `eval`, `--restore` manifest, font always "missing", `--doctor` reports wrongly) (2026-12-10) → `docs/4.31-audit6-fixes.md`
- [x] `4.35` Fixes for audit round 9 — installer (installer runs from a copy only root can write, `untrusted` kills leftover processes, git ignores the user's configuration, shell installer from a commit root fetches itself, .NET PATH, AurReview remembers "Do not review") (2026-12-15, tests failed first; not verified on a real machine) → `docs/4.35-audit9-fixes.md`
- [x] `4.36` Audit 10 fixes — installer: HIGH 3, MEDIUM 5, LOW 4 (Qt hook, Vulkan when the GPU is not recognised, .NET, preflight, first-login autostart, LocalSend ufw, interrupted `untrusted`, `dot_seal`) (2026-12-17, tests failed first, full CI run locally) → `docs/4.36-audit10-fixes.En.md`
- [x] `4.37` Audit round 11 fixes — installer: HIGH, MEDIUM, LOW (DNS through systemd-resolved, git-guard, CI npm, RGB's I2C access, the OneDrive sign-in step…) (2026-12-20, tests failed first, full CI run locally) → `docs/4.37-audit11-fixes.En.md`
- [x] `4.38` Audit 12 fixes — installer: HIGH 2, MEDIUM 8, LOW 10 (root runs no file from the home, .NET SDK, the shell's new packages on update, `--repair --set`…) (2026-12-22) → `docs/4.38-audit12-fixes.En.md`
- [x] `4.43` `HIGH` Four-party review before v1.0.5 — installer part (wallpapers, copied home files) (2026-12-31; clean install on a real machine, a real update not verified) → `docs/4.43-review-v105.En.md`
- [x] `4.42` `HIGH` Repo tool fixes: `comments.js` hung and corrupted code, git-guard switched on another repo's hooks, hooks broken in a Windows clone (2026-12-27, with tests) → `docs/4.42-repo-tool-fixes.En.md`
- [x] `4.41` Discussion room for several agents (`scripts/agent-room`) and rules for several sessions on one job (2026-12-27, with tests) → `docs/4.41-agent-room.En.md`
- [x] `4.40` Audit 14 fixes — the installer's Docker part: HIGH 1, MEDIUM 6, LOW 3 (`--restore` removes the Docker units and says where the data is, a marker file that is a link, no false warning on a second run, `docker-buildx`…) (2026-12-25, with tests) → `docs/4.40-audit14-fixes.En.md`
- [x] `4.39` Audit 13 fixes — installer: HIGH 5, MEDIUM 4, LOW 11 (`fstab` with no final newline, the user's own git repository in `~/Pictures`, Docker left out but turned on, `--restore` keeps later changes…) (2026-12-23, with tests) → `docs/4.39-audit13-fixes.En.md`
- [x] `4.34` Fixes for audit round 8 — installer (Install button locked, programs in the home folder on the TTY holding the sudo ticket, PATH, .NET, Antigravity, fprintd always installed) (2026-12-15, tests failed first) → `docs/4.34-audit8-fixes.md`
- [x] `4.33` Fixes for audit round 7 — installer `HIGH` (Claude said ✓ when the download failed, fingerprint readers) + tag / Release `v1.0.0` (2026-12-15) → `docs/4.33-audit7-fixes.md`
