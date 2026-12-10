# shellcheck shell=bash
# title: Ollama
# desc: Chạy trợ lý AI ngay trên máy, không cần Internet.
# desc[en]: Runs an AI assistant on this computer, no Internet needed.
# desc[zh]: 在本机运行 AI 助手，无需联网。
# detail: Chạy model AI trên máy (CUDA với NVIDIA, ROCm/Vulkan với AMD), thư mục model tự chọn (chưa có thì tạo). Bộ cài không tải model nào: tab AI của shell cần ít nhất một — tải bằng `ollama pull <model>` (vd llama3.2), Cài đặt → Giới thiệu nhắc
# title[en]: Ollama
# detail[en]: Runs AI models on this machine (CUDA with NVIDIA, ROCm/Vulkan with AMD), models in a folder you choose (created if missing). The installer downloads no model: the shell's AI tab needs at least one — get it with `ollama pull <model>` (e.g. llama3.2); Settings → About reminds you
# title[zh]: Ollama
# detail[zh]: 在本机运行 AI 模型（NVIDIA 用 CUDA，AMD 用 ROCm/Vulkan），模型存放在你选择的文件夹（不存在则创建）。安装程序不下载任何模型：外壳的 AI 标签页至少需要一个——用 `ollama pull <model>` 下载（如 llama3.2），设置 → 关于中会提醒
# default: off
# group: AI
# option: OLLAMA_MODELS | dir | $OLLAMA_MODELS | Thư mục chứa model (trống = mặc định của gói)
# label[en]: OLLAMA_MODELS | Model folder (empty = the package's default)
# label[zh]: OLLAMA_MODELS | 模型文件夹（留空 = 软件包默认位置）
# hint: OLLAMA_MODELS | Nơi lưu các model AI tải về — mỗi model nặng vài GB đến vài chục GB, nên chọn ổ còn nhiều chỗ (ổ dữ liệu).
# hint[en]: OLLAMA_MODELS | Where downloaded AI models are kept — each is a few to tens of GB, so pick a drive with plenty of room (a data drive).
# hint[zh]: OLLAMA_MODELS | 下载的 AI 模型存放位置——每个模型几 GB 到几十 GB，请选择空间充足的磁盘（数据盘）。
# A models folder the service may own: never /, a home, a whole drive (a mount point, or /mnt/X,
# /media/X) or a system folder — "chown -R ollama" there would take the user's files away.
models_dir_safe() {
    local d="$1" mp
    case "$d" in
        /|/home|/home/*/|/mnt|/media|/run/media|/run/media/*) return 1 ;;
        /usr|/usr/*|/etc|/etc/*|/bin|/bin/*|/sbin|/sbin/*|/lib|/lib/*|/lib64|/lib64/*|/boot|/boot/*|/efi|/efi/*) return 1 ;;
        /proc|/proc/*|/sys|/sys/*|/dev|/dev/*|/run|/run/*|/var|/var/*|/root|/root/*|/tmp) return 1 ;;
    esac
    [ "$d" = "${HOME%/}" ] && return 1
    [[ "$d" =~ ^/home/[^/]+$ ]] && return 1
    [[ "$d" =~ ^/(mnt|media)/[^/]+$ ]] && return 1
    mp="$(findmnt -n -o TARGET --target "$d" 2>/dev/null)"
    [ -n "$mp" ] && [ "$mp" = "$d" ] && return 1
    return 0
}

# An Ollama models store (e.g. from before a reinstall, owned by the old system's ollama UID):
# blobs/ and manifests/ at the top (newer Ollama adds manifests-v2/ and metadata/ — audit 6 R4 F1),
# every blob named sha256-…, every metadata file sha256-….json. Nothing else in it, so
# "chown -R ollama" takes no one's files.
ollama_store() {
    local d="$1" e
    [ -d "$d/blobs" ] && [ -d "$d/manifests" ] || return 1
    for e in "$d"/* "$d"/.[!.]* "$d"/..?*; do
        [ -e "$e" ] || [ -L "$e" ] || continue
        case "${e##*/}" in blobs|manifests|manifests-v2|metadata) [ -d "$e" ] && ! [ -L "$e" ] || return 1 ;; *) return 1 ;; esac
    done
    for e in "$d"/metadata/* "$d"/metadata/.[!.]*; do
        [ -e "$e" ] || [ -L "$e" ] || continue
        [[ "${e##*/}" =~ ^sha256-[0-9a-f]{64}\.json$ ]] && [ -f "$e" ] && ! [ -L "$e" ] || return 1
    done
    for e in "$d"/blobs/* "$d"/blobs/.[!.]*; do
        [ -e "$e" ] || [ -L "$e" ] || continue
        [[ "${e##*/}" =~ ^sha256-[0-9a-f]{64}(-partial(-[0-9]+)?)?$ ]] && [ -f "$e" ] && ! [ -L "$e" ] || return 1
    done
    return 0
}

main() {
    # ROCm only for the cards Ollama's ROCm supports (Navi 21 = gfx1030 of RX 6000, Navi 3x/4x);
    # Navi 22/23/24 (RX 6700 / 6600 / 6500: gfx1031–1034), APUs, Polaris… go to Vulkan: ROCm would
    # leave them on the CPU after a ~1 GB install
    case "$(gpu_vendor)" in
        nvidia) pkg_install ollama-cuda || return 1 ;;
        amd) if lspci 2>/dev/null | grep -iE 'vga|3d|display' | grep -qiE 'navi (21|3[0-9]|4[0-9])'; then pkg_install ollama-rocm || return 1
             else pkg_install ollama-vulkan || return 1; fi ;;
        *) pkg_install ollama || return 1 ;;
    esac
    if [ -n "${OLLAMA_MODELS:-}" ]; then
        local dir="${OLLAMA_MODELS%/}" home=""
        # an absolute path with no quote, backslash or newline (it goes into a unit file)
        [[ "$dir" == /* ]] && ! [[ "$dir" =~ [\"\\$'\n'] ]] || { warn "Thư mục model không hợp lệ: %1" "$OLLAMA_MODELS"; return 1; }
        # the installer's read-only browse place (install.sh, $RUN/drives/<uuid>): gone once the install starts
        case "$dir" in */hoangducdt-dot.*/drives/*) warn "Thư mục model là chỗ xem tạm của bộ cài: %1 — chọn lại thư mục trên ổ (đã chọn gắn ở bước Ổ dữ liệu)" "$dir"; return 1 ;; esac
        # checked where it really is: ".." and symlinks resolved (/srv/x/../../etc, a link to /usr)
        dir="$(realpath -m -- "$dir")"
        models_dir_safe "$dir" || { warn "Thư mục model không an toàn: %1 (không dùng /, thư mục home, cả một ổ hay thư mục hệ thống — chọn một thư mục con, vd /mnt/Data/ollama)" "$dir"; return 1; }
        # a folder that already holds other files is not taken over: the models go in a subfolder
        # (an Ollama store from a previous install is used as is: its models stay usable)
        if ollama_store "$dir"; then
            info "Dùng lại kho model Ollama có sẵn: %1" "$dir"
        elif [ -d "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ] && [ "$(stat -c %U "$dir" 2>/dev/null)" != ollama ]; then
            dir="$dir/ollama-models"
            info "Thư mục đã có dữ liệu — model sẽ ở %1" "$dir"
        fi
        # the packaged hardening stays: only that folder becomes writable (and /home visible, read-only,
        # when it is under /home)
        [[ "$dir" == /home/* ]] && home=$'ProtectHome=read-only\n'
        dry && echo "[dry-run] ollama override: OLLAMA_MODELS=$dir"
        printf '[Service]\nEnvironment="OLLAMA_MODELS=%s"\n%sReadWritePaths="%s"\n' "$dir" "$home" "$dir" \
            | root_write /etc/systemd/system/ollama.service.d/override.conf || { warn "Không ghi được override của ollama"; return 1; }
        as_root systemctl daemon-reload
        # the service runs as the "ollama" user: the model folder must be its own, its parents
        # passable — by an ACL for that user only (a home stays closed to everyone else)
        local mnt base
        base="$(dirname "$dir")"
        mnt="$(findmnt -n -o TARGET --target "$base" 2>/dev/null || echo /)"
        if [ "$mnt" = "/" ] && [[ "$base" == /mnt/* || "$base" == /media/* ]]; then
            warn "Ổ chứa %1 chưa gắn — sau khi gắn chạy: sudo mkdir -p \"%1\" && sudo chown -R ollama:ollama \"%1\"" "$dir"
        else
            as_root mkdir -p "$dir" || return 1
            as_root chown -R ollama:ollama "$dir" || return 1
            local p="$base"
            while [ "$p" != / ] && [ -n "$p" ]; do
                as_root setfacl -m u:ollama:x "$p" || warn "Không đặt được quyền đi qua cho ollama: %1" "$p"
                p="$(dirname "$p")"
            done
        fi
    fi
    svc_enable --now ollama.service || { warn "Không bật được ollama.service"; return 1; }
    # no model is downloaded here (several GB, the person's pick): the shell's AI tab needs one — a
    # step left for the desktop (Settings → About), unless the store already holds one (audit 5 R4#5)
    if ! ollama list 2>/dev/null | tail -n +2 | grep -q .; then
        next_step ollama-model
        info "Tab AI của shell cần ít nhất một model: %1" "ollama pull llama3.2"
    fi
    return 0
}
