"""Kiểm hướng dẫn cài đặt, cấu hình CI và chụp ảnh nhẹ. Chạy trong bash: python -m unittest discover -s tests"""
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASH = shutil.which("bash")
CI_PATH = ROOT / ".github" / "workflows" / "ci.yml"


def extract_run_blocks(text):
    """Trích mọi khối `run:` trong workflow (cả một dòng, `|` và `>-`)."""
    lines = text.splitlines()
    blocks = []
    i = 0
    while i < len(lines):
        m = re.match(r"^(\s*)(?:-\s*)?run:\s*(.*)$", lines[i])
        if not m:
            i += 1
            continue
        indent = len(m.group(1))
        rest = m.group(2).strip()
        if rest in ("|", ">-"):
            buf = []
            i += 1
            while i < len(lines):
                line = lines[i]
                if line.strip() and (len(line) - len(line.lstrip(" "))) <= indent:
                    break
                buf.append(line)
                i += 1
            min_indent = min((len(x) - len(x.lstrip(" ")) for x in buf if x.strip()), default=0)
            body = "\n".join(x[min_indent:] if len(x) >= min_indent else "" for x in buf)
            if rest == ">-":
                body = " ".join(x.strip() for x in body.splitlines() if x.strip())
            blocks.append(body)
        else:
            blocks.append(rest)
            i += 1
    return blocks


class HuongDanCaiDat(unittest.TestCase):
    def setUp(self):
        self.text = (ROOT / "docs" / "cai-dat-iphone.md").read_text(encoding="utf-8")

    def test_co_muc_cap_nhat_va_het_7_ngay(self):
        self.assertIn("## Cập nhật bản mới", self.text)
        self.assertIn("## Hết 7 ngày", self.text)

    def test_co_luu_y_giu_du_lieu_va_tu_gia_han(self):
        for piece in (
            "Đừng xóa app cũ",
            "đúng Apple ID cũ",
            "Automatic Refresh",
            "Sync with this iPhone over Wi-Fi",
            "https://sideloadly.io/",
            "https://sideloadly.io/faq",
            "Chưa thử",
            "Chưa kiểm chứng",
        ):
            self.assertIn(piece, self.text)


class CauHinhCI(unittest.TestCase):
    def setUp(self):
        self.text = CI_PATH.read_text(encoding="utf-8")

    def test_chi_dung_actions_chinh_chu_ghim_sha_va_quyen_chi_doc(self):
        self.assertNotIn("\t", self.text)
        self.assertIn("permissions:\n  contents: read", self.text)
        self.assertNotIn("write", self.text)
        self.assertNotIn("pull_request_target", self.text)
        uses = re.findall(r"uses:\s*(\S+)", self.text)
        self.assertGreaterEqual(len(uses), 3)
        for u in uses:
            self.assertRegex(u, r"^actions/[a-z-]+@[0-9a-f]{40}$")
        self.assertEqual(self.text.count("persist-credentials: false"), self.text.count("actions/checkout@"))

    def test_mot_may_macos_build_mot_lan_chay_du_ba_may_ao(self):
        self.assertEqual(self.text.count("runs-on: xcode-27"), 1)
        self.assertEqual(self.text.count("xcodebuild build-for-testing"), 1)
        self.assertEqual(self.text.count("xcodebuild test-without-building"), 1)
        self.assertIn("-xctestrun", self.text)
        for device in ("iPhone 17", "iPhone SE (3rd generation)", "iPhone Duo"):
            self.assertIn(device, self.text)
        self.assertIn('CODE_SIGN_IDENTITY=""', self.text)
        self.assertNotIn("CODE_SIGNING_IDENTITY", self.text)
        self.assertIn("needs: core", self.text)
        self.assertIn("needs.core.outputs.can_ios == 'true'", self.text)

    def test_cu_phap_shell_moi_buoc_run(self):
        blocks = extract_run_blocks(self.text)
        self.assertGreaterEqual(len(blocks), 7)
        for idx, block in enumerate(blocks):
            with self.subTest(block=idx):
                r = subprocess.run([BASH, "-n"], input=block.encode("utf-8"), capture_output=True)
                self.assertEqual(r.returncode, 0, r.stderr.decode("utf-8", "replace"))

    def test_loc_thay_doi_chi_tai_lieu_khong_chay_macos(self):
        loc_script = next(b for b in extract_run_blocks(self.text) if "can_ios=" in b)

        def run_case(commits, event="push", ref="refs/heads/nhanh-thu"):
            with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
                git = lambda *args: subprocess.run(["git", *args], cwd=d, check=True, capture_output=True, text=True)
                git("init", "-q", "-b", "main")
                git("config", "user.email", "test@example.invalid")
                git("config", "user.name", "Test")
                Path(d, "README.md").write_text("init\n", encoding="utf-8")
                Path(d, "App").mkdir()
                Path(d, "App", "Cu.swift").write_text("let a = 1\n" * 20, encoding="utf-8")
                git("add", "-A")
                git("commit", "-qm", "init")
                main_sha = git("rev-parse", "HEAD").stdout.strip()
                git("update-ref", "refs/remotes/origin/main", main_sha)
                for idx, changed_files in enumerate(commits):
                    for rel, content in changed_files.items():
                        p = Path(d, rel)
                        p.parent.mkdir(parents=True, exist_ok=True)
                        if content is None:
                            p.unlink()
                        else:
                            p.write_text(content, encoding="utf-8")
                    git("add", "-A")
                    git("commit", "-qm", f"change-{idx}", "--allow-empty")
                out_file = Path(d, "github_output.txt")
                env = os.environ.copy()
                env.update({
                    "EVENT": event,
                    "REF": ref,
                    "BASE_SHA": main_sha if event == "pull_request" else "",
                    "GITHUB_OUTPUT": str(out_file),
                })
                r = subprocess.run([BASH, "-euo", "pipefail"], input=loc_script.encode("utf-8"), cwd=d, env=env, capture_output=True)
                self.assertEqual(r.returncode, 0, r.stderr.decode("utf-8", "replace"))
                return out_file.read_text(encoding="utf-8").strip()

        # Trên main luôn chạy đủ (tránh bỏ sót khi commit trước bị hủy hoặc trượt)
        self.assertEqual(run_case([{"docs/cai-dat-iphone.md": "x"}], ref="refs/heads/main"), "can_ios=true")
        # Nhánh khác main: chỉ đổi tài liệu mới bỏ qua macOS
        self.assertEqual(run_case([{"docs/cai-dat-iphone.md": "x", "specs/a.md": "y"}]), "can_ios=false")
        self.assertEqual(run_case([{"docs/hướng-dẫn.md": "x", "tests/t.py": "y"}], event="pull_request"), "can_ios=false")
        # Commit 1 sửa mã rồi commit 2 chỉ sửa tài liệu: vẫn phải chạy macOS
        self.assertEqual(run_case([{"App/A.swift": "x"}, {"docs/a.md": "y"}]), "can_ios=true")
        self.assertEqual(run_case([{"DesktopCore/Sources/A.swift": "x"}, {"docs/a.md": "y"}], event="pull_request"), "can_ios=true")
        self.assertEqual(run_case([{".github/workflows/ci.yml": "x"}]), "can_ios=true")
        # Dời mã sang thư mục tài liệu cũng là đổi mã: git coi là đổi tên và chỉ in tên mới
        self.assertEqual(run_case([{"App/Cu.swift": None, "docs/Cu.swift": "let a = 1\n" * 20}]), "can_ios=true")
        self.assertEqual(run_case([{}]), "can_ios=true")
        self.assertEqual(run_case([{"docs/a.md": "x"}], event="workflow_dispatch"), "can_ios=true")

    def test_chup_anh_dung_jpeg_va_bo_trung_desktop(self):
        swift = (ROOT / "AppTests" / "HoTro.swift").read_text(encoding="utf-8")
        self.assertIn("jpegData(withCompressionQuality:", swift)
        self.assertIn("format.opaque = true", swift)
        self.assertIn("format.preferredRange = .standard", swift)
        self.assertIn("ANH_CHI_IPHONE", swift)
        self.assertNotIn("pngData()", swift)


if __name__ == "__main__":
    unittest.main()
