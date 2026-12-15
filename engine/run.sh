#!/usr/bin/env bash
# Module runner shared by the graphical installer and the text one.
#   run.sh --list                 one line per module: id<TAB>title<TAB>description<TAB>default<TAB>group<TAB>required
#                                 <TAB>detail (technical, "# detail:")<TAB>warning (what it removes/overwrites, "# warn:")
#                                 (default: on | off; "auto" modules decide with their detect())
#   run.sh --options              one line per module option: id<TAB>KEY<TAB>kind<TAB>default<TAB>label<TAB>when<TAB>hint
#                                 (when: "# when: KEY | OTHER=value" / "OTHER!=value", several joined by "&" —
#                                  shown only then; hint: "# hint: KEY | what it is for")
#                                 (header "# option: KEY | kind | default | label"; kind: text, dir, toggle,
#                                  choice:a,b,…, multi:a,b,… (several, comma-joined), drives, iface,
#                                  dirs (several folders, ";"-joined), packages:<group>; default may use config.env vars)
#   run.sh --detect               the machine: drive/iface/gpu lines (lib/detect.sh)
#   run.sh --plan id,id,… [--set KEY=VALUE]…
#                                 what --run would change on the system, nothing run: one line per change,
#                                 kind<TAB>what (file, dir, shellfile, svc <unit> enable|disable, group,
#                                 shell, ufw, nm, mkdir — lib/common.sh plan)
#   run.sh --run id,id,… [--set KEY=VALUE]… [--dry-run]
#       runs the chosen modules in file order; required modules always run. Output:
#         @module <id> start <i> <n> <title>  ·  @module <id> ok|warn|fail <code> <seconds>
#         @progress a b text (from modules)
#         @status text (a progress line a program redraws in place with "\r": git, curl…)
#         @log <path> (first line)  ·  @done ok|fail <failed ids>
#       anything else is log text. A failed required module stops the run.
# Module files: modules/NN-<id>.sh with "# title:", "# desc:", "# detail:", "# warn:", "# default:", "# group:", "# required:" headers and
# a main() function (detect() for default: auto). Titles, descriptions and option labels follow DOT_LANG
# (lib/i18n.sh): "# title[en]:", "# desc[zh]:", "# label[en]: KEY | …"; missing → the Vietnamese one.
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../lib/paths.sh
. "$DOT/lib/paths.sh"
MODDIR="${DOT_MODULES:-$DOT/modules}"
export DOT
# git never asks for a password: under the graphical installer the TTY is hidden, a private or
# renamed repo would hang the install
export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false
# shellcheck source=../lib/i18n.sh
. "$DOT/lib/i18n.sh"
# shellcheck source=../lib/dur.sh
. "$DOT/lib/dur.sh"
LNG=$(dot_lang)

# a header, in LNG when the module has it
hdr() {
    local v=""
    [ "$LNG" != vi ] && v=$(sed -n "s/^# $2\[$LNG\]:[[:space:]]*//p" "$1" | head -n1)
    [ -n "$v" ] || v=$(sed -n "s/^# $2:[[:space:]]*//p" "$1" | head -n1)
    printf '%s\n' "$v"
}
mid() { basename "$1" .sh | sed 's/^[0-9]*-//'; }
modules() { find "$MODDIR" -maxdepth 1 -name '*.sh' | sort; }
# the module files as an array (a repo path with spaces stays one word)
modfiles() { mapfile -t MODS < <(modules); }

list() {
    local f d MODS; modfiles
    for f in "${MODS[@]}"; do
        d=$(hdr "$f" default); d=${d:-off}
        if [ "$d" = auto ]; then
            # shellcheck source=/dev/null  # (a module file)
            d=$( (. "$DOT/lib/common.sh"; . "$f"; if declare -F detect >/dev/null && detect; then echo on; else echo off; fi) 2>/dev/null )
        fi
        local rq; rq=$(hdr "$f" required)
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(mid "$f")" "$(hdr "$f" title)" "$(hdr "$f" desc)" "$d" "$(hdr "$f" group)" "${rq:-no}" "$(hdr "$f" detail)" "$(hdr "$f" warn)"
    done
}

# a per-option header: "# <name>: KEY | text" in file $1 for KEY $3 (name $2, e.g. "label[en]", "when")
keyhdr() {
    awk -v k="$3" -v h="# $2:" 'index($0, h) == 1 { s = substr($0, length(h) + 1); i = index(s, "|"); kk = substr(s, 1, i - 1); gsub(/[ \t]/, "", kk); if (kk == k) { s = substr(s, i + 1); gsub(/^ +| +$/, "", s); print s; exit } }' "$1"
}

options() {
    local f line key kind def label MODS; modfiles
    # the default shown is the pick kept from an earlier install (options.env) when there is one: it is
    # what an option left as shown gets (setopts) — the text installer showed the module's default in
    # brackets and Enter then applied the kept pick (audit 6 R3#BK5-H1)
    loadpicks
    for f in "${MODS[@]}"; do
        while IFS= read -r line; do
            IFS='|' read -r key kind def label <<< "$line"
            key="${key//[[:space:]]/}"; kind="${kind//[[:space:]]/}"; label=$(sed 's/^ *//; s/ *$//' <<< "$label")
            def=$(sed 's/^ *//; s/ *$//' <<< "$def")
            # defaults may name config.env values ("$OLLAMA_MODELS", "$HOME/…") — only names are
            # expanded, nothing in a header is ever run
            def=$( (. "$DOT/lib/common.sh"; expand_vars "$def") 2>/dev/null )
            if [ -n "${SAVED[$key]+x}" ]; then def="${SAVED[$key]}"; def="${def//[$'\t\n']/ }"; fi
            if [ "$LNG" != vi ]; then
                local tl; tl=$(keyhdr "$f" "label[$LNG]" "$key")
                [ -n "$tl" ] && label="$tl"
            fi
            # "# when: KEY | OTHER=value" (or !=, several joined by &): shown only then
            local when hint; when=$(keyhdr "$f" when "$key")
            # "# hint: KEY | …": what the option is for (in LNG when the module has it)
            hint=""; [ "$LNG" != vi ] && hint=$(keyhdr "$f" "hint[$LNG]" "$key")
            [ -n "$hint" ] || hint=$(keyhdr "$f" hint "$key")
            printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(mid "$f")" "$key" "$kind" "$def" "$label" "$when" "$hint"
        done < <(sed -n 's/^# option:[[:space:]]*//p' "$f")
    done
}

# A module's output on its way to the front-ends: a line a program redraws with "\r" (git, curl
# progress — a big clone prints "\n" only at the very end) becomes "@status <text>" (at most ~5 a
# second), terminal colour codes are dropped, and a last line without "\n" is ended (else the
# "@module … ok" after it would be glued to it and never seen). The log file keeps the raw output.
lines() {
    if command -v perl >/dev/null 2>&1; then
        perl -e '
            use Time::HiRes "time"; $| = 1;
            my ($b, $last, $held) = ("", 0, undef);
            sub clean { my $l = shift; $l =~ s/\e\[[0-9;?]*[ -\/]*[@-~]//g; $l =~ s/\e[()][A-Z0-9]//g; $l =~ s/\e[=>78]//g; $l =~ s/[\x00-\x08\x0b-\x1f\x7f]//g; $l }
            sub status { my $l = clean(shift); my $t = time;
                if ($l =~ /\S/ && $t - $last >= 0.2) { print "\@status $l\n"; $last = $t } }
            while (sysread(STDIN, my $c, 65536)) {
                $b .= $c;
                # "\r\n" cut between two reads: that line was a plain one
                if (defined $held) { if ($b =~ s/\A\n//) { print clean($held), "\n" } $held = undef }
                while ($b =~ s/\A([^\r\n]*)(\r\n|\n|\r)//) {
                    my ($l, $e) = ($1, $2);
                    if ($e ne "\r") { print clean($l), "\n" }
                    elsif ($b eq "") { status($l); $held = $l }
                    else { status($l) }
                }
            }
            print clean($b), "\n" if length $b;'
    else
        tr '\r' '\n' | awk '{ print; fflush() }'
    fi
}

# what a log must not keep: lib/redact.sh (shared with install.sh)
# shellcheck source=lib/redact.sh
. "$DOT/lib/redact.sh"
# the newest 10 install logs kept (each run writes one), and 10 dry-run logs apart from them
prune_logs() {
    local p
    for p in install dry-run; do ls -1t -- "$1"/"$p"-[0-9]*.log 2>/dev/null | tail -n +11 | while IFS= read -r o; do rm -f -- "$o"; done; done
}

# A btrfs snapshot of the system before a real install (5.5 A1): snapper's "root" config, kept as
# "important" (its cleanup keeps those longer); its number in the log and in the run's backup
# folder. No btrfs / snapper: said once — --restore undoes most, a snapshot is the surest way back.
# Not for --update (home links and the shell only) nor a dry run.
snapshot_before() {
    [ "${DOT_DRY:-0}" = 1 ] || [ -n "${DOT_UPDATE:-}" ] && return 0
    local n
    if [ "$(findmnt -no FSTYPE / 2>/dev/null)" = btrfs ] && command -v snapper >/dev/null && sudo -n snapper -c root get-config >/dev/null 2>&1; then
        if n=$(sudo -n snapper -c root create -c important -p -d "hoangducdt-dot: trước khi cài ($(basename "$BACKUP"))" 2>/dev/null) && [ -n "$n" ]; then
            mkdir -p "$BACKUP" && printf '%s\n' "$n" > "$BACKUP/snapshot"
            t "Snapshot hệ thống trước khi cài: số %1 (quay lại: chọn nó trong menu khởi động, hoặc sudo snapper -c root undochange %1..0)" "$n"; echo
        else t "Không tạo được snapshot (snapper) — vẫn cài; hoàn tác bằng install.sh --restore"; echo; fi
    else t "Không có snapshot: / không phải btrfs có snapper — hoàn tác bằng install.sh --restore"; echo; fi
}

runmods() {
    local want=",$1," f id req i=0 n=0 failed=() todo=() MODS known="," x; modfiles
    for f in "${MODS[@]}"; do known+="$(mid "$f"),"; done
    # an id that isn't a module (a typo) is refused, not silently skipped
    for x in ${1//,/ }; do [[ "$known" == *",$x,"* ]] || { t "Không có module: %1" "$x" >&2; echo >&2; echo "@done fail $x"; return 2; }; done
    for f in "${MODS[@]}"; do
        id=$(mid "$f"); req=$(hdr "$f" required)
        if { [ "$req" = yes ] && [ -z "${DOT_ONLY:-}" ]; } || [[ "$want" == *",$id,"* ]]; then todo+=("$f"); fi
    done
    n=${#todo[@]}
    # logs hold the machine's addresses, drives, card names: readable by this user only
    local logdir="$DOT_LOGS"; mkdir -p "$logdir" && chmod 700 "$logdir"
    # a dry run's log beside the real ones, never in their place: install-latest.log is what --report
    # and the docs point to (audit 5 R4#6)
    local log pfx=install; [ "${DOT_DRY:-0}" = 1 ] && pfx=dry-run
    log="$logdir/$pfx-$(date +%Y%m%d-%H%M%S).log"
    ln -sfn "$(basename "$log")" "$logdir/$pfx-latest.log"
    echo "@log $log"
    if [ "${DOT_DRY:-0}" != 1 ] && [ "${#SETS[@]}" -gt 0 ]; then savepicks "$log"; fi
    # where this repo is: the shell's Settings → About runs install.sh --update / --restore from it
    if [ "${DOT_DRY:-0}" != 1 ]; then
        local st="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot"
        # (the user's checkout, not the root-owned copy this run runs from — lib/trust.sh)
        mkdir -p "$st" && printf '%s\n' "${DOT_REPO:-$DOT}" > "$st/dot-dir"
    fi
    # one backup dir per run; install.sh --update names it first (DOT_BACKUP: its snapshot points at it)
    export BACKUP="${DOT_BACKUP:-$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)}"
    # the packages before and after the run (explicit, and foreign = AUR / built here): what this
    # install added, to remove by hand if wanted — `comm -13 packages-before.txt packages-after.txt`
    # (5.5 A5)
    pkglist() { [ "${DOT_DRY:-0}" = 1 ] && return 0; mkdir -p "$BACKUP" && { pacman -Qqe; pacman -Qqm | sed 's/$/ (AUR)/'; } 2>/dev/null | sort -u > "$BACKUP/packages-$1.txt"; }
    pkglist before
    snapshot_before
    # what this run is to do, and each part's end (for install.sh --resume: 5.5 A2) — a real install
    # only: a dry run or an --update leaves the record of the last install as it is. A part run again
    # (--only: --repair / --resume) changes only its own line in the record a full install left, so
    # the other parts still left are not forgotten (audit 5 R1#5)
    local lr="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/last-run" rec=0
    if [ "${DOT_DRY:-0}" != 1 ] && [ -z "${DOT_UPDATE:-}" ]; then
        rec=1; mkdir -p "$(dirname "$lr")"
        if [ -z "${DOT_ONLY:-}" ] || ! grep -q '^todo ' "$lr" 2>/dev/null; then
            { printf 'todo'; for f in "${todo[@]}"; do printf ' %s' "$(mid "$f")"; done; echo; } > "$lr"
        fi
    fi
    # how long each part took (5.7 C7): on its result line, and a summary line on screen and in the log
    local times=() t0 sec
    say_times() { [ ${#times[@]} -gt 0 ] && { t "Thời gian từng phần: %1" "$(IFS=,; echo "${times[*]}" | sed 's/,/, /g')"; echo; } | tee -a "$log"; }
    for f in "${todo[@]}"; do
        i=$((i + 1)); id=$(mid "$f"); t0=$SECONDS
        echo "@module $id start $i $n $(hdr "$f" title)"
        # a part left out (soft_fail: an AUR package that didn't build…) marks the module "warn"
        export DOT_WARNFILE="$logdir/.warn-$id"; rm -f "$DOT_WARNFILE"
        # shellcheck source=/dev/null  # (a module file)
        ( set -o pipefail; . "$DOT/lib/common.sh"; . "$f"; main ) 2>&1 | tee -a "$log" | lines
        local rc=${PIPESTATUS[0]}
        sec=$((SECONDS - t0)); times+=("$id $(dur "$sec")")
        # (secrets a program printed — a Wi-Fi key, a token — masked in the log once the part ends)
        redact_file "$log"
        if [ $rec = 1 ]; then
            { grep -v "^$id " "$lr" || true; printf '%s %s\n' "$id" "$([ "$rc" = 0 ] && echo "done" || echo fail)"; } > "$lr.tmp" && mv -f "$lr.tmp" "$lr"
        fi
        if [ "$rc" = 0 ] && [ -s "$DOT_WARNFILE" ]; then echo "@module $id warn 0 $sec"
        elif [ "$rc" = 0 ]; then echo "@module $id ok 0 $sec"
        else
            echo "@module $id fail $rc $sec"; failed+=("$id")
            [ "$(hdr "$f" required)" = yes ] && { pkglist after; say_times; echo "@done fail ${failed[*]}"; return 1; }
        fi
    done
    rm -f "$logdir"/.warn-* 2>/dev/null
    pkglist after; prune_logs "$logdir"
    say_times
    if [ ${#failed[@]} -eq 0 ]; then echo "@done ok"; else echo "@done fail ${failed[*]}"; return 1; fi
}

# a name --set may take: a variable name, declared as an option by a module (# option: NAME |) or
# set in config.env, and none of the shell's / the loader's own
known_opt() {
    [[ "$1" =~ ^[A-Z][A-Z0-9_]*$ ]] || return 1
    case "$1" in PATH|HOME|IFS|USER|SHELL|PWD|OLDPWD|ENV|BASH_ENV|BASH_*|LD_*|PS[0-9]|PROMPT_COMMAND|DOT|DOT_*|SUDO_*) return 1 ;; esac
    grep -qE "^# option: $1 \|" "$MODDIR"/*.sh 2>/dev/null || grep -qE "^$1=" "$DOT/config.env" 2>/dev/null
}

# the options picked (--set) are kept for scripts run later (lib/config.sh reads them over config.env)
# and written to the log; picks of an earlier install not set again are kept
savepicks() {
    local log=$1 st="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot" k line tmp
    mkdir -p "$st" && tmp=$(mktemp "$st/.options.XXXXXX") || return 0
    if [ -f "$st/options.env" ]; then
        while IFS= read -r line; do k=${line%%=*}; [ -n "${SETS[$k]+x}" ] || printf '%s\n' "$line"; done < "$st/options.env" > "$tmp"
    fi
    for k in "${!SETS[@]}"; do printf '%s=%q\n' "$k" "${SETS[$k]}"; done >> "$tmp"
    chmod 600 "$tmp" && mv -f "$tmp" "$st/options.env"
    { printf '==> %s\n' "$(t "Tuỳ chọn đã chọn (lưu ở %1):" "$st/options.env")"
      for k in "${!SETS[@]}"; do printf '    %s=%s\n' "$k" "${SETS[$k]}"; done; } >> "$log"
}

# an option's value for the modules: the --set one, else the pick kept from an earlier install
# (options.env — a part run again, --repair / --resume, passes no --set: the defaults went over the
# picks, and `--repair backup` said no folder was picked), else its default (exported, over config.env)
declare -A SAVED=()
loadpicks() {
    local f="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/options.env" kv k v
    [ -f "$f" ] || return 0
    # shellcheck source=../lib/picks.sh
    . "$DOT/lib/picks.sh"
    while IFS= read -r kv; do
        [[ "$kv" =~ ^([A-Z][A-Z0-9_]*)=(.*)$ ]] || continue
        k="${BASH_REMATCH[1]}"; v="${BASH_REMATCH[2]}"
        # (written with printf %q by savepicks — unquoted, never run: lib/picks.sh, audit 6 R2#M1)
        SAVED[$k]=$(picks_unq "$v")
    done < "$f"
}
setopts() {
    local id key kind def label
    loadpicks
    # (\x1f, not tab: with a whitespace IFS an empty default would merge with the next field)
    while IFS=$'\x1f' read -r id key kind def label _; do
        [ -n "$key" ] || continue
        if [ -n "${SETS[$key]+x}" ]; then export "$key=${SETS[$key]}"
        elif [ -n "${SAVED[$key]+x}" ]; then export "$key=${SAVED[$key]}"
        else export "$key=$def"; fi
        echo "$key" >> "$OPTKEYS"
    done < <(options | tr '\t' '\037')
}

case "${1:-}" in
    --list) list ;;
    --options) options ;;
    --detect) bash "$DOT/lib/detect.sh" ;;
    # the parts of the last install not done (failed, or never reached: stopped / cut off), in order
    --resume-list)
        lr="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/last-run"
        [ -f "$lr" ] || exit 1
        for id in $(sed -n 's/^todo //p' "$lr"); do grep -qx "$id done" "$lr" || printf '%s\n' "$id"; done | paste -sd, -
        exit 0 ;;
    --run)
        # the list is the next word only if it isn't a flag (`--run --dry-run` never runs anything)
        shift
        sel=""
        if [ $# -gt 0 ] && [[ "$1" != --* ]]; then sel="$1"; shift; fi
        [ -n "$sel" ] || { t "--run cần danh sách module (vd: --run base,sell)" >&2; echo >&2; exit 2; }
        declare -A SETS=()
        while [ $# -gt 0 ]; do
            case "$1" in
                --dry-run) export DOT_DRY=1 ;;
                # only the named modules, not the required ones too (install.sh --update)
                --only) export DOT_ONLY=1 ;;
                --set)
                    [[ "${2:-}" == [A-Z_]*=* ]] || { t "--set cần KEY=VALUE (có: '%1')" "${2:-}" >&2; echo >&2; exit 2; }
                    # (an option a module declares or config.env has — never a system variable:
                    # options.env is read back by later scripts — audit 3 R2#11)
                    known_opt "${2%%=*}" || { t "--set: không có tuỳ chọn '%1'" "${2%%=*}" >&2; echo >&2; exit 2; }
                    SETS["${2%%=*}"]="${2#*=}"; shift ;;
                *) t "Tuỳ chọn lạ: %1" "$1" >&2; echo >&2; exit 2 ;;
            esac
            shift
        done
        OPTKEYS=$(mktemp); export DOT_OPTKEYS="$OPTKEYS"
        trap 'rm -f "$OPTKEYS"' EXIT        # (also when stopped half-way)
        setopts
        runmods "$sel"; rc=$?
        rm -f "$OPTKEYS"; exit $rc ;;
    # what a run would change on the system, before it runs (4.26): the same run as a dry run, its
    # output dropped (and its log kept out of the install logs), only the changes it noted
    # (lib/common.sh plan) — "kind<TAB>what…" lines, first seen first, each once
    --plan)
        shift
        pf=$(mktemp) pl=$(mktemp -d)
        trap 'rm -rf "$pf" "$pl"' EXIT
        DOT_PLAN="$pf" DOT_LOGS="$pl" bash "$0" --run "$@" --dry-run >/dev/null 2>&1; rc=$?
        awk -F'\t' '{ k = ($1 == "shellfile" ? "file" : $1) FS $2 FS $3 } !seen[k]++' "$pf"
        # (a module id or option refused: said, like --run)
        [ $rc = 2 ] && { t "Không lập được danh sách thay đổi (xem: engine/run.sh --run %1 --dry-run)" "${1:-}" >&2; echo >&2; exit 2; }
        exit 0 ;;
    # (the comment block at the top, up to its first non-comment line: never drifts when it grows)
    *) awk 'NR > 1 && !/^#/ { exit } NR > 1' "$0"; exit 2 ;;
esac
