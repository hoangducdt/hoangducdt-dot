# shellcheck shell=bash
# title: Bộ hình nền
# desc: Tải bộ hình nền và nền động theo chủ đề.
# desc[en]: Downloads the wallpaper and live-wallpaper collection, by theme.
# desc[zh]: 按主题下载壁纸与动态壁纸合集。
# detail: Tải repo hình nền (WALLPAPER_REPO, ảnh + video theo chủ đề) vào ~/Pictures — khoảng 20 GB (lúc tải cần ~40 GB trống, thiếu thì bỏ qua), có thể mất cả giờ (tiến trình hiện ở dòng trạng thái); chỉ giữ ảnh (không giữ .git), lần sau chỉ tải lại khi repo có bản mới
# title[en]: Wallpaper collection
# detail[en]: Downloads the wallpaper repo (WALLPAPER_REPO, pictures + videos by theme) into ~/Pictures — about 20 GB (~40 GB free needed while downloading, else skipped), it can take an hour (progress on the status line); only the files are kept (no .git), later runs download again only when the repo has a new version
# title[zh]: 壁纸合集
# detail[zh]: 将壁纸仓库（WALLPAPER_REPO，按主题分类的图片与视频）下载到 ~/Pictures——约 20 GB（下载时需约 40 GB 可用空间，不足则跳过），可能需要一小时（进度显示在状态行）；只保留文件（不保留 .git），之后仅在仓库有新版本时重新下载
# default: off
# group: Ứng dụng
WP_STATE="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
wp_mark() { printf '%s\n' "$1" > "$WP_STATE/wallpapers.rev.new" && mv -f -- "$WP_STATE/wallpapers.rev.new" "$WP_STATE/wallpapers.rev"; }
wp_note() {
    local head
    mkdir -p "$WP_STATE" && head="$(ugit -C "$1" rev-parse HEAD)" && wp_mark "$head" &&
        ugit -C "$1" ls-files -z > "$WP_STATE/wallpapers.files" &&
        wp_blobs "$1" > "$WP_STATE/wallpapers.blobs" &&
        rm -rf "$1/.git" && rm -f -- "$WP_STATE/wallpapers.stamp"
}
wp_blobs() {
    [ "$(ugit -C "$1" rev-parse --show-object-format 2>/dev/null)" = sha1 ] || return 0
    ugit -C "$1" ls-files -s -z | while IFS= read -r -d '' l; do
        [[ "$l" == 100* ]] && printf '%s\0%s\0' "${l#*$'\t'}" "$(cut -d' ' -f2 <<< "$l")"
    done
    return 0
}
wp_hash() { [ -f "$1" ] && ! [ -L "$1" ] && ugit hash-object --no-filters -- "$1" 2>/dev/null; }
wp_media_only() {
    local dir="$1" list="$2" keep="$2.keep" f
    [ -s "$list" ] || return 0
    : > "$keep"
    while IFS= read -r -d '' f; do
        case "${f,,}" in
            .*) rm -f -- "$dir/$f"; rmdir --ignore-fail-on-non-empty -p -- "$(dirname -- "$dir/$f")" 2>/dev/null ;;
            [!.]*/* | *.jpg | *.jpeg | *.png | *.webp | *.gif | *.bmp | *.avif | *.mp4 | *.webm | *.mkv | *.mov) printf '%s\0' "$f" >> "$keep" ;;
            *) rm -f -- "$dir/$f" ;;
        esac
    done < "$list"
    mv -f -- "$keep" "$list"
}
wp_room() {
    local need="${WALLPAPER_NEED_GB:-40}" p="$1" kb
    while [ ! -d "$p" ] && [ "$p" != / ]; do p="$(dirname -- "$p")"; done
    kb="$(df -Pk -- "$p" 2>/dev/null | awk 'NR == 2 { print $4 }')"
    [[ "$kb" =~ ^[0-9]+$ ]] || return 0
    [ $((kb / 1048576)) -ge "$need" ] && return 0
    soft_fail "$(t "Không đủ chỗ trống cho hình nền: cần khoảng %1 GB, %2 chỉ còn %3 GB — bỏ qua (dọn chỗ rồi chạy lại phần này)" "$need" "$p" "$((kb / 1048576))")"
    return 1
}
main() {
    if [ -e "$HOME/Pictures/.git" ] && ! wp_ours "$HOME/Pictures"; then
        soft_fail "%1 là kho git riêng của bạn (không phải %2) — giữ nguyên, không tải hình nền vào đó" "$HOME/Pictures" "$WALLPAPER_REPO"
        return 0
    fi
    wp_sync || return $?
    dry || wp_media_only "$HOME/Pictures" "$WP_STATE/wallpapers.files"
    return 0
}
wp_ours() {
    local have want="${WALLPAPER_REPO%/}"
    have="$(ugit -C "$1" remote get-url origin 2>/dev/null)" || return 1
    have="${have%/}"
    [ "${have%.git}" = "${want%.git}" ]
}
wp_sync() {
    local dir="$HOME/Pictures" rev="$WP_STATE/wallpapers.rev" list="$WP_STATE/wallpapers.files"
    local part="$dir/.wallpapers.part"
    if [ -d "$dir/.git" ]; then
        info "Cập nhật hình nền"
        run ugit -C "$dir" pull --ff-only -q || { warn "Không cập nhật được hình nền"; return 0; }
        if [ -z "$(ugit -C "$dir" status --porcelain 2>/dev/null)" ] && [ -z "$(ugit -C "$dir" log --oneline '@{u}..' 2>/dev/null)" ]; then
            info "Bỏ .git của repo hình nền (chỉ giữ ảnh — bớt một nửa dung lượng)"
            if dry; then echo "[dry-run] rm -rf $dir/.git"; else wp_note "$dir" || warn "Không bỏ được %1/.git" "$dir"; fi
        else
            info "%1 có thay đổi riêng — giữ nguyên repo git" "$dir"
        fi
    elif [ -s "$rev" ] && [ -d "$dir" ]; then
        local remote; remote="$(ugit ls-remote "$WALLPAPER_REPO" HEAD 2>/dev/null | cut -f1)"
        [ -n "$remote" ] || { warn "Không kiểm tra được repo hình nền (%1)" "$WALLPAPER_REPO"; return 0; }
        [ "$remote" = "$(cat "$rev")" ] && { info "Hình nền đã mới nhất"; return 0; }
        info "Tải bản mới của hình nền (%1)" "$WALLPAPER_REPO"
        if dry; then echo "[dry-run] git clone --depth 1 $WALLPAPER_REPO $part → $dir"; return 0; fi
        wp_room "$dir" || return 0
        rm -rf "$part"
        ugit clone --depth 1 --progress "$WALLPAPER_REPO" "$part" || { rm -rf "$part"; warn "Không tải được hình nền"; return 0; }
        local new="$list.new" f commit
        if ! commit="$(ugit -C "$part" rev-parse HEAD)" || ! ugit -C "$part" ls-files -z > "$new"; then
            rm -rf "$part" "$new"; soft_fail "Không cập nhật được hình nền"; return 0
        fi
        local blobs="$WP_STATE/wallpapers.blobs.new"
        wp_blobs "$part" > "$blobs" || { rm -rf "$part" "$new" "$blobs"; soft_fail "Không cập nhật được hình nền"; return 0; }
        rm -rf "$part/.git"
        local -A WP_OLD=() WP_NEW=()
        local kept=0 have v
        if [ -f "$WP_STATE/wallpapers.blobs" ]; then
            while IFS= read -r -d '' f && IFS= read -r -d '' v; do WP_OLD[$f]=$v; done < "$WP_STATE/wallpapers.blobs"
        fi
        while IFS= read -r -d '' f && IFS= read -r -d '' v; do WP_NEW[$f]=$v; done < "$blobs"
        while IFS= read -r -d '' f; do
            [ -f "$part/$f" ] && ! [ -L "$part/$f" ] || continue
            if [ -e "$dir/$f" ] || [ -L "$dir/$f" ]; then
                [ -n "${WP_OLD[$f]:-}" ] && [ "${WP_OLD[$f]}" = "${WP_NEW[$f]:-}" ] && continue
                have="$(wp_hash "$dir/$f")"
                if [ -z "$have" ] || { [ "$have" != "${WP_OLD[$f]:-}" ] && [ "$have" != "${WP_NEW[$f]:-}" ]; }; then
                    cmp -s -- "$dir/$f" "$part/$f" || kept=$((kept + 1)); continue
                fi
                [ "$have" = "${WP_NEW[$f]:-}" ] && continue
            fi
            if ! mkdir -p -- "$(dirname -- "$dir/$f")" || ! cp -al --remove-destination -- "$part/$f" "$dir/$f"; then
                rm -rf "$part" "$new" "$blobs"; soft_fail "Không chép được hình nền mới vào %1 — lần cập nhật sau sẽ thử lại" "$dir"; return 0
            fi
        done < "$new"
        rm -rf "$part"
        [ -f "$list" ] || : > "$list"
        while IFS= read -r -d '' f; do
            [ -e "$dir/$f" ] || [ -L "$dir/$f" ] || continue
            have="$(wp_hash "$dir/$f")"
            if [ -n "$have" ] && [ "$have" = "${WP_OLD[$f]:-}" ]; then
                rm -f -- "$dir/$f" && rmdir --ignore-fail-on-non-empty -- "$(dirname -- "$dir/$f")" 2>/dev/null
            else kept=$((kept + 1)); fi
        done < <(comm -z -23 <(sort -z "$list") <(sort -z "$new"))
        [ "$kept" = 0 ] || info "Giữ %1 tệp trong %2 mà bạn đã sửa hoặc tự thêm (không ghi đè, không xoá)" "$kept" "$dir"
        mv -f "$new" "$list" && mv -f "$blobs" "$WP_STATE/wallpapers.blobs" && wp_mark "$commit" && rm -f -- "$WP_STATE/wallpapers.stamp"
    elif [ -z "$(ls -A "$dir" 2>/dev/null)" ]; then
        info "Tải hình nền (%1) — repo lớn, có thể lâu" "$WALLPAPER_REPO"
        dry || wp_room "$dir" || return 0
        run mkdir -p "$(dirname "$dir")"
        if [ -d "$dir" ] && ! dry; then rmdir "$dir"; fi
        run ugit clone --depth 1 --progress "$WALLPAPER_REPO" "$dir" || { dry || { rm -rf -- "$dir"; mkdir -p -- "$dir"; }; warn "Không tải được hình nền"; return 1; }
        dry || wp_note "$dir" || warn "Không bỏ được %1/.git" "$dir"
    else
        warn "%1 đã có file nhưng không phải repo hình nền — bỏ qua (chuyển file đi rồi chạy lại)." "$dir"
    fi
    return 0
}
