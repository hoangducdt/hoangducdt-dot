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
# Only the files are kept, not a ugit clone: the repo is ~16 GB of images, and a clone keeps them a
# second time in .git (32 GB). The commit and the list of the repo's files are noted in the state
# dir; an update downloads again only when the repo has a new commit, puts the new files in place,
# removes the repo's files that are gone upstream, and never touches the user's own files.
WP_STATE="${DOT_STATE:-$HOME/.local/state/hoangducdt-dot}"
# wp_note <clone>: note its commit and files, then drop its .git
wp_note() {
    mkdir -p "$WP_STATE" &&
        ugit -C "$1" rev-parse HEAD > "$WP_STATE/wallpapers.rev" &&
        ugit -C "$1" ls-files -z > "$WP_STATE/wallpapers.files" &&
        rm -rf "$1/.git"
}
# wp_media_only <dir> <list>: of the repo's files (the list), only those in its folders stay — its
# scripts, README, LICENSE and dot files at the top went into ~/Pictures too (audit 4 R3#L2); the
# user's own files are never in the list, never touched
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
# wp_room <path>: free space enough for the download where <path> is — WALLPAPER_NEED_GB (the repo
# is ~16 GB, its clone holds it twice on the way, + room for the rest of the install). Not enough → a
# soft failure naming the GB, nothing downloaded: a full disk broke every module after this one
# (audit 5 R3#2)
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
    wp_sync || return $?
    dry || wp_media_only "$HOME/Pictures" "$WP_STATE/wallpapers.files"
    return 0
}
wp_sync() {
    local dir="$HOME/Pictures" rev="$WP_STATE/wallpapers.rev" list="$WP_STATE/wallpapers.files"
    local part="$dir/.wallpapers.part"        # (inside: the same file system, for the hard links)
    if [ -d "$dir/.git" ]; then
        # a clone made before: updated, then plain files when nothing in it is the user's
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
        # the commit + file list are noted only once the new files are in: a copy that fails (or is
        # cut short) is downloaded again next time instead of "up to date" with the old files
        local new="$list.new" f commit
        if ! commit="$(ugit -C "$part" rev-parse HEAD)" || ! ugit -C "$part" ls-files -z > "$new"; then
            rm -rf "$part" "$new"; soft_fail "Không cập nhật được hình nền"; return 0
        fi
        rm -rf "$part/.git"
        # the new files moved in (hard links, then the download removed: no second copy on disk)
        if ! cp -al --remove-destination -- "$part/." "$dir/"; then
            rm -rf "$part" "$new"; soft_fail "Không chép được hình nền mới vào %1 — lần cập nhật sau sẽ thử lại" "$dir"; return 0
        fi
        rm -rf "$part"
        # the repo's files gone upstream (only those: the user's own files were never in the list)
        [ -f "$list" ] || : > "$list"
        while IFS= read -r -d '' f; do
            rm -f -- "$dir/$f" && rmdir --ignore-fail-on-non-empty -- "$(dirname -- "$dir/$f")" 2>/dev/null
        done < <(comm -z -23 <(sort -z "$list") <(sort -z "$new"))
        mv -f "$new" "$list" && printf '%s\n' "$commit" > "$rev"
    elif [ -z "$(ls -A "$dir" 2>/dev/null)" ]; then
        info "Tải hình nền (%1) — repo lớn, có thể lâu" "$WALLPAPER_REPO"
        dry || wp_room "$dir" || return 0
        run mkdir -p "$(dirname "$dir")"
        if [ -d "$dir" ] && ! dry; then rmdir "$dir"; fi
        # (a clone cut off — a full disk, the network — leaves .git and half the files: the folder,
        # empty before, made empty again)
        run ugit clone --depth 1 --progress "$WALLPAPER_REPO" "$dir" || { dry || { rm -rf -- "$dir"; mkdir -p -- "$dir"; }; warn "Không tải được hình nền"; return 1; }
        dry || wp_note "$dir" || warn "Không bỏ được %1/.git" "$dir"
    else
        warn "%1 đã có file nhưng không phải repo hình nền — bỏ qua (chuyển file đi rồi chạy lại)." "$dir"
    fi
    return 0
}
