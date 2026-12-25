# shellcheck shell=bash
# title: Docker
# desc: Docker và Docker Compose, dữ liệu nằm ở thư mục bạn chọn.
# desc[en]: Docker and Docker Compose, with the data in a folder you choose.
# desc[zh]: Docker 和 Docker Compose，数据存放在你选择的文件夹中。
# detail: docker + docker-compose, bật docker.service, thêm bạn vào nhóm docker. Chọn thư mục thì image, container và volume nằm ở đó (gắn vào /var/lib/docker và /var/lib/containerd; ổ chưa gắn thì Docker không khởi động). Máy đã có dữ liệu Docker: đổi thư mục trong Cài đặt → Docker của shell
# title[en]: Docker
# detail[en]: docker + docker-compose, turns docker.service on, adds you to the docker group. With a folder chosen, images, containers and volumes are kept there (mounted at /var/lib/docker and /var/lib/containerd; Docker does not start while the drive is missing). When Docker already has data here, change the folder in the shell's Settings → Docker
# title[zh]: Docker
# detail[zh]: docker + docker-compose，启用 docker.service，将你加入 docker 组。选择文件夹后，镜像、容器和卷都存放在那里（挂载到 /var/lib/docker 和 /var/lib/containerd；磁盘未挂载时 Docker 不会启动）。本机已有 Docker 数据时，请在外壳的 设置 → Docker 中更改文件夹
# warn: Thêm bạn vào nhóm docker — tương đương quyền root (ai trong nhóm cũng điều khiển được cả máy qua docker).
# warn[en]: Adds you to the docker group — the same as root (anyone in it controls the whole machine through docker).
# warn[zh]: 将你加入 docker 组——等同 root 权限（组内成员可通过 docker 控制整台机器）。
# default: off
# group: Riêng của máy
# option: DOCKER_DIR | dir | $DOCKER_DIR | Thư mục dữ liệu Docker (trống = /var/lib/docker)
# label[en]: DOCKER_DIR | Docker data folder (empty = /var/lib/docker)
# label[zh]: DOCKER_DIR | Docker 数据文件夹（留空 = /var/lib/docker）
# hint: DOCKER_DIR | Nơi giữ image, container và volume — dễ lên tới vài chục GB, nên chọn ổ dữ liệu (ext4, btrfs, xfs). Đổi lại được trong Cài đặt.
# hint[en]: DOCKER_DIR | Where images, containers and volumes are kept — easily tens of GB, so pick a data drive (ext4, btrfs, xfs). Settings can change it later.
# hint[zh]: DOCKER_DIR | 存放镜像、容器和卷的位置——很容易达到几十 GB，建议选择数据盘（ext4、btrfs、xfs）。之后可在“设置”中更改。
if [ -n "${NODE_TEST_CONTEXT:-}" ]; then DOCKER_LIB="${DOCKER_LIB:-/var/lib}"; else DOCKER_LIB=/var/lib; fi
DOCKER_UNITS=/etc/systemd/system
DOCKER_HEAD="# hoangducdt: Docker's data folder (Settings → Docker / hoangducdt-dot)."

docker_units() {
    local d="$1" n
    for n in docker containerd; do
        printf '%s\n[Unit]\nDescription=Docker data (%s)\nAssertPathExists=%s/.hoangducdt-docker\n\n[Mount]\nWhat=%s/%s\nWhere=/var/lib/%s\nType=none\nOptions=bind,suid,dev\n' \
            "$DOCKER_HEAD" "$n" "$d" "$d" "$n" "$n" | root_write "$DOCKER_UNITS/var-lib-$n.mount" || return 1
        printf '%s\n[Unit]\nRequiresMountsFor=/var/lib/docker /var/lib/containerd\n' "$DOCKER_HEAD" \
            | root_write "$DOCKER_UNITS/$n.service.d/zz-hoangducdt-data.conf" || return 1
    done
    as_root systemctl daemon-reload
}

docker_dir() {
    local dir="${DOCKER_DIR%/}" base mnt fs
    [[ "$dir" == /* ]] && ! [[ "$dir" =~ [\"\\%$'\n'] ]] && [[ "$dir" != *' ' ]] || { warn "Thư mục dữ liệu Docker không hợp lệ: %1" "$DOCKER_DIR"; return 1; }
    case "$dir" in */hoangducdt-dot.*/drives/*) warn "Thư mục dữ liệu Docker là chỗ xem tạm của bộ cài: %1 — chọn lại thư mục trên ổ (đã chọn gắn ở bước Ổ dữ liệu)" "$dir"; return 1 ;; esac
    dir="$(realpath -m -- "$dir")"
    data_dir_safe "$dir" || { warn "Thư mục dữ liệu Docker không an toàn: %1 (chọn một thư mục con trên ổ dữ liệu, vd /mnt/Data/Docker)" "$dir"; return 1; }
    if grep -qsxF "What=$dir/docker" "$DOCKER_UNITS/var-lib-docker.mount"; then info "Docker đã giữ dữ liệu ở %1" "$dir"; return 0; fi
    if [ -e "$DOCKER_UNITS/var-lib-docker.mount" ] || [ -d "$DOCKER_LIB/docker" ]; then
        soft_fail "Docker đã có dữ liệu trên máy — đổi sang %1 trong Cài đặt → Docker của shell (dữ liệu được chép theo)" "$dir"; return 0
    fi
    if [ ! -f "$dir/.hoangducdt-docker" ] && [ -d "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then
        dir="$dir/Docker"
        info "Thư mục đã có dữ liệu — Docker sẽ ở %1" "$dir"
    fi
    base="$(dirname "$dir")"
    mnt="$(findmnt -n -o TARGET --target "$base" 2>/dev/null || echo /)"
    if [ "$mnt" = / ] && [[ "$base" == /mnt/* || "$base" == /media/* ]]; then
        warn "Ổ chứa %1 chưa gắn — gắn ổ rồi chạy lại phần Docker" "$dir"; return 1
    fi
    while [ ! -d "$base" ] && [ "$base" != / ]; do base="$(dirname "$base")"; done
    fs="$(findmnt -n -o FSTYPE --target "$base" 2>/dev/null | tail -n1)"
    case "$fs" in ext4|xfs|btrfs|f2fs|bcachefs|"") ;; *) warn "Ổ chứa %1 có định dạng %2: không giữ được dữ liệu Docker (cần ext4, btrfs hoặc xfs)" "$dir" "$fs"; return 1 ;; esac
    as_root mkdir -p "$dir/docker" "$dir/containerd" || return 1
    as_root chown root:root "$dir" || return 1
    as_root chmod 711 "$dir" || return 1
    echo "Docker data kept here by hoangducdt. Do not delete." | root_write "$dir/.hoangducdt-docker" || return 1
    docker_units "$dir"
}

main() {
    pkg_install docker docker-compose || return 1
    if [ -n "${DOCKER_DIR:-}" ]; then docker_dir || return 1; fi
    svc_enable --now docker.service || { warn "Không bật được docker.service"; return 1; }
    group_add docker || soft_fail "Không thêm được %1 vào nhóm docker" "$USER"
    id -nG 2>/dev/null | tr ' ' '\n' | grep -qx docker \
        || info "docker không cần sudo sau khi đăng xuất rồi đăng nhập lại (nhóm docker mới thêm)"
    return 0
}
