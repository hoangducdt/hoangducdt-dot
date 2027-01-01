<div align="right">
  <a href="architecture.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="architecture.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="architecture.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Architecture — hoangducdt-dot

A map for finding files: check this diagram first, then open only the directory/file you need (do not scan the whole repo).
Shell: `../hoangducdt-sell` (an independent repo, installed by `modules/20-sell.sh`; tests here check only the interface with it).

## Diagram 1 — Structure & main modules

```mermaid
mindmap
  root((hoangducdt-dot))
    install.sh
      sudo -v · root-only copy in /run – lib/trust.sh · network/desktop preflight
      cage + installer/ or lib/tui.sh
      --update – lib/update.sh: preview, try the shell, roll back automatically · --rollback · --restore · --doctor – lib/doctor.sh, read-only
      --resume · --repair · --config · --report – lib/report.sh · --uninstall – lib/uninstall.sh · --version · flock
      --aur-review – scripts/aur-review.sh: review the PKGBUILD, hash · text: asked on the first install · --gui-*: Summary page
      --plan – lib/plan.sh: list of changes to the system, changes nothing
    installer/
      shell.qml · wizard.js · Ui.qml · I18n · AurReview reviews PKGBUILDs
      OptionField dir/dirs · FolderPicker
      drives.js temporary drives · valid folders · appicons.js software chip icons
      events.js reads @… lines · state
    engine/run.sh
      --list · --run · --dry-run · --resume-list
      snapper snapshot · packages before/after · last-run · per-part timing
      lines @log @module @progress @status @done
    lib/
      common.sh run · backup · link_home · manifest · plan
      preflight.sh – network, machine, target system CachyOS, niri · untrusted · soft_fail
      redact.sh · uiscale.sh · dur.sh · qshook.sh
      detect.sh GPU · machine
      clouddrive.sh – the shell's OneDrive, Google Drive: packages, build, folder, service
      config.sh · i18n.sh · tui.sh
      dns.tsv · i18n.tsv
    modules/NN-*.sh
      08 language · 10 core · 15 GPU · 20 sell – QS_BUILD release / quickshell-git
      30 home · 35 style · 40 login – root helper /usr/lib/hoangducdt · 45 input method
      50 apps · 55 games · 56 RGB lighting · 60 dev
      70 network · 71 kdeconnect · 72 drives · 75 steam · 76 onedrive · 77 backup · 78 gdrive
      80 ollama · 81 claude · 82 codex · 83 antigravity · 85 wallpaper · 90 services · 92 printer · 93 laptop · 94 fingerprint · 96 secure boot
    packages/*.txt
      core · apps · dev · gaming
      amd · intel · nvidia · remove
    home/.config
      niri · kitty · fish – functions/fastfetch.fish · starship
      fcitx5 · gtk · fastfetch · mimeapps
    other
      home.copy copied · home.local per-machine
      scripts/restore.sh · aur-build.sh – the shell's AUR packages · quickshell-qt-check – pacman hook → service rebuilds itself + rebuild-quickshell · git-guard + .githooks/ · mdns-peer-test · seed · tests · docs · dev/vinput – virtual mouse + keyboard · agent-room – discussion room for several agents
```

## Diagram 2 — Install flow

```mermaid
flowchart TD
    A["User runs install.sh on a TTY"] --> B["sudo -v, keep the sudo session"]
    B --> SEAL["lib/trust.sh dot_seal: copy the installer into /run (root-only write), continue from there; downloaded code runs through untrusted / ugit"]
    SEAL --> PF["lib/preflight.sh: network? machine, target system (CachyOS, niri ≥ 26.04)? machine already has a desktop?"]
    PF -->|"any ✗ line"| STOP["stop, nothing installed"]
    PF --> C["pacman -Syu + the minimum: cage, quickshell, fonts, paru"]
    C --> D{"UI up within 15 s?"}
    D -->|yes| E["installer/ in cage: choose modules + options"]
    BR["install.sh temporarily mounts unmounted drives (read-only, $RUN/drives)"] -->|"drives.list"| E
    E -->|"drives.js: temp location ≠ mounted; folder on an unmounted drive → Install blocked"| E
    D -->|no| F["lib/tui.sh: text-based choice"]
    AQ["first time: review AUR PKGBUILDs? (TTY) → aur-review.sh"] --> F
    AR["AurReview.qml (Summary): aur-review.sh --gui-list/fetch/show/approve"] -->|"Read · Approve"| E
    PLAN["engine/run.sh --plan → lib/plan.sh: files, services, groups… that will change"] -->|"box: Changes to the system"| E
    PLAN --> F
    E -->|FIFO select| G["engine/run.sh --run ids"]
    F --> G
    CFG["config.env + lib/config.sh"] --> G
    DET["lib/detect.sh: GPU, laptop/desktop"] --> G
    G --> H["modules/NN-*.sh in numeric order"]
    H --> COM["lib/common.sh: as_root, pkg_install, backup, link_home"]
    PK["packages/*.txt"] --> COM
    REV["install.sh --aur-review / Summary page: aur-approved.tsv"] -->|"AUR_REVIEW=yes: build only reviewed packages"| COM
    COM -->|"--dry-run: print only"| LOG
    COM --> SYS["System: pacman/paru packages, systemd services, Sell's login screen, fstab, DNS"]
    COM --> HOME["~ : symlinks from home/ (home.copy: copied), old versions backed up"]
    COM --> MAN["$BACKUP/manifest.tsv"]
    MAN -->|"install.sh --restore / --uninstall"| RST["scripts/restore.sh: undo"]
    UPD["install.sh --update → lib/update.sh: snapshot → sell,home → trial run of the shell"] -->|"shell does not start / --rollback"| RST
    COM --> SELL["../hoangducdt-sell: shell qs -c hoangducdt"]
    H -->|"stdout → tee ~/.local/state/hoangducdt-dot/logs → lines: redrawn lines → @status"| LOG["FIFO events → installer/ display · logs (~/.local/state/hoangducdt-dot)"]
    G -->|"@done ok/fail"| LOG
```
