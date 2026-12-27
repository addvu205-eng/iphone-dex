#!/usr/bin/env bash
# Tạo IphoneDex.xcodeproj từ project.yml bằng XcodeGen ghim phiên bản. Chạy trên macOS, ở gốc repo.
set -euo pipefail
curl -sSfL -o xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  xcodegen.zip" | shasum -a 256 -c
unzip -q xcodegen.zip
./xcodegen/bin/xcodegen generate
