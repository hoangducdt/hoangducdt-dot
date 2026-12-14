#!/usr/bin/env bash
# Text front-end of the installer (install.sh --tui, or when the graphical one can't start).
#   tui.sh [--run id,id,…] [--only] [--dry-run]   without --run: pick the language and the modules first;
#                                                 --only: just those modules (install.sh --update)
# Colours: the shell's default dark palette (primary #9ccbfb, text #adafb4). Language: DOT_LANG (lib/i18n.sh).
set -uo pipefail
DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DOT
# shellcheck source=i18n.sh
. "$DOT/lib/i18n.sh"
# shellcheck source=dur.sh
. "$DOT/lib/dur.sh"
SEL="" DRY="" ONLY="" PRESET=()
while [ $# -gt 0 ]; do
    # (--set KEY=VALUE: an answer given beforehand — install.sh --config)
    case "$1" in --run) SEL="${2:-}"; [ $# -gt 1 ] && shift ;; --dry-run) DRY=--dry-run ;; --only) ONLY=--only ;;
        --set) PRESET+=(--set "${2:-}"); [ $# -gt 1 ] && shift ;; esac
    shift
done

bar() {   # bar <done> <total> <width>
    local w=${3:-30} f=$(( $2 > 0 ? $1 * ${3:-30} / $2 : 0 ))
    printf '%s%s%s%s' "$P" "$(printf '█%.0s' $(seq 1 $f) 2>/dev/null)" "$D" "$(printf '░%.0s' $(seq 1 $((w - f))) 2>/dev/null)"
    printf '%s' "$N"
}

P=$'\e[38;2;156;203;251m' D=$'\e[38;2;173;175;180m' G=$'\e[38;2;140;220;150m' R=$'\e[38;2;255;180;171m' B=$'\e[1m' N=$'\e[0m'
cls() { [ -n "${TERM:-}" ] && clear; }

# the language, asked once when nobody chose it (Chinese needs a graphical terminal: the bare
# console has no CJK glyphs)
if [ -z "$SEL" ] && [ -z "${DOT_LANG:-}" ]; then
    langs=(vi en zh); names=("Tiếng Việt" "English" "中文")
    [ "${TERM:-}" = linux ] && { langs=(vi en); names=("Tiếng Việt" "English"); }
    cls
    printf '%s%sNgôn ngữ · Language · 语言%s\n\n' "$B" "$P" "$N"
    for i in "${!langs[@]}"; do printf ' %d  %s%s\n' "$((i + 1))" "${names[$i]}" "$([ "${langs[$i]}" = "$DOT_TLANG" ] && printf ' %s(Enter)%s' "$D" "$N")"; done
    printf '\n%s> %s' "$P" "$N"
    read -r ans || exit 1
    [[ "$ans" =~ ^[1-3]$ ]] && [ -n "${langs[$((ans - 1))]:-}" ] && DOT_LANG="${langs[$((ans - 1))]}"
fi
export DOT_LANG="${DOT_LANG:-$DOT_TLANG}"
i18n_load
export DOT_LANG="$DOT_TLANG"           # (the engine's titles: what this terminal can show)

if [ -z "$SEL" ]; then
    mapfile -t rows < <(bash "$DOT/engine/run.sh" --list)
    declare -a on ord
    for i in "${!rows[@]}"; do IFS=$'\t' read -r _ _ _ def _ _ _ _ <<< "${rows[$i]}"; [ "$def" = on ] && on[$i]=1 || on[$i]=0; done
    # listed group by group, groups in the order they first come (the modules' file order mixes them:
    # a header printed once — audit 7 R4#F6); ord[n-1] = the row shown as number n
    while IFS= read -r g; do
        for i in "${!rows[@]}"; do [ "$(cut -f5 <<< "${rows[$i]}")" = "$g" ] && ord+=("$i"); done
    done < <(printf '%s\n' "${rows[@]}" | cut -f5 | awk '!seen[$0]++')
    while :; do
        cls
        printf '%s%s%s%s\n%s%s%s\n\n' "$B" "$P" "$(t "Hoàng Đức — cài hệ thống")" "$N" "$D" "$(t "Chọn phần cần cài: gõ số để bật/tắt (vd: 5 7), Enter để bắt đầu, q để thoát.")" "$N"
        last=""
        for n in "${!ord[@]}"; do
            i=${ord[$n]}
            IFS=$'\x1f' read -r id title desc def group req _ warn <<< "${rows[$i]//$'\t'/$'\x1f'}"
            [ "$group" != "$last" ] && { printf '\n %s%s%s\n' "$B" "$(t "$group")" "$N"; last="$group"; }
            if [ "$req" = yes ]; then mark="${D}[■]${N}"; elif [ "${on[$i]}" = 1 ]; then mark="${P}[x]${N}"; else mark="[ ]"; fi
            printf ' %2d %s %s%s%s  %s%s%s\n' "$((n + 1))" "$mark" "$B" "$title" "$N" "$D" "$desc" "$N"
            [ -n "$warn" ] && printf '        %s⚠ %s%s\n' "$R" "$warn" "$N"
        done
        printf '\n%s> %s' "$P" "$N"
        read -r ans || exit 1
        [ "$ans" = q ] && { t "Đã huỷ."; echo; exit 0; }
        [ -z "$ans" ] && break
        for k in $ans; do
            [[ "$k" =~ ^[0-9]+$ ]] || continue
            { [ "$k" -ge 1 ] && [ -n "${ord[$((k - 1))]:-}" ]; } || continue
            i=${ord[$((k - 1))]}
            IFS=$'\t' read -r _ _ _ _ _ req _ _ <<< "${rows[$i]}"
            [ "$req" = yes ] && continue
            on[$i]=$(( 1 - ${on[$i]} ))
        done
    done
    for i in "${!rows[@]}"; do [ "${on[$i]}" = 1 ] && SEL="$SEL${SEL:+,}$(cut -f1 <<< "${rows[$i]}")"; done
fi

# AUR packages: read their PKGBUILDs first? (install.sh asks for it — DOT_AUR_ASK — in an interactive
# install: asked here, after the language, and then not again among the options — audit 7 R3#L2)
if [ "${DOT_AUR_ASK:-}" = 1 ]; then
    # shellcheck source=preflight.sh
    . "$DOT/lib/preflight.sh"
    aur_review_ask
fi

# the warnings of what will be installed, once more (asked to go on below, with the system changes)
mapfile -t wrows < <(bash "$DOT/engine/run.sh" --list)
nwarn=0
for r in "${wrows[@]}"; do
    IFS=$'\x1f' read -r id title _ _ _ req _ warn <<< "${r//$'\t'/$'\x1f'}"
    [ -n "$warn" ] || continue
    { [ "$req" = yes ] && [ -z "$ONLY" ]; } || [[ ",$SEL," == *",$id,"* ]] || continue
    [ $nwarn = 0 ] && printf '\n%s%s%s\n' "$B" "$(t "Lưu ý trước khi cài:")" "$N"
    printf ' %s⚠ %s%s: %s\n' "$R" "$title" "$N" "$warn"; nwarn=$((nwarn + 1))
done

# options of the chosen modules (Enter keeps the default shown in brackets)
SETS=("${PRESET[@]}")
declare -A VAL=()          # each option's value so far (for "# when:")
if [ -z "${DOT_TUI_DEFAULTS:-}" ]; then
    mapfile -t opts < <(bash "$DOT/engine/run.sh" --options)
    mapfile -t det < <(bash "$DOT/engine/run.sh" --detect)
    asked=0
    req=","; [ -n "$ONLY" ] || req=",$(bash "$DOT/engine/run.sh" --list | awk -F'\t' '$6 == "yes" { printf "%s,", $1 }')"
    for o in "${opts[@]}"; do
        mid="${o%%$'\t'*}"
        [[ ",$SEL,$req" == *",$mid,"* ]] || continue
        IFS=$'\x1f' read -r _ key kind def label when hint <<< "${o//$'\t'/$'\x1f'}"
        VAL[$key]="$def"
        # (answered just above: kept, not asked twice)
        if [ "$key" = AUR_REVIEW ] && [ -n "${AUR_REVIEW:-}" ]; then SETS+=(--set "AUR_REVIEW=$AUR_REVIEW"); VAL[$key]="$AUR_REVIEW"; continue; fi
        # "# when: KEY | OTHER=value" (or !=, several joined by &): asked only then (the other ones were
        # asked before)
        ok=1
        IFS='&' read -ra conds <<< "${when:-}"
        for c in "${conds[@]}"; do
            [[ "$c" =~ ^([A-Z0-9_]+)(!?=)(.*)$ ]] || continue
            cur="${VAL[${BASH_REMATCH[1]}]-}"
            if [ "${BASH_REMATCH[2]}" = "=" ]; then [ "$cur" = "${BASH_REMATCH[3]}" ] || ok=0
            else [ "$cur" != "${BASH_REMATCH[3]}" ] || ok=0; fi
        done
        [ $ok = 1 ] || continue
        [ -n "${hint:-}" ] && printf '\n %s%s%s\n' "$D" "$hint" "$N"
        [ $asked = 0 ] && { printf '\n%s%s%s%s %s%s%s\n' "$B" "$P" "$(t "Tuỳ chỉnh")" "$N" "$D" "$(t "(Enter = giữ giá trị trong ngoặc, \"-\" = để trống)")" "$N"; asked=1; }
        case "$kind" in
            drives)
                printf '\n %s%s%s — %s\n' "$B" "$label" "$N" "$(t "ổ tìm thấy:")"
                # Windows (NTFS / BitLocker): marked as in the graphical installer ("auto" leaves them out)
                for d in "${det[@]}"; do [[ "$d" == drive* ]] && awk -F'\t' -v on="$(t "đang gắn: ")" -v win="$R⚠ $(t "Phân vùng Windows — chỉ gắn khi đã tắt Fast Startup của Windows")$N" '{
                    printf "   %s  %s  %s  %s%s\n", $2, ($3 != "" ? $3 : "-"), $4, $5, ($7 != "" ? "  (" on $7 ")" : "")
                    if (tolower($4) ~ /^(ntfs|ntfs3|bitlocker)$/) printf "      %s\n", win }' <<< "$d"; done
                printf ' %s%s%s\n' "$D" "$(t "Nhập \"uuid=/nơi/gắn;…\", \"auto\" = mọi ổ vào /mnt/<nhãn> (trừ phân vùng Windows), \"-\" = không gắn ổ nào")" "$N" ;;
            iface) printf ' %s%s%s%s\n' "$D" "$(t "card: ")" "$(printf '%s\n' "${det[@]}" | awk -F'\t' '$1=="iface"{printf "%s ", $2}')" "$N" ;;
            packages:*) printf ' %s%s%s%s\n' "$D" "$(t "\"all\" hoặc tên gói cách nhau bằng dấu cách: ")" "$(sed -e 's/#.*//' "$DOT/packages/${kind#packages:}.txt" | awk 'NF{printf "%s ", $1}')" "$N" ;;
            choice:*) printf ' %s%s%s%s\n' "$D" "$(t "chọn: ")" "${kind#choice:}" "$N" ;;
            multi:*) printf ' %s%s%s%s\n' "$D" "$(t "chọn một hay nhiều, cách nhau bằng dấu phẩy: ")" "${kind#multi:}" "$N" ;;
            dirs) printf ' %s%s%s\n' "$D" "$(t "một hay nhiều thư mục, cách nhau bằng dấu ;")" "$N" ;;
        esac
        while :; do
            printf ' %s%s%s [%s]: ' "$P" "$label" "$N" "$def"
            read -r ans || exit 1
            [ "$ans" = "-" ] && { SETS+=(--set "$key="); VAL[$key]=""; break; }
            [ -z "$ans" ] && break
            # a choice must be one of its values (a typo would install something else / nothing)
            if [[ "$kind" == choice:* ]] && ! [[ ",${kind#choice:}," == *",$ans,"* ]]; then
                printf ' %s%s%s%s\n' "$R" "$(t "chọn một trong: ")" "${kind#choice:}" "$N"; continue
            fi
            if [[ "$kind" == multi:* ]]; then
                bad=""; for x in ${ans//,/ }; do [[ ",${kind#multi:}," == *",$x,"* ]] || bad="$x"; done
                [ -z "$bad" ] || { printf ' %s%s%s%s\n' "$R" "$(t "chọn trong: ")" "${kind#multi:}" "$N"; continue; }
            fi
            SETS+=(--set "$key=$ans"); VAL[$key]="$ans"; break
        done
    done
fi

# what the install will change on the system (4.26), with the options picked; then asked to go on
# (not with --all / --config: no questions)
printf '\n%s%s%s\n' "$B" "$(t "Thay đổi trên hệ thống:")" "$N"
bash "$DOT/lib/plan.sh" "$SEL" "${SETS[@]}" $ONLY | sed "s/^\(  • \)/ $D\1/; s/\$/$N/"
if [ -z "${DOT_TUI_DEFAULTS:-}" ]; then
    printf '\n%s%s%s' "$P" "$(t "Cài? [y/N] ")" "$N"
    read -r ans || exit 1
    [[ "$ans" =~ ^[yYcC] ]] || { t "Đã huỷ."; echo; exit 0; }
fi

echo
# failed until the engine says "@done ok" (an engine that dies without a word is not a success)
cur=0 total=0 title="" status=1 inplace=0 cols=$(tput cols 2>/dev/null || echo 80)
while IFS= read -r line; do
    # a progress line redrawn in place ("@status": git, curl…) — the next real line goes over it
    if [[ "$line" == "@status "* ]]; then st="${line#@status }"; printf '\r\033[K  %s%s%s' "$D" "${st:0:$((cols - 4))}" "$N"; inplace=1; continue; fi
    [ $inplace = 1 ] && { printf '\r\033[K'; inplace=0; }
    case "$line" in
        "@log "*) printf '%s%s%s\n' "$D" "$(t "Log: %1" "${line#@log }")" "$N" ;;
        "@module "*)
            read -r _ id what a b rest <<< "$line"
            # (a result line ends with the seconds the part took: shown beside it — 5.7 C7)
            tm=""; [[ "$what" != start && "$b" =~ ^[0-9]+$ ]] && tm="$D · $(dur "$b")"
            if [ "$what" = start ]; then
                cur=$a total=$b title="$rest"
                printf '\n%s %s%s[%d/%d] %s%s\n' "$(bar $((cur - 1)) "$total")" "$B" "$P" "$cur" "$total" "$title" "$N"
            elif [ "$what" = ok ]; then printf '%s✓ %s%s%s\n' "$G" "$title" "$tm" "$N"
            elif [ "$what" = warn ]; then printf '%s! %s%s%s\n' "$P" "$(t "%1 (thiếu một phần — xem cảnh báo ở trên)" "$title")" "$tm" "$N"
            else printf '%s✗ %s%s%s\n' "$R" "$(t "%1 (mã %2)" "$title" "$a")" "$tm" "$N"; fi ;;
        "@progress "*) read -r _ a b rest <<< "$line"; printf '  %s %s%s%s\n' "$(bar "$a" "$b" 12)" "$D" "$rest" "$N" ;;
        # (an update: nothing new to boot into)
        "@done ok"*) status=0
            # (a dry run: nothing installed, nothing to boot into — audit 5 R4#6)
            if [ -n "$DRY" ]; then printf '\n%s %s%s%s%s\n' "$(bar 1 1)" "$B" "$G" "$(t "Chạy thử xong — không cài gì.")" "$N"; continue; fi
            if [ "${DOT_UPDATE:-}" = 1 ]; then printf '\n%s %s%s%s%s\n' "$(bar 1 1)" "$B" "$G" "$(t "Xong.")" "$N"; continue; fi; printf '\n%s %s%s%s%s %s %ssudo reboot%s\n' "$(bar 1 1)" "$B" "$G" "$(t "Xong.")" "$N" "$(t "Khởi động lại để vào hệ thống mới:")" "$P" "$N" ;;
        "@done fail"*) status=1; printf '\n%s%s%s%s %s\n' "$B" "$R" "$(t "Có phần lỗi:")" "$N" "$(if [ -n "$DRY" ] || [ "${DOT_UPDATE:-}" = 1 ]; then t "%1 — xem log, chạy lại install.sh để thử tiếp." "${line#@done fail }"; else t "%1 — xem log, sửa rồi chạy install.sh --resume để làm tiếp từ phần lỗi." "${line#@done fail }"; fi)" ;;
        *) printf '  %s%s%s\n' "$D" "$line" "$N" ;;
    esac
done < <(bash "$DOT/engine/run.sh" --run "$SEL" "${SETS[@]}" $ONLY $DRY 2>&1)
# the system as the install left it (5.5 A9): not after a dry run or an update
if [ -z "$DRY" ] && [ "${DOT_UPDATE:-}" != 1 ]; then
    echo
    # shellcheck source=lib/doctor.sh
    . "$DOT/lib/doctor.sh"; row() { if [ "$1" = ok ]; then printf '%s✓ %s%s\n' "$G" "$2" "$N"; else printf '%s✗ %s%s\n' "$R" "$2" "$N"; fi; }; doctor_system
fi
exit $status
