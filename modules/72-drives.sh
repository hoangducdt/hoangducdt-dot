# shellcheck shell=bash
# title: Ổ dữ liệu
# desc: Tự gắn các ổ dữ liệu khác mỗi khi khởi động.
# desc[en]: Mounts your other data drives automatically at every start.
# desc[zh]: 每次开机自动挂载其他数据盘。
# detail: Tự nhận diện các phân vùng dữ liệu; chọn ổ cần gắn và nơi gắn — ghi vào /etc/fstab theo UUID (nofail) và gắn ngay
# title[en]: Data drives
# detail[en]: Finds the data partitions; pick the ones to mount and where — written to /etc/fstab by UUID (nofail) and mounted right away
# title[zh]: 数据盘
# detail[zh]: 自动识别数据分区；选择要挂载的分区及挂载位置——按 UUID 写入 /etc/fstab（nofail）并立即挂载
# warn: Ghi vào /etc/fstab (có sao lưu; kiểm hợp lệ trước khi ghi). Ổ chọn sẽ được gắn ở mỗi lần khởi động.
# warn[en]: Writes /etc/fstab (backed up; checked before writing). The chosen drives are mounted at every boot.
# warn[zh]: 写入 /etc/fstab（有备份；写入前检查）。所选磁盘将在每次启动时挂载。
# default: off
# group: Riêng của máy
# option: DRIVES | drives | auto | Ổ cần gắn
# label[en]: DRIVES | Drives to mount
# label[zh]: DRIVES | 要挂载的磁盘
# hint: DRIVES | Các ổ/phân vùng dữ liệu tự gắn mỗi lần mở máy, và nơi gắn chúng (vd /mnt/Data).
# hint[en]: DRIVES | The data drives/partitions mounted at every start, and where (e.g. /mnt/Data).
# hint[zh]: DRIVES | 每次开机自动挂载的数据盘/分区及挂载位置（如 /mnt/Data）。
fstab_has() { grep -qsE "^[[:space:]]*UUID=$1[[:space:]]" -- "${2:-/etc/fstab}"; }
drive_writable() {
    local mp="$1" e
    [ -d "$mp" ] && ! [ -w "$mp" ] || return 0
    for e in "$mp"/* "$mp"/.[!.]*; do
        [ -e "$e" ] || continue
        [ "${e##*/}" = lost+found ] && continue
        info "Ổ %1 chỉ root ghi được — muốn ghi vào đó: sudo chown %2: %1" "$mp" "$USER"; return 0
    done
    as_root chown "$USER:" "$mp" || warn "Không đổi được chủ của %1" "$mp"
}

main() {
    local list=() uuid mp
    if [ "${DRIVES-auto}" = auto ]; then
        local det
        det="$(bash "$DOT/lib/detect.sh")"
        if awk -F'\t' '$1 == "drive" && tolower($4) ~ /^(ntfs|ntfs3|bitlocker)$/ { f = 1 } END { exit !f }' <<< "$det"; then
            info "Bỏ qua phân vùng Windows (NTFS) — chỉ gắn khi đã tắt Fast Startup của Windows (chọn ổ đó trong danh sách)"
        fi
        mapfile -t list < <(awk -F'\t' '$1 == "drive" && tolower($4) !~ /^(ntfs|ntfs3|bitlocker)$/ {
            n = $3; gsub(/[^A-Za-z0-9._-]/, "_", n); if (n == "" || n ~ /^\./) n = $2
            b = n; k = 1; while (n in taken) n = b "_" (++k); taken[n] = 1
            print $2 "=/mnt/" n }' <<< "$det")
    else
        local rest="${DRIVES:-}"; list=()
        while :; do list+=("${rest%%;*}"); [[ "$rest" == *";"* ]] || break; rest="${rest#*;}"; done
    fi
    [ ${#list[@]} -gt 0 ] || { info "Không chọn ổ nào."; return 0; }
    local item line used=" " added=()
    for item in "${list[@]}"; do
        [ -n "$item" ] || continue
        uuid="${item%%=*}"; mp="${item#*=}"
        [ -n "$uuid" ] && [ -n "$mp" ] || continue
        if ! [[ "$uuid" =~ ^[A-Fa-f0-9-]+$ ]] || [[ "${item//$'\t'/}" == *[[:cntrl:]]* ]] || ! [[ "$mp" =~ ^/(mnt|media)/[^/] ]] || [ "$(realpath -m -- "$mp")" != "$mp" ]; then
            warn "Bỏ qua nơi gắn không hợp lệ: %1 (chỉ dùng thư mục trong /mnt hoặc /media)" "${mp//[[:cntrl:]]/?}"; continue
        fi
        local f="${mp//\\/\\134}"; f="${f// /\\040}"; f="${f//$'\t'/\\011}"
        line="UUID=$uuid $f auto nosuid,nodev,nofail,x-gvfs-show,x-systemd.device-timeout=10s 0 0"
        if findmnt --fstab -n -S "UUID=$uuid" >/dev/null 2>&1 || fstab_has "$uuid"; then
            info "Đã có trong fstab: %1" "$mp"; continue
        fi
        if findmnt --fstab -n --mountpoint "$mp" >/dev/null 2>&1 || [[ "$used" == *" $mp "* ]]; then
            warn "Nơi gắn đã dùng cho ổ khác: %1 — bỏ qua %2 (chọn nơi gắn khác)" "$mp" "$uuid"; continue
        fi
        used+="$mp "; added+=("$mp")
        local tmp pe; tmp=$(mktemp); { sed -e '$a\' /etc/fstab 2>/dev/null; printf '%s\n' "$line"; } > "$tmp"
        pe=$(LC_ALL=C findmnt --verify --tab-file "$tmp" 2>&1 | sed -n 's/^\([0-9][0-9]*\) parse errors\{0,1\}.*/\1/p'); rm -f "$tmp"
        if [ "${pe:-0}" != 0 ]; then warn "fstab sẽ có lỗi cú pháp với %1 (findmnt --verify) — bỏ qua %2" "$mp" "$uuid"; continue; fi
        root_append /etc/fstab "$line" || { warn "Không ghi được /etc/fstab"; return 1; }
        [ -d "$mp" ] || { plan mkdir "$mp"; manifest mkdir "$mp"; }
        as_root mkdir -p "$mp"
        info "+ %1" "$mp"
    done
    as_root systemctl daemon-reload
    as_root mount -a || warn "Có ổ chưa gắn được (xem thông báo trên) — sẽ thử lại khi khởi động"
    local m
    if ! dry; then for m in "${added[@]}"; do findmnt -n --mountpoint "$m" >/dev/null 2>&1 && drive_writable "$m"; done; fi
    return 0
}
