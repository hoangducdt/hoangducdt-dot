#!/usr/bin/env bash
# smoke-installer.sh — the graphical installer (demo: nothing is installed) in a real niri, headless
# (cage → niri → qs, software rendering): every step of the wizard shown, then the summary with the AUR
# review on: its packages listed and fetched (paru and pacman faked), Install pressed → held back while
# they wait for a decision; review off → it starts. Fails on any QML / script error.
# Own HOME / runtime dir / session bus, no system bus. Needs: qs, niri, cage, dbus-run-session.
# SMOKE_SHOTS=<dir>: a picture of each run (grim).
set -uo pipefail
dot="$(cd "$(dirname "$0")/.." && pwd)"
for c in qs niri cage dbus-run-session; do command -v "$c" >/dev/null || { echo "smoke-installer: missing $c" >&2; exit 2; }; done
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t"/{bin,home}
cat > "$t/bin/paru" <<'SH'
#!/bin/bash
[ "$1" = -G ] || exit 3
n="${!#}"; mkdir -p "$n"; printf 'pkgbase = %s\n' "$n" > "$n/.SRCINFO"; printf 'pkgname=%s\n' "$n" > "$n/PKGBUILD"
SH
cat > "$t/bin/pacman" <<'SH'
#!/bin/bash
# only these two are missing, and only in the AUR
case "$1" in
    -T) shift; for p in "$@"; do case "$p" in rider|powershell-bin) echo "$p" ;; esac; done; exit 127 ;;
    -Qq) [ $# -gt 1 ] && exit 1 ;;
    -Sp) exit 1 ;;
esac
exit 0
SH
for c in sudo pkexec systemctl; do printf '#!/bin/sh\nexit 1\n' > "$t/bin/$c"; done
chmod +x "$t"/bin/*
bad=""
# run <name> <seconds> <VAR=value…>: one start of the installer → $t/<name>.log
run() {
    local name="$1" secs="$2" rt; shift 2
    rt="$t/r-$name"; mkdir -p "$rt"; chmod 700 "$rt"
    { printf '#!/bin/bash\nexport'; printf ' %q' "$@"; printf '\nqs -p %q > %q 2>&1 &\nsleep %q\n' "$dot/installer" "$t/$name.log" "$secs"
      [ -z "${SMOKE_SHOTS:-}" ] || printf 'grim %q\n' "$SMOKE_SHOTS/$name.png"
      printf 'kill %%1; niri msg action quit --skip-confirmation\n'; } > "$t/$name.sh"
    chmod +x "$t/$name.sh"
    printf 'prefer-no-csd\nhotkey-overlay { skip-at-startup; }\nspawn-at-startup "%s"\n' "$t/$name.sh" > "$t/$name.kdl"
    env -i PATH="$t/bin:$PATH" HOME="$t/home" USER="${USER:-smoke}" LANG=C.UTF-8 DOT="$dot" DOT_LANG=vi XDG_RUNTIME_DIR="$rt" SELL_REPO="$t/no-repo" \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$t/no-system-bus" LIBGL_ALWAYS_SOFTWARE=1 \
        WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
        timeout $((secs + 20)) dbus-run-session -- cage -- niri -c "$t/$name.kdl" > "$t/$name.compositor" 2>&1
    sed -i 's/\x1b\[[0-9;]*m//g' "$t/$name.log" 2>/dev/null
    grep -q 'Configuration Loaded' "$t/$name.log" 2>/dev/null || bad+="[$name] not loaded: $(tail -n 5 "$t/$name.log" "$t/$name.compositor" 2>/dev/null)"$'\n'
    bad+="$(grep -E 'Failed to load configuration|is not a type|unavailable|TypeError|ReferenceError|SyntaxError|RangeError|Cannot assign|Unable to assign|is not defined|is not a function|Cannot read property|Cannot call method|Binding loop|set multiple times' "$t/$name.log" | sed "s/^/[$name] /")"
}
expect() { grep -q "$2" "$t/$1.log" || bad+="[$1] expected: $2"$'\n'; }
[ -z "${SMOKE_SHOTS:-}" ] || { mkdir -p "$SMOKE_SHOTS"; SMOKE_SHOTS="$(cd "$SMOKE_SHOTS" && pwd)"; }
for s in 0 1 2 3; do run "step$s" 3 DOT_INSTALLER_STEP=$s; done
run review 10 DOT_INSTALLER_STEP=99 DOT_INSTALLER_ON=dev DOT_INSTALLER_SET=AUR_REVIEW=yes DOT_INSTALLER_AUTOSTART=1
expect review 'install: held back'
grep -q 'install: started' "$t/review.log" && bad+="[review] started with packages not reviewed"$'\n'
run noreview 8 DOT_INSTALLER_STEP=99 DOT_INSTALLER_ON=dev DOT_INSTALLER_SET=AUR_REVIEW=no DOT_INSTALLER_AUTOSTART=1
expect noreview 'install: started'
[ -z "$bad" ] || { echo "smoke-installer: FAIL" >&2; printf '%s\n' "$bad" >&2; exit 1; }
echo "smoke-installer: OK"
