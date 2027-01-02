<div align="right">
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="CONTRIBUTING.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="CONTRIBUTING.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Contributing to Hoàng Đức Dot

Thanks for wanting to help. This page explains how to set up a checkout, run the checks and send a
change. The shell (bar, panels, Settings…) lives in its own repo,
[hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell); changes to the shell go there.

## Setting up

You need `git`, `nodejs` (tests), `shellcheck` and `qt6-declarative` (`qmllint`); trying the graphical
installer also needs `quickshell` (the repo version).

```sh
git clone https://github.com/<your-account>/hoangducdt-dot
cd hoangducdt-dot
./install.sh --list                                  # the parts
./install.sh --dry-run                               # a dry run of the whole installer, changes nothing
./install.sh --tui --dry-run                         # the text interface, dry run
DOT=$PWD DOT_INSTALLER_AUTOSTART=1 qs -p installer   # the graphical installer in your running session (demo = dry run)
```

**Never run the real modules on the machine you use.** Try real installs in a virtual machine or on a
freshly installed CachyOS "No Desktop".

## Checks

```sh
node --test 'tests/*.test.js'                                           # engine + every module run with --dry-run, fake commands, isolated HOME
shellcheck -S warning install.sh engine/*.sh lib/*.sh modules/*.sh scripts/*.sh dev/*.sh .githooks/* home/.local/share/hoangducdt-dot/fetch/kitten
npx eslint .   # JavaScript (eslint.config.js; install for the run: npm i --no-save eslint@9 @eslint/js@9 globals)
ruff check .   # Python (ruff.toml)
actionlint     # GitHub Actions workflows
/usr/lib/qt6/bin/qmllint installer/*.qml                                  # CI only blocks syntax errors
scripts/smoke-installer.sh                                                  # the installer window in a headless niri: every step, Install waits for the AUR review
npx markdownlint-cli2 "**/*.md"                                           # config: .markdownlint-cli2.yaml
```

Run the tests as a normal user (the installer refuses to run as root, and CI runs them that way too).
CI runs all of the above on every pull request.

## Rules

1. **Test first, fix the root cause.** Write a test that reproduces the bug (see it fail), then fix it;
   do not hide warnings and do not guess.
2. **Every system change in a module goes through `lib/common.sh`** (`as_root`, `run`, `pkg_install`,
   `pkg_remove_present`, `backup`, `root_write`, `root_append`, `link_home`) so that `--dry-run` touches
   nothing and each change is recorded in `manifest.tsv` for `--restore`. Removing packages: compare
   **exact names** (a `-bin` package can "provide" another name).
3. **Code downloaded from the Internet never gets the sudo ticket**: run it through `untrusted`
   (detached from the TTY), pin its version and check its sha256 where possible.
4. The AUR helper is **paru** (no yay); the only terminal is **kitty**; the shell is **fish**.
5. **UI strings are written in Vietnamese** through `I18n.tr("…")` (QML) / `t "…"` (bash), with one
   Vietnamese⇥English⇥Chinese line in `lib/i18n.tsv`. A new module header needs `# title[en]/[zh]`,
   `# desc[en]/[zh]`, `# label[en]/[zh]` (a test reports missing ones). Risky parts say so in
   `# warn:`.
6. The installer UI follows the shell's style (`installer/Ui.qml`).
7. **Never touch a real config in tests.** The files in `home/` are the live config of a machine
   (symlinked or copied); check niri changes with `niri validate -c` on a copy.
8. **Structural changes** (a new folder, a new module, a main flow): update the lookup table in
   `AGENTS.md` and the flow diagram in [docs/architecture.md](docs/architecture.En.md) in the same commit.
9. **One item per task**: add an item to [ROADMAP.md](ROADMAP.En.md) and a `docs/X.Y-name.md` file from
   [docs/_TEMPLATE.md](docs/_TEMPLATE.En.md) (about 120 lines at most; split into sub-items when larger).
   When done, log the notes in that file and tick `[x]`.
10. Docs, code and package lists talk only about this project.
11. **Three-language docs:** every document at the repository root (except `CHANGELOG.md`, `CREDITS.md`)
    and in `docs/`, `ROADMAP.md` included, comes in Vietnamese (`X.md`, the source), English (`X.En.md`) and
    Chinese (`X.Zh.md`). A change to one goes to all three in the same
    commit; `tests/translations.test.js` fails when they drift apart.
12. **No comments in the code** (tests, scripts and workflows included): the code speaks for itself, the reason
    goes in the docs, the commit or a test's name. `node .agentkit/tools/comments.js` lists them, `--fix` removes them;
    `tests/agent-kit.test.js` refuses them.

## Commits

- An imperative summary line saying **what**; a body saying **why** (and how it was checked when
  useful). Example: `fix(drives): skip a mount point already used in fstab`.
- Commit with your own git identity (`git config user.name` / `user.email`); do not write a specific
  name or email into the repo.
- One complete task per commit: tests and docs go with the change.

## Pull requests

1. Fork and branch from `main`.
2. Run every [check](#checks); attach screenshots for changes to the graphical installer; for module
   changes, say where you tried a real install (VM, new machine) or whether it was `--dry-run` only.
3. Open the pull request as ready for review (not a draft): describe the problem, the fix, how you
   checked it, and the ROADMAP item it belongs to.
4. CI must be green. Reviewers may ask for more tests or for the change to be split.

## Releases

1. A small fix needs no audit; if one is needed, audit only the part that changed. After a large round of features, or when the project owner asks, run the full audit (`docs/4.3-pre-release-audit.md`) on both repos; it must be `READY`. The release page says how far the audit went.
2. `CHANGELOG.md`: rename "Chưa phát hành" (unreleased) to the tag and the date, open an empty one again.
3. Put **the same tag** (e.g. `v1.0.0`, preferably signed: `git tag -s`) on the release commit of **both**
   `hoangducdt-dot` and `hoangducdt-sell`, then push the tags. An installer checked out at a tag installs
   the shell at the tag of the same name (`modules/20-sell.sh`) — installing from a tag never runs the
   newest code on a branch.

## Questions

Questions, ideas and showing off your setup: [Discussions](https://github.com/hoangducdt/hoangducdt-dot/discussions).
Bug reports and concrete feature requests: open a [GitHub issue](https://github.com/hoangducdt/hoangducdt-dot/issues) (attach `~/.local/state/hoangducdt-dot/logs/install-latest.log`
with private details removed). Security problems must **not** go into a public issue — see
[SECURITY.En.md](SECURITY.En.md).

By taking part in the project you agree to follow the code of conduct: [CODE_OF_CONDUCT.En.md](CODE_OF_CONDUCT.En.md).

By contributing you agree that your change is released under the project's MIT license.
