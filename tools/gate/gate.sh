#!/usr/bin/env bash
# البوابة: كل الملفات اللي بتتجمّع على أي جهاز فيه Swift، من غير Xcode ومن غير iOS SDK.
#
# المشكلة اللي بتحلها: البوابة كانت على جهاز واحد بس، ف«عدّى في البوابة» كان كلامي أنا. دلوقتي
# السكريبت والقايمة في الريبو، وأي حد عنده Swift 5.9 بيشغّلها بأمر واحد.
#
# اللي هي مش هي: مش بناء. مش بتعرف حاجة عن SwiftUI ولا UIKit ولا عن توفر واجهات iOS، ومش بتشوف
# الملفات اللي برّه `files.txt`. أي ملف مش في القايمة بيتبني في ران macOS بس.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../.." && pwd)"
build="$root/.gate-build"
swift_bin="${SWIFT:-swift}"

if ! command -v "$swift_bin" >/dev/null 2>&1; then
  echo "مفيش swift على المسار. حدّد المسار: SWIFT=/path/to/swift tools/gate/gate.sh" >&2
  exit 127
fi

# فحص النطاق قبل أي بناء: دالة private بتتنادى من ملف تاني مش هتجمّع، والبوابة نفسها مابتشوفهاش.
python3 "$here/scope_check.py" || exit 1

rm -rf "$build"
mkdir -p "$build/Sources/Sufra" "$build/Tests/SufraTests"

sources=0
tests=0
while IFS= read -r path; do
  case "$path" in ''|'#'*) continue;; esac
  if [ ! -f "$root/$path" ]; then
    echo "الملف اللي في files.txt مش موجود: $path" >&2
    exit 1
  fi
  case "$path" in
    Sufra/*)      ln -s "$root/$path" "$build/Sources/Sufra/$(basename "$path")"; sources=$((sources+1));;
    SufraTests/*) ln -s "$root/$path" "$build/Tests/SufraTests/$(basename "$path")"; tests=$((tests+1));;
    *) echo "مسار مش معروف في files.txt: $path" >&2; exit 1;;
  esac
done < "$here/files.txt"

# البدائل: الأنواع اللي الملفات دي بتستخدمها وبتتنفّذ في ملفات برّه البوابة.
ln -s "$here/GateStubs.swift" "$build/Sources/Sufra/GateStubs.swift"

cat > "$build/Package.swift" <<'PKG'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SufraGate",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "Sufra", path: "Sources/Sufra"),
        .testTarget(name: "SufraTests", dependencies: ["Sufra"], path: "Tests/SufraTests")
    ]
)
PKG

echo "البوابة: $sources ملف مصدر، $tests ملف تست — من $root"
cd "$build"
# المقام من الكود، مش رقم مكتوب باليد (قرار الناظر في seq300/٣): العدد المتوقع بيتحسب من
# `func test` في ملفات القايمة نفسها، واللوج بيتقرأ عليه — صفر تست أو تستات اتشالت بيفشلوا.
"$swift_bin" test "$@" 2>&1 | tee gate.log
python3 "$root/tools/tests/counts.py" report --target gate --log "$build/gate.log"
