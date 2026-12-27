<div align="right">
  <a href="ACCESSIBILITY.md"><img src="https://img.shields.io/badge/Ngôn%20Ngữ:-Tiếng%20Việt-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="Tiếng Việt" /></a>
  <a href="ACCESSIBILITY.En.md"><img src="https://img.shields.io/badge/Language:-English-blue?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="English" /></a>
  <a href="ACCESSIBILITY.Zh.md"><img src="https://img.shields.io/badge/语言：-中文-red?style=flat-square&logo=GoogleTranslate&logoColor=white" alt="中文" /></a>
</div>

# Accessibility — Hoàng Đức Dot

## Goals

Anyone should be able to install this: if the graphical interface does not work for you, you can install in
text mode or from a configuration file. The project has **not** had an independent accessibility audit and does
not claim conformance to any standard.

This document covers the **installer**. For accessibility in the installed shell (large text, high contrast,
reduced motion, Orca, magnifier…): [hoangducdt-sell](https://github.com/hoangducdt/hoangducdt-sell/blob/main/ACCESSIBILITY.En.md).

## What is supported

- **Text interface** (`install.sh --tui`): type numbers to turn parts on or off and answer each option from the keyboard, no mouse needed.
- **Unattended install** (`install.sh --config <file>` or `--all`): prepare your choices beforehand in a text file.
- **Preview** (`--dry-run`, `--plan`): prints what would change as text, without changing anything.
- **Plain-text logs** in `~/.local/state/hoangducdt-dot/logs/`, to read with the tools you are used to.
- **Three languages**: Vietnamese, English, Chinese (`--lang vi|en|zh`).

## Environment

A fresh CachyOS install, run from a TTY; it also runs in a terminal of an existing session. The commands above
work over SSH, so you can install from another machine that already has your assistive tools (**not verified** with a screen reader).

## Known limitations

- The graphical installer needs a mouse: its buttons cannot be pressed from the keyboard and do not expose names and roles to screen readers yet. Use `--tui`.
- The graphical installer has no large text, high contrast or reduced motion option yet.
- The installer does not set up a screen reader or braille for the TTY. Orca can be installed from the shell's Settings after logging in.
- The login screen has not been checked with assistive tools.

## Reporting a barrier

If something is unusable for you, open an [accessibility issue](https://github.com/hoangducdt/hoangducdt-dot/issues/new?template=accessibility.yml).
Please include what you wanted to do, where you got stuck, and the assistive tool you use (name, version).
Vietnamese, English and Chinese are all fine; you do not need to say anything about your health.

The maintainers review these reports; this is a volunteer project, so no fix date is promised.

## When contributing

- A new option must work in the graphical interface, the text interface and `--config`.
- Do not convey information by colour alone: add an icon or text.
- When an accessibility feature changes, update this document in the same commit.
