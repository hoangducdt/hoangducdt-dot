# shellcheck shell=bash
# title: Docker
# desc: Docker và Docker Compose, dữ liệu nằm ở thư mục bạn chọn.
# desc[en]: Docker and Docker Compose, with the data in a folder you choose.
# desc[zh]: Docker 和 Docker Compose，数据存放在你选择的文件夹中。
# detail: docker + docker-compose + docker-buildx, bật docker.service, thêm bạn vào nhóm docker. Chọn thư mục thì image, container và volume nằm ở đó (gắn vào /var/lib/docker và /var/lib/containerd; ổ chưa gắn thì Docker không khởi động). Máy đã có dữ liệu Docker: đổi thư mục trong Cài đặt → Docker của shell
# title[en]: Docker
# detail[en]: docker + docker-compose + docker-buildx, turns docker.service on, adds you to the docker group. With a folder chosen, images, containers and volumes are kept there (mounted at /var/lib/docker and /var/lib/containerd; Docker does not start while the drive is missing). When Docker already has data here, change the folder in the shell's Settings → Docker
# title[zh]: Docker
# detail[zh]: docker + docker-compose + docker-buildx，启用 docker.service，将你加入 docker 组。选择文件夹后，镜像、容器和卷都存放在那里（挂载到 /var/lib/docker 和 /var/lib/containerd；磁盘未挂载时 Docker 不会启动）。本机已有 Docker 数据时，请在外壳的 设置 → Docker 中更改文件夹
# warn: Thêm bạn vào nhóm docker — tương đương quyền root (ai trong nhóm cũng điều khiển được cả máy qua docker).
# warn[en]: Adds you to the docker group — the same as root (anyone in it controls the whole machine through docker).
# warn[zh]: 将你加入 docker 组——等同 root 权限（组内成员可通过 docker 控制整台机器）。
# default: off
# group: Riêng của máy
# option: DOCKER_DIR | dir | $DOCKER_DIR | Thư mục dữ liệu Docker (trống = /var/lib/docker)
# label[en]: DOCKER_DIR | Docker data folder (empty = /var/lib/docker)
# label[zh]: DOCKER_DIR | Docker 数据文件夹（留空 = /var/lib/docker）
# hint: DOCKER_DIR | Nơi giữ image, container và volume — dễ lên tới vài chục GB, nên chọn ổ dữ liệu (ext4, btrfs, xfs, f2fs, bcachefs). Đổi lại được trong Cài đặt.
# hint[en]: DOCKER_DIR | Where images, containers and volumes are kept — easily tens of GB, so pick a data drive (ext4, btrfs, xfs, f2fs, bcachefs). Settings can change it later.
# hint[zh]: DOCKER_DIR | 存放镜像、容器和卷的位置——很容易达到几十 GB，建议选择数据盘（ext4、btrfs、xfs、f2fs、bcachefs）。之后可在“设置”中更改。
if [ -n "${NODE_TEST_CONTEXT:-}" ]; then DOCKER_LIB="${DOCKER_LIB:-/var/lib}" DOCKER_ETC="${DOCKER_ETC:-/etc}" DOCKER_UNITS_SEEN="${DOCKER_UNITS_SEEN:-/etc/systemd/system}" DOCKER_HELPER="${DOCKER_HELPER:-/usr/lib/hoangducdt/docker-dir}"; else DOCKER_LIB=/var/lib DOCKER_ETC=/etc DOCKER_UNITS_SEEN=/etc/systemd/system DOCKER_HELPER=/usr/lib/hoangducdt/docker-dir; fi
DOCKER_UNITS=/etc/systemd/system
DOCKER_HEAD="# hoangducdt: Docker's data folder (Settings → Docker / hoangducdt-dot)."

docker_units() {
    local d="$1" n check=""
    if [ -x "$DOCKER_HELPER" ] && grep -qsF 'docker-dir.sh verify' "$DOCKER_HELPER"; then check='\n[Service]\nExecStartPre=/usr/lib/hoangducdt/docker-dir verify\n'; fi
    for n in docker containerd; do
        printf '%s\n[Unit]\nDescription=Docker data (%s)\nAssertPathExists=%s/.hoangducdt-docker\n\n[Mount]\nWhat=%s/%s\nWhere=/var/lib/%s\nType=none\nOptions=bind,suid,dev,exec\n' \
            "$DOCKER_HEAD" "$n" "$d" "$d" "$n" "$n" | root_write "$DOCKER_UNITS/var-lib-$n.mount" || return 1
        printf '%s\n[Unit]\nRequiresMountsFor=/var/lib/docker /var/lib/containerd\n%b' "$DOCKER_HEAD" "$check" \
            | root_write "$DOCKER_UNITS/$n.service.d/zz-hoangducdt-data.conf" || return 1
    done
    as_root systemctl daemon-reload
}

docker_has() {
    [ -d "$1" ] || return 1
    if [ -r "$1" ]; then [ -n "$(ls -A "$1")" ]; elif dry; then return 0; else [ -n "$(sudo ls -A "$1")" ]; fi
}

docker_path_ok() { [[ "$1" == /* ]] && ! [[ "$1" =~ [\"\\%[:cntrl:]] ]] && [[ "$1" != *' ' ]] && { [[ "$1" != /tmp/* ]] || [ -n "${NODE_TEST_CONTEXT:-}" ]; }; }

docker_store() {
    plan mkdir "$1"
    if dry; then echo "[dry-run] sudo mkdir -p $1/docker $1/containerd"; return 0; fi
    # shellcheck disable=SC2016
    sudo bash -c 'set -euC; umask 022
        mkdir -p -- "$1"; cd -P -- "$1"; [ "$(pwd -P)" = "$1" ]
        chown root:root .; chmod 711 .
        m=.hoangducdt-docker
        if [ -e "$m" ] || [ -L "$m" ]; then
            for p in "$m" docker containerd; do [ ! -L "$p" ]; [ -O "$p" ]; done
        else
            [ -z "$(ls -A .)" ]
            echo "Docker data kept here by hoangducdt. Do not delete." > "$m"
            mkdir docker containerd
        fi' docker-store "$1"
}

docker_dir() {
    local dir="${DOCKER_DIR%/}" base mnt fs told="${XDG_STATE_HOME:-$HOME/.local/state}/hoangducdt-dot/docker-dir-told"
    docker_path_ok "$dir" || { warn "Thư mục dữ liệu Docker không hợp lệ: %1" "$DOCKER_DIR"; return 1; }
    case "$dir" in */hoangducdt-dot.*/drives/*) warn "Thư mục dữ liệu Docker là chỗ xem tạm của bộ cài: %1 — chọn lại thư mục trên ổ (đã chọn gắn ở bước Ổ dữ liệu)" "$dir"; return 1 ;; esac
    dir="$(realpath -m -- "$dir")"
    docker_path_ok "$dir" || { warn "Thư mục dữ liệu Docker không hợp lệ: %1" "$dir"; return 1; }
    data_dir_safe "$dir" || { warn "Thư mục dữ liệu Docker không an toàn: %1 (chọn một thư mục con trên ổ dữ liệu, vd /mnt/Data/Docker)" "$dir"; return 1; }
    if grep -qsxF -e "What=$dir/docker" -e "What=$dir/Docker/docker" "$DOCKER_UNITS_SEEN/var-lib-docker.mount"; then info "Docker đã giữ dữ liệu ở %1" "$dir"; return 0; fi
    if grep -qsE '"(data-root|graph)"[[:space:]]*:' "$DOCKER_ETC/docker/daemon.json" || grep -qsE '^[[:space:]]*root[[:space:]]*=' "$DOCKER_ETC/containerd/config.toml"; then
        soft_fail "Docker trên máy đã đặt thư mục dữ liệu riêng (daemon.json / config.toml) — giữ nguyên, không dùng %1" "$dir"; return 0
    fi
    if [ -e "$DOCKER_UNITS_SEEN/var-lib-docker.mount" ] || docker_has "$DOCKER_LIB/docker" || docker_has "$DOCKER_LIB/containerd"; then
        if [ "$(cat "$told" 2>/dev/null)" = "$dir" ]; then
            info "Docker đã có dữ liệu trên máy — đổi sang %1 trong Cài đặt → Docker của shell (dữ liệu được chép theo)" "$dir"; return 0
        fi
        soft_fail "Docker đã có dữ liệu trên máy — đổi sang %1 trong Cài đặt → Docker của shell (dữ liệu được chép theo)" "$dir"
        dry || { mkdir -p "$(dirname "$told")" && printf '%s\n' "$dir" > "$told"; }
        return 0
    fi
    if [ -L "$dir/.hoangducdt-docker" ]; then warn "Tệp đánh dấu trong %1 là một liên kết — không dùng thư mục này cho Docker" "$dir"; return 1; fi
    if [ ! -e "$dir/.hoangducdt-docker" ] && docker_has "$dir"; then
        dir="$dir/Docker"
        info "Thư mục đã có dữ liệu — Docker sẽ ở %1" "$dir"
    fi
    base="$(real_parent "$dir")"
    mnt="$(findmnt -n -o TARGET --target "$base" 2>/dev/null | tail -n1)"
    if [ "${mnt:-/}" = / ] && [[ "$dir" == /mnt/* || "$dir" == /media/* ]]; then
        if ! dry || [[ ",${DOT_PARTS:-}," != *",drives,"* ]]; then warn "Ổ chứa %1 chưa gắn — gắn ổ rồi chạy lại phần Docker" "$dir"; return 1; fi
        info "Ổ chứa %1 sẽ được gắn ở phần Ổ dữ liệu" "$dir"
    else
        fs="$(findmnt -n -o FSTYPE --target "$base" 2>/dev/null | tail -n1)"
        case "$fs" in ext4|xfs|btrfs|f2fs|bcachefs|"") ;; *) warn "Ổ chứa %1 có định dạng %2: không giữ được dữ liệu Docker (cần ext4, btrfs, xfs, f2fs hoặc bcachefs)" "$dir" "$fs"; return 1 ;; esac
    fi
    docker_store "$dir" || { warn "Không chuẩn bị được thư mục dữ liệu Docker: %1 (có tệp lạ, liên kết, hoặc dữ liệu không thuộc root)" "$dir"; return 1; }
    as_root rm -f -- "$DOCKER_ETC/hoangducdt/docker-dir.conf" || return 1
    docker_units "$dir"
}

main() {
    pkg_install docker docker-compose docker-buildx || return 1
    group_add docker || soft_fail "Không thêm được %1 vào nhóm docker" "$USER"
    if ! id -nG 2>/dev/null | tr ' ' '\n' | grep -qx docker; then
        info "docker không cần sudo sau khi đăng xuất rồi đăng nhập lại (nhóm docker mới thêm)"
        next_step docker-relogin
    fi
    if [ -n "${DOCKER_DIR:-}" ]; then docker_dir || return 1; fi
    svc_enable --now docker.service || { warn "Không bật được docker.service"; return 1; }
}
