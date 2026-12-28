"""Kiểm scripts/quet-bao-mat.sh trên repo tạm. Chạy trong bash: python tests/test_quet_bao_mat.py"""
import shutil
import subprocess
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASH = shutil.which("bash")  # Windows: gọi "bash" trần sẽ trúng bash của WSL trong System32
SCRIPT = (ROOT / "scripts" / "quet-bao-mat.sh").read_text(encoding="utf-8")


def quet(files):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
        subprocess.run(["git", "init", "-q", d], check=True)
        for name, text in files.items():
            p = Path(d, name)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text, encoding="utf-8")
        subprocess.run(["git", "-c", "core.autocrlf=false", "add", "-A"], cwd=d, check=True)
        return subprocess.run([BASH, "-s"], input=SCRIPT.encode(), cwd=d, capture_output=True)


class QuetBaoMat(unittest.TestCase):
    def test_repo_sach_thi_dat(self):
        r = quet({
            "App/A.swift": 'let nameLabel = "a@evil.vn"\n',
            "App/Apps/Browser/WebTab.swift": 'let ua = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/605.1.15 IphoneDeX/1.0"\nwebView.customUserAgent = ua\n',
            "project.yml": "packages:\n  DesktopCore:\n    path: DesktopCore\n",
        })
        self.assertEqual((r.returncode, r.stdout), (0, b""))

    def test_moi_loai_cam_deu_bi_bat(self):
        # ghép chuỗi để chính file này không bị quét trúng
        cases = {
            "ky/a.p12": "x", "b.MOBILEPROVISION": "x", "IphoneDex.ipa": "x", "X.xcodeproj/project.pbxproj": "x", ".env": "x",
            "ghi.md": "ai-do" + "@gmail.com", "log.txt": "C:" + "\\Users\\ten\\x", "k.txt": "-----BEGIN RSA " + "PRIVATE KEY-----",
            "t.txt": "gho" + "_" + "a" * 36,
            "DesktopCore/Package.swift": '.package(url: "https://x.y", from: "1.0.0")', "project.yml": "packages:\n  X:\n    url: https://x.y\n",
            "App/A.swift": "print(url)", "App/B.swift": "store.httpCookieStore", "App/C.swift": 'Logger(subsystem: "x")',
            "App/D.swift": "webView.customUserAgent = nil",
            "App/Apps/Browser/WebTab.swift": 'webView.customUserAgent = "Chrome/130.0"',
            "App/E.swift": 'let s = "Firefox/130.0"',
            "App/F.swift": 'let s = "Edg/130.0"',
            "App/G.swift": 'let s = "OPR/110.0"',
            "App/H.swift": 'let s = "CriOS/130.0"',
            "App/I.swift": 'let s = "FxiOS/130.0"',
        }
        with ThreadPoolExecutor(4) as pool:
            results = pool.map(lambda c: quet(dict([c])), cases.items())
        for name, r in zip(cases, results):
            with self.subTest(name):
                self.assertEqual(r.returncode, 1)
                self.assertNotIn(b"ai-do", r.stdout)

    def test_repo_nay_sach(self):
        r = subprocess.run([BASH, "-s"], input=SCRIPT.encode(), cwd=ROOT, capture_output=True)
        self.assertEqual(r.returncode, 0, r.stdout.decode())


if __name__ == "__main__":
    unittest.main()
