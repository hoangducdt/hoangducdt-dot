<div align="right">
  <a href="architecture.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="architecture.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="architecture.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Architecture — hoangducdt-dot

How the installer runs. To find a document or a source folder: the lookup table in `AGENTS.md`.
Shell: `../hoangducdt-sell` (an independent repo, installed by `modules/20-sell.sh`; tests here check only the interface with it).

## Install flow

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
