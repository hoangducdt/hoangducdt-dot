<div align="right">
  <a href="ROADMAP.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ROADMAP.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ROADMAP.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# PROJECT ROADMAP — hoangducdt-dot (dotfiles + installer)

> **OPERATING RULES & TOKEN SAVING (MANDATORY FOR AI AGENTS):**
>
> 1. **Status:** `[ ]` = not done / in progress (in sections 1–4). Done and tested → mark `[x]` and **move the line to `docs/DONE.md`** (do not read that file when starting new work); the log lives in `docs/X.Y-*.md`.
> 2. **Minimal-read principle (Strict Context Isolation):** when asked to do item `X.Y`, read **ONLY** the spec file linked at that item (`docs/X.Y-*.md`) and the source files listed inside it. **NEVER** read the whole `docs/` directory or unrelated items. To find another file: look it up in `docs/architecture.md` first.
> 3. **Size limit & splitting rule (Atomic Task Rule):**
>    - Each file in `docs/` serves **one single goal**, at most **<= 120 lines and <= 15KB** (or a scope of **<= 3 code/config files**).
>    - If an item exceeds this threshold while planning or executing, you **MUST stop and split** it into sub-items (`X.Y.1`, `X.Y.2`...) with matching `docs/` files before writing code.
> 4. **Update after finishing:** write progress/technical notes into the matching `docs/X.Y-*.md` file (status `[x] Done`), mark `[x]` and move the line to `docs/DONE.md`. Template for a new item: `docs/_TEMPLATE.md`.
> 5. **Labels `CRITICAL`/`HIGH`/`MEDIUM`/`LOW`** next to an item = severity per `docs/4.3-pre-release-audit.md`; work from high to low.
> 6. **Multi-step / multi-session work:** the item file has a **"▶ LÀM TIẾP TỪ ĐÂY"** section (what is done, what is in progress, running processes, next command) — update it at every commit and before stopping. Do not renumber old items; new work goes into that item's own file. Full general rules: `CLAUDE.md`.

---

## 1. Core architecture & system installation (Shell / Installer)

- *(no open work — done: `docs/DONE.md`)*

## 2. Niri config & Wayland session (Dotfiles)

- *(no open work — done: `docs/DONE.md`)*

## 3. Quickshell UI (Shell UI & Modules)

- *(no open work — done: `docs/DONE.md`)*

## 4. Optimization & pre-release verification

- [ ] `4.31` `HIGH` Fixes for audit round 6 — installer (Steam running reports ok, the text UI applies the saved choice instead of the displayed value, `options.env` `eval`, `--restore` manifest, font always "missing", `--doctor` reports wrongly) → `docs/4.31-audit6-fixes.md`
- [ ] `5.9` `LOW` Community release: README screenshots/GIFs, tag + changelog, Discussions → `docs/5.9-community-release.md`
- *(audit `4.3` / round 6 (shell + shared fixes: `4.30*`) + history reset `4.3.1` + work shared by both repos: `../hoangducdt-sell/ROADMAP.En.md`)*
