#!/usr/bin/env bash
set -uo pipefail
lsblk -J -o NAME,UUID,LABEL,FSTYPE,SIZE,MOUNTPOINT,MOUNTPOINTS,TYPE,RM,HOTPLUG,PARTTYPE 2>/dev/null | python3 -I -c '
import json, re, sys
try: devs = json.load(sys.stdin).get("blockdevices", [])
except Exception: devs = []
def walk(ds):
    for d in ds:
        yield d
        yield from walk(d.get("children") or [])
SYSTEM = re.compile(r"^(/|/boot(/.*)?|/efi|/home(/.*)?|/var(/.*)?|/usr(/.*)?|/opt(/.*)?|/srv(/.*)?|/root(/.*)?|/nix(/.*)?|\[SWAP\])$")
SKIP_TYPES = {"c12a7328-f81f-11d2-ba4b-00a0c93ec93b", "e3c9e316-0b5c-4db8-817d-f92df00215ae",
              "de94bba4-06d1-4d40-a16a-bfd50179d6ac", "21686148-6449-6e6f-744e-656564454649"}
flag = lambda v: v is True or str(v) in ("1", "true")
for d in walk(devs):
    fs = d.get("fstype") or ""
    if d.get("type") not in ("part", "crypt", "lvm") or not fs or fs in ("swap", "crypto_LUKS", "LVM2_member") or not d.get("uuid"): continue
    if flag(d.get("rm")) or flag(d.get("hotplug")): continue
    if (d.get("parttype") or "").lower() in SKIP_TYPES: continue
    mps = [m for m in (d.get("mountpoints") or []) if m] or ([d["mountpoint"]] if d.get("mountpoint") else [])
    if any(SYSTEM.match(m) for m in mps): continue
    clean = lambda v: re.sub(r"[\x00-\x1f\x7f]+", " ", str(v or "")).strip()
    print("\t".join(["drive", clean(d["uuid"]), clean(d.get("label")), clean(fs), clean(d.get("size")), clean(d["name"]), clean(mps[0] if mps else "")]))
'
for p in "${DOT_SYS:-/sys}"/class/net/*; do
    [ -e "$p/device" ] && [ ! -e "$p/wireless" ] && [ ! -e "$p/phy80211" ] || continue
    [ "$(cat "$p/type" 2>/dev/null)" = 1 ] || continue
    printf 'iface\t%s\n' "${p##*/}"
done
g=$(lspci 2>/dev/null | grep -iE 'vga|3d controller|display controller' | sed -E 's/^[^ ]+ [^:]+: //')
n=0
grep -qi '^nvidia' <<< "$g" && { echo -e "gpu\tnvidia"; n=1; }
grep -qiE '^(advanced micro devices|amd|ati)\b' <<< "$g" && { echo -e "gpu\tamd"; n=1; }
grep -qi '^intel' <<< "$g" && { echo -e "gpu\tintel"; n=1; }
[ $n = 1 ] || echo -e "gpu\tnone"
exit 0
