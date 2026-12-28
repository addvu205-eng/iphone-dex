#!/usr/bin/env bash
# Quét file git theo dõi: file ký, thông tin riêng, API cấm (FR-021, M11, M12). Chạy ở gốc repo.
set -uo pipefail
loi=0
bao() { [ -z "$2" ] || { printf 'CẤM - %s:\n%s\n' "$1" "$2"; loi=1; }; }

bao "file ký hoặc file build" "$(git ls-files | grep -iE '\.(ipa|p12|cer|key|pem|mobileprovision|xcresult)(/|$)|\.xcodeproj/|(^|/)\.env$')"
# -l: chỉ in tên file, để log CI không lặp lại bí mật
bao "khóa riêng, token, email, đường dẫn máy" "$(git grep -lIE 'BEGIN [A-Z ]*PRIVATE KEY|gh[opsu]_[A-Za-z0-9]{20}|[A-Za-z0-9._%+-]+@(gmail|icloud|outlook|hotmail)\.com|[Cc]:[\\/]+Users[\\/]')"
bao "thư viện ngoài" "$(git grep -nE '\.package\(url:' -- '*.swift'; git grep -nE '^ +(url|github):' -- project.yml)"
bao "API không được dùng" "$(
  git grep -nE 'httpCookieStore|isInspectable|NSAllowsArbitraryLoads|\b(print|debugPrint|NSLog|os_log|Logger)\(|UIApplication\.shared\.open' -- App DesktopCore project.yml
  git grep -nE 'customUserAgent' -- App DesktopCore project.yml ':!App/Apps/Browser/WebTab.swift'
)"
bao "giả danh trình duyệt khác" "$(git grep -nE 'Chrome/|CriOS|Firefox/|FxiOS|Edg(A|iOS)?/|OPR/' -- App)"
exit $loi
