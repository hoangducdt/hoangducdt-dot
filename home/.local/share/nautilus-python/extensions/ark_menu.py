# Menu chuột phải của Nautilus cho Ark: giải nén / nén (giống service menu của Dolphin).
# Cần: nautilus-python, ark. Nạp lại: nautilus -q
import os
import subprocess

from gi.repository import GObject, Nautilus  # nautilus-python đã chọn sẵn phiên bản API


def _ark_mimetypes():
    """MIME type Ark mở được, đọc từ file .desktop của Ark."""
    for base in ("/usr/share/applications", "/usr/local/share/applications"):
        try:
            with open(os.path.join(base, "org.kde.ark.desktop"), encoding="utf-8") as f:
                for line in f:
                    if line.startswith("MimeType="):
                        return {m for m in line[9:].strip().split(";") if m}
        except OSError:
            pass
    return set()


ARCHIVE_TYPES = _ark_mimetypes()


def _paths(files):
    paths = []
    for f in files:
        loc = f.get_location()
        p = loc.get_path() if loc else None
        if not p:  # chỉ hỗ trợ file cục bộ
            return []
        paths.append(p)
    return paths


def _run(*args):
    subprocess.Popen(["ark", *args], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class ArkMenuProvider(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, files):
        paths = _paths(files)
        if not paths:
            return []

        items = []
        if all(not f.is_directory() and f.get_mime_type() in ARCHIVE_TYPES for f in files):
            here = Nautilus.MenuItem(name="ArkMenu::ExtractHere", label="Giải nén tại đây",
                                     icon="ark")
            # -a: tự tạo thư mục con nếu archive có nhiều mục ở gốc
            here.connect("activate", lambda *_: _run("--batch", "--autodestination",
                                                     "--autosubfolder", "--", *paths))
            to = Nautilus.MenuItem(name="ArkMenu::ExtractTo", label="Giải nén vào…", icon="ark")
            to.connect("activate", lambda *_: _run("--batch", "--dialog", "--", *paths))
            items += [here, to]

        zipit = Nautilus.MenuItem(name="ArkMenu::CompressZip", label="Nén thành .zip", icon="ark")
        zipit.connect("activate", lambda *_: _run("--changetofirstpath", "--add",
                                                  "--autofilename", "zip", "--", *paths))
        add = Nautilus.MenuItem(name="ArkMenu::Compress", label="Nén…", icon="ark")
        add.connect("activate", lambda *_: _run("--changetofirstpath", "--add", "--dialog",
                                                "--", *paths))
        items += [zipit, add]
        return items

    def get_background_items(self, current_folder):
        return []
