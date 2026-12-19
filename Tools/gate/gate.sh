#!/usr/bin/env bash
# البوابة: كل الملفات اللي بتتجمّع على أي جهاز فيه Swift، من غير Xcode ومن غير iOS SDK.
#
# المشكلة اللي بتحلها: البوابة كانت على جهاز واحد بس، ف«عدّى في البوابة» كان كلامي أنا. دلوقتي
# السكريبت والقايمة في الريبو، وأي حد عنده Swift 5.9 بيشغّلها بأمر واحد.
#
# **القايمة مجموع الفروع، مش كل فرع.** فرع فيه ٢١ من ٤٥ ملف طبيعي جدًا، والسكريبت ما بيقفش عليه:
# بيطبع `ABSENT n:` بأسماء الناقص، وبيكمّل على الموجود.
#
#   Tools/gate/gate.sh             # عادي: الناقص بيتقال وبيعدّي
#   Tools/gate/gate.sh --strict    # صارم: أي ملف ناقص = فشل. ده اللي بيتشغّل على فرع الدمج
#
# اللي هي مش هي: مش بناء. مش بتعرف حاجة عن SwiftUI ولا UIKit ولا عن توفر واجهات iOS.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../.." && pwd)"
build="$root/.gate-build"
swift_bin="${SWIFT:-swift}"
strict=0
extra=()

for arg in "$@"; do
  case "$arg" in
    --strict) strict=1;;
    *) extra+=("$arg");;
  esac
done

if ! command -v "$swift_bin" >/dev/null 2>&1; then
  echo "مفيش swift على المسار. حدّد المسار: SWIFT=/path/to/swift Tools/gate/gate.sh" >&2
  exit 127
fi

rm -rf "$build"
mkdir -p "$build/Sources/Sufra" "$build/Tests/SufraTests"

sources=0
tests=0
absent=()
expected=0
while IFS= read -r path; do
  case "$path" in ''|'#'*) continue;; esac
  expected=$((expected+1))
  if [ ! -f "$root/$path" ]; then
    absent+=("$path")
    continue
  fi
  case "$path" in
    Sufra/*)      ln -s "$root/$path" "$build/Sources/Sufra/$(basename "$path")"; sources=$((sources+1));;
    SufraTests/*) ln -s "$root/$path" "$build/Tests/SufraTests/$(basename "$path")"; tests=$((tests+1));;
    *) echo "مسار مش معروف في files.txt: $path" >&2; exit 1;;
  esac
done < "$here/files.txt"

if [ "${#absent[@]}" -gt 0 ]; then
  echo "ABSENT ${#absent[@]}: ${absent[*]}"
  if [ "$strict" = "1" ]; then
    echo "الوضع الصارم: القايمة كاملة مطلوبة على الفرع ده، وفيها ${#absent[@]} ناقص من $expected." >&2
    exit 1
  fi
fi

if [ "$sources" = "0" ]; then
  echo "مفيش ولا ملف مصدر موجود على الفرع ده — مش هبني باكدج فاضي." >&2
  exit 1
fi

# البدائل: الأنواع اللي الملفات دي بتستخدمها وبتتنفّذ في ملفات برّه البوابة.
ln -s "$here/GateStubs.swift" "$build/Sources/Sufra/GateStubs.swift"

cat > "$build/Package.swift" <<'PKG'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SufraGate",
    targets: [
        .target(name: "Sufra", path: "Sources/Sufra"),
        .testTarget(name: "SufraTests", dependencies: ["Sufra"], path: "Tests/SufraTests")
    ]
)
PKG

echo "البوابة: $sources ملف مصدر، $tests ملف تست — من $root (من $expected في القايمة)"
cd "$build"
"$swift_bin" test ${extra+"${extra[@]}"}
