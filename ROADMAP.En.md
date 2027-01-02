<div align="right">
  <a href="ROADMAP.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ROADMAP.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ROADMAP.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot (dotfiles + installer)

> - How to work, how to read the docs, size limits: `AGENTS.md`. Template for a new item: `docs/_TEMPLATE.md`.
> - `[ ]` means not done. Done and tested: mark `[x]` and move the line to `docs/DONE.md`; the log lives in the item's file.
> - Labels `CRITICAL`/`HIGH`/`MEDIUM`/`LOW` follow `docs/4.3-pre-release-audit.md`; work from high to low. Do not renumber old items.

---

## 1. Core architecture & system installation (Shell / Installer)

- [ ] `5.15` `HIGH` Sell's login screen replaces SDDM (tried in virtual machines and on a real computer; the release remains) → `docs/5.15-sell-login-screen.En.md`
- [ ] `5.14` `LOW` Qt app look: compare `gtk3`, `xdgdesktopportal`, `qt6ct` so that Sell's file chooser also shows in Qt apps → `docs/5.14-qt-platform-theme.En.md`
- [ ] `4.44` `LOW` Adopt agent-kit (the old git-guard is still to be removed) → `docs/4.44-agent-kit.En.md`

## 2. Niri config & Wayland session (Dotfiles)

- *(no open work — done: `docs/DONE.md`)*

## 3. Quickshell UI (Shell UI & Modules)

- *(no open work — done: `docs/DONE.md`)*

## 4. Audit fixes

- *(no open work — done: `docs/DONE.md`)*

## 5. Optimization & pre-release verification

- *(audit `4.3` / round 6 (shell + shared fixes: `4.30*`) + history reset `4.3.1` (done, in the shell): `../hoangducdt-sell/ROADMAP.En.md`)*
