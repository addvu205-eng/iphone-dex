"""Kiểm tài liệu kế hoạch: định dạng task, phụ thuộc, độ phủ yêu cầu. Chạy: python tests/test_ke_hoach.py"""
import re
import unittest
from pathlib import Path

DIR = Path(__file__).resolve().parent.parent / "specs" / "001-iphone-dex"
read = lambda name: (DIR / name).read_text(encoding="utf-8")
TASKS = [line for line in read("tasks.md").splitlines() if line.startswith("- [")]
LINE = re.compile(r"- \[[ xX]\] (T\d{3}) (?:\[P\] )?(?:\[US\d\] )?\*\*(BUILD|LOI|NHAP|WEB|KIEM|BẠN|GIÁM ĐỐC)\*\* .*`[^`]+`")


class KeHoach(unittest.TestCase):
    def test_task_dung_dinh_dang_va_dung_thu_tu(self):
        for i, line in enumerate(TASKS, 1):
            m = LINE.match(line)
            self.assertTrue(m, line)
            self.assertEqual(m[1], f"T{i:03}")

    def test_chi_phu_thuoc_task_dung_truoc(self):
        for i, line in enumerate(TASKS, 1):
            deps = re.search(r"; sau ((?:T\d{3}(?:, )?)+)", line)
            self.assertTrue(deps or i == 1, line)
            for d in re.findall(r"T(\d{3})", deps[1] if deps else ""):
                self.assertLess(int(d), i, line)

    def test_moi_story_co_nhan(self):
        story = None
        for line in read("tasks.md").splitlines():
            if line.startswith("## "):
                m = re.search(r"User Story (\d)", line)
                story = m and m[1]
            elif line.startswith("- ["):
                self.assertEqual(f"[US{story}]" in line, bool(story), line)

    def test_moi_yeu_cau_deu_co_task(self):
        text = read("tasks.md").replace("SC-001 đến SC-007", " ".join(f"SC-00{n}" for n in range(1, 8)))
        need = set(re.findall(r"\*\*((?:FR|SC)-\d{3})\*\*", read("spec.md")))
        self.assertGreater(len(need), 30)
        self.assertEqual(need - set(re.findall(r"(?:FR|SC)-\d{3}", text)), set())

    def test_task_duoc_nhac_o_file_khac_co_that(self):
        ids = {f"T{i:03}" for i in range(1, len(TASKS) + 1)}
        for name in ("plan.md", "research.md", "quickstart.md"):
            self.assertEqual(set(re.findall(r"\bT\d{3}\b", read(name))) - ids, set(), name)

    def test_quyet_dinh_danh_so_lien_tuc(self):
        ids = [int(n) for n in re.findall(r"^\| (\d+) \|", read("research.md"), re.M)]
        self.assertEqual(ids, list(range(1, 23)))

    def test_lien_ket_tro_toi_file_co_that(self):
        for f in DIR.glob("*.md"):
            for link in re.findall(r"\]\((\./[^)#]+)\)", f.read_text(encoding="utf-8")):
                self.assertTrue((DIR / link).exists(), f"{f.name}: {link}")


if __name__ == "__main__":
    unittest.main()
