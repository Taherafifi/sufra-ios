# أرشيف الموقع الحي — sufra-mis.pages.dev

نسخ حرفية من الرد اللي رجّع من Cloudflare Pages يوم ٢٠٢٦-١٢-٢١ الساعة ٠٠:٥٨ بتوقيت القاهرة.
مفيش أي تعديل على المحتوى: كل ملف هو نفس البايتات اللي وصلت، والـsha256 تحت محسوب على البايتات دي.

| الملف | المصدر | النوع | بايت | sha256 الأصل | sha256 الملف في الريبو |
| --- | --- | --- | --- | --- | --- |
| `web-archive/privacy.html` | https://sufra-mis.pages.dev/privacy | text/html; charset=utf-8 | 5444 | `9aaca48d25830162f6cc0a49addfd77352a1068554fc6a7eff343910e41163f1` | `ee5ff60b1983be817f550a6ffcace06f4b2b304694f0d2bc1888aebe82373e24` |
| `web-archive/index.html` | https://sufra-mis.pages.dev/ | text/html; charset=utf-8 | 629546 | `26d547c4fcdf18658e1af6a1a59504e83fde1b9ab8829d10c46f12969af18dea` | `a9d60ea50296d3f9246853d0e4d1d628d5c81e188ba054ba948b4b21fa8e0e56` |
| `web-archive/manifest.webmanifest` | https://sufra-mis.pages.dev/manifest.webmanifest | application/manifest+json | 691 | `273c0fd6d2fa41c35df0ad34bccbb061c1017ab6c927ede8ff32c84430520c9c` | `273c0fd6d2fa41c35df0ad34bccbb061c1017ab6c927ede8ff32c84430520c9c` |

## الفرق الوحيد بين الأصل والملف

- `privacy.html` و`index.html`: سطر تعليق واحد في أول الملف (المصدر والتاريخ والهاش). اللي بعده نسخة حرفية.
- `manifest.webmanifest`: من غير أي سطر — JSON مابيقبلش تعليقات، فأي سطر كان هيكسره. مصدره وهاشه في الجدول فوق.

## إزاي يتأكد

```
curl -sSL --compressed https://sufra-mis.pages.dev/privacy | sha256sum
tail -n +2 web-archive/privacy.html | sha256sum
```

الاتنين لازم يطلعوا نفس الهاش.
