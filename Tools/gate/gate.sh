#!/usr/bin/env bash
# البوابة: كل الملفات اللي بتتجمّع على أي جهاز فيه Swift، من غير Xcode ومن غير iOS SDK.
#
# **القايمة مش ثابتة.** كل `SufraTests/*.swift` في الشجرة بيدخل لوحده، زيادة على اللي في
# `files.txt`. تست جديد بيتكتب النهاردة بيتشغّل النهاردة، من غير ما حد يفتكر يضيفه في قايمة.
#
# كل ملف تست بيتجرّب لوحده على الموديول المبني:
#   • كومبايل ← بيدخل الباكدج وبيتشغّل
#   • مابيكومبايلش ومش في `files.skip.txt` ← **فشل**، بالملف وسطر الخطأ: يا تضيفله المصدر اللي
#     بيناديه، يا تضيفه في المهارب بسبب. مفيش سكوت.
#   • في `files.skip.txt` ← بيتخطّى، وسببه بيتطبع كل ران. ولو بقى يكومبايل، الران بيحمر.
#
#   Tools/gate/gate.sh             # عادي: الناقص من القايمة بيتقال وبيعدّي
#   Tools/gate/gate.sh --strict    # صارم: أي ملف ناقص من القايمة = فشل. لفرع الدمج.
#
# اللي هي مش هي: مش بناء. مش بتعرف حاجة عن SwiftUI ولا UIKit ولا عن توفر واجهات iOS.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../.." && pwd)"
build="$root/.gate-build"
skipfile="$here/files.skip.txt"
swift_bin="${SWIFT:-swift}"
strict=1
extra=()

for arg in "$@"; do
  case "$arg" in
    --strict) strict=1;;
    --partial) strict=0;;
    *) extra+=("$arg");;
  esac
done

if ! command -v "$swift_bin" >/dev/null 2>&1; then
  echo "مفيش swift على المسار. حدّد المسار: SWIFT=/path/to/swift Tools/gate/gate.sh" >&2
  exit 127
fi

# بنمسح الشجرة المربوطة بس، وبنسيب .build: البناء التاني بيبقى تزايدي بدل ما يعيد كل حاجة.
rm -rf "$build/Sources" "$build/Tests" "$build/Package.swift"
mkdir -p "$build/Sources/Sufra" "$build/Tests/SufraTests"

declare -A skip_reason=()
if [ -f "$skipfile" ]; then
  while IFS= read -r line; do
    case "$line" in ''|'#'*) continue;; esac
    path="${line%%|*}"; reason="${line#*|}"
    path="$(echo "$path" | xargs)"; reason="$(echo "$reason" | xargs)"
    [ -n "$path" ] && skip_reason["$path"]="$reason"
  done < "$skipfile"
fi

absent=()
expected=0
sources=0
declare -A linked=()

link_source() {
  ln -s "$root/$1" "$build/Sources/Sufra/$(basename "$1")"; sources=$((sources+1)); linked["$1"]=1
}

# ── ١) ملفات القايمة: المصادر دايمًا، والتستات اللي فيها ──
while IFS= read -r raw; do
  # الشكلين: سطر مسار لوحده، أو مسار وبعده `# تعليق` (زي قايمة م٢)
  path="${raw%%#*}"
  path="$(echo "$path" | xargs)"
  case "$path" in ''|'#'*) continue;; esac
  expected=$((expected+1))
  if [ ! -f "$root/$path" ]; then absent+=("$path"); continue; fi
  case "$path" in
    Sufra/*) link_source "$path";;
    SufraTests/*) : ;;   # بيتاخد من الشجرة تحت، زي أي تست تاني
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

ln -s "$here/GateStubs.swift" "$build/Sources/Sufra/GateStubs.swift"

# ── ٢) بناء الموديول لوحده الأول، عشان كل تست يتجرّب عليه ──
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

# الفحوصات الساكنة: نطاق private بين الملفات، ونوع معرّف مرتين، و`error =` جوّه catch.
# بتشتغل قبل أي بناء، وبتوقف كل حاجة لو لقيت واحدة.
python3 "$here/scope_check.py" || exit 1

cd "$build"
if ! "$swift_bin" build > build.log 2>&1; then
  echo "بناء الموديول وقع — دي أخطاء في ملفات المصدر نفسها:" >&2
  grep -m 20 -E "error:" build.log >&2 || tail -n 20 build.log >&2
  exit 1
fi

module_dir="$(dirname "$(find .build -name 'Sufra.swiftmodule' | head -1)")"
if [ -z "$module_dir" ] || [ ! -d "$module_dir" ]; then
  echo "مش لاقي الموديول بعد البناء — مفيش فحص." >&2
  exit 1
fi

# ── ٣) كل تست في الشجرة بيتجرّب لوحده ──
generated=0
tests=0
failed_unlisted=()
stale_skips=()
skip_names=()

# الفحص لكل ملف لوحده، بالتوازي. المهارب بتتفحص في الوضع الصارم بس: هي ٤٨ ملف، وفحصهم كلهم كل
# ران بيخلي البوابة دقيقتين بدل نص دقيقة. الران العادي بيفحص اللي بيدخل، والصارم بيثبت إن كل مهارب
# فعلاً بيفشل.
probe_out="$build/probe.txt"
: > "$probe_out"
probe_one() {
  local f="$1" bin="$2" mod="$3" out="$4"
  # سقف للفحص: SettleTests بيلفّ في التype-checker أكتر من ٢٠ ثانية على الموديول الناقص، وده كان
  # بيعلّق البوابة كلها. اللي بيعدّي السقف بيتحسب «مابيكومبايلش» بسبب مكتوب.
  if timeout 20 "$bin"c -typecheck -I "$mod" "$f" > "$f.err" 2>&1; then
    echo "OK $(basename "$f")" >> "$out"
  else
    reason="$(grep -m1 'error:' "$f.err" | sed 's|.*error: ||')"
    [ -n "$reason" ] || reason="الفحص طال أكتر من ٢٠ ثانية"
    echo "BAD $(basename "$f")|$reason" >> "$out"
  fi
  rm -f "$f.err"
}
export -f probe_one
if [ "$strict" = "1" ]; then
  ls "$root"/SufraTests/*.swift 2>/dev/null
else
  for f in "$root"/SufraTests/*.swift; do
    [ -f "$f" ] || continue
    [ -n "${skip_reason[SufraTests/$(basename "$f")]:-}" ] && continue
    echo "$f"
  done
fi | xargs -r -P "$(nproc 2>/dev/null || echo 4)" -I{} \
  bash -c 'probe_one "$@"' _ {} "$swift_bin" "$module_dir" "$probe_out"

for f in "$root"/SufraTests/*.swift; do
  [ -f "$f" ] || continue
  base="$(basename "$f")"
  rel="SufraTests/$base"
  generated=$((generated+1))
  # في الران العادي المهارب مابتتفحصش، فمفيش لها نتيجة — وده مش «الفحص مارجّعش نتيجة»
  if [ -n "${skip_reason[$rel]:-}" ] && [ "$strict" != "1" ]; then continue; fi
  line="$(grep -m1 " $base|\| $base\$" "$probe_out" || true)"
  case "$line" in
    OK*) 
      if [ -n "${skip_reason[$rel]:-}" ]; then
        stale_skips+=("$rel")
        continue
      fi
      ln -s "$f" "$build/Tests/SufraTests/$base"; tests=$((tests+1));;
    BAD*)
      if [ -z "${skip_reason[$rel]:-}" ]; then
        failed_unlisted+=("$rel — $(echo "$line" | sed 's|.*error: ||')")
      fi;;
    *) failed_unlisted+=("$rel — الفحص مارجّعش نتيجة");;
  esac
done

for p in "${!skip_reason[@]}"; do skip_names+=("$p"); done
IFS=$'\n' skip_sorted=($(printf '%s\n' "${skip_names[@]:-}" | sort)); unset IFS

echo "GENERATED $generated"
if [ "${#skip_names[@]}" -gt 0 ]; then
  echo "SKIPPED ${#skip_names[@]}: ${skip_sorted[*]}"
  for p in "${skip_sorted[@]}"; do echo "  SKIP $p — ${skip_reason[$p]}"; done
else
  echo "SKIPPED 0:"
fi
echo "البوابة: $sources ملف مصدر، $tests ملف تست — من $root (من $expected في القايمة)"

status=0
if [ "${#failed_unlisted[@]}" -gt 0 ]; then
  echo "--- تستات مابتتجمّعش ومش في files.skip.txt ---" >&2
  for f in "${failed_unlisted[@]}"; do echo "  $f" >&2; done
  echo "أضف الملف المصدر اللي بتستخدمه للقايمة، أو ضيفها في files.skip.txt بسبب مكتوب." >&2
  status=1
fi
if [ "${#stale_skips[@]}" -gt 0 ]; then
  echo "--- مهارب بقى يكومبايل، لازم يتشال من files.skip.txt ---" >&2
  for f in "${stale_skips[@]}"; do echo "  $f" >&2; done
  status=1
fi

if [ "$tests" -gt 0 ]; then
  "$swift_bin" test ${extra+"${extra[@]}"} || status=1
fi

exit "$status"
