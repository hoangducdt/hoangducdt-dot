#!/usr/bin/env bash
# Where the installer keeps its own files (sourced by install.sh and engine/run.sh).
# logs hold the machine's addresses, drives, card names: outside the repo, readable by the user only
DOT_LOGS="${DOT_LOGS:-${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/logs}"; export DOT_LOGS
