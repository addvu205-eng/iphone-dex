"""Kiểm hướng dẫn cài đặt và cấu hình CI. Chạy trong bash: python -m unittest discover -s tests"""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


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


if __name__ == "__main__":
    unittest.main()
