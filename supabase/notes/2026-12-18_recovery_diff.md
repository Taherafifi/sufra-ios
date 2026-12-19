# استرجاع بكود: الفرق بين اللي في الملف واللي ممكن يكون على الإنتاج

الملف: `supabase/migrations/2026-12-18_recovery_codes.sql`.
الوضع: **مش مطبّق مني**. واتقال إن الأربع دوال موجودة على الإنتاج بالفعل.

مش قادر أقرا تعريفات الإنتاج (مسار SQL في Management API بيرجع 404 عندي)، فالمكتوب هنا هو **اللي
ملفي بيعمله**، جنب كل حاجة الاستعلام اللي يقولك إذا كانت متطابقة مع الموجود ولا لأ.

## ١) العقد اللي التطبيق بيعتمد عليه (الأهم — لو مختلف، الشاشة هتقع)

| النداء | اللي التطبيق بيبعته | اللي بيتوقعه |
|---|---|---|
| `POST /rest/v1/rpc/issue_recovery_code` | `{"p_officer_user": "<uuid>"}` + توكن المستخدم | JSON string فيه الكود (أو null) |
| `POST /rest/v1/rpc/redeem_recovery_code` | `{"p_code": "<12 حرف>", "p_new_password": "<8+>"}` **من غير توكن** | void / 204 |

لو أسماء الباراميترز أو شكل الرد مختلفين في الموجود على الإنتاج، **التطبيق مش هيعرف يكلمهم**، وده
يتظبط في التطبيق مش في القاعدة.

## ٢) استعلامات قراءة بس (تتنفذ زي ما هي، مش بتغيّر حاجة)

```sql
-- أ) الدوال الموجودة وتوقيعاتها
select p.proname, pg_get_function_identity_arguments(p.oid) as args,
       pg_get_function_result(p.oid) as returns
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in ('sufra_is_manager','issue_recovery_code','redeem_recovery_code',
                    'recover_key','set_security_key')
order by 1;

-- ب) هل recover_key وset_security_key بقوا يرفضوا؟
select pg_get_functiondef(p.oid)
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname='public' and p.proname in ('recover_key','set_security_key');

-- ج) شكل جدول الأكواد لو موجود
select column_name, data_type, is_nullable
from information_schema.columns
where table_schema='public' and table_name in ('recovery_codes','recovery_redeem_attempts')
order by table_name, ordinal_position;

-- د) الصلاحيات
select p.proname, r.rolname, has_function_privilege(r.oid, p.oid, 'execute') as can_execute
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
cross join (select oid, rolname from pg_roles where rolname in ('anon','authenticated','public')) r
where n.nspname='public'
  and p.proname in ('issue_recovery_code','redeem_recovery_code','recover_key','sufra_is_manager')
order by 1, 2;

-- هـ) RLS على الجدولين
select relname, relrowsecurity from pg_class
where relname in ('recovery_codes','recovery_redeem_attempts','security_keys');
```

## ٣) كل جملة في ملفي، وبتغيّر إيه، وإزاي ترجع

| الجملة | بتغيّر إيه | الرجوع |
|---|---|---|
| `create or replace function recover_key` | الدالة بترفض بـ`question_recovery_closed` وترجّع صفر صفوف | التعريف القديم في `supabase/backup/recover_key_before_2026-12-18.sql` |
| `create or replace function set_security_key` | نفس الرفض: مفيش سؤال جديد بيتخزن | نفس ملف النسخة الاحتياطية |
| `create or replace function sufra_is_manager` | بتتكتب من جديد بـ`role in ('owner','deputy')` | لو موجودة بنفس المنطق: مفيش تغيير. لو موجودة بمنطق تاني: التعريف القديم من الاستعلام (ب) قبل التنفيذ |
| `create table if not exists recovery_codes` | بتعمل الجدول **بس لو مش موجود**. لو موجود بأعمدة مختلفة، الجملة بتتخطى، والدوال هتفشل وقت أول استخدام | `drop table public.recovery_codes` (لو الجدول اتعمل بالجملة دي، ومفيش بيانات) |
| `create table if not exists recovery_redeem_attempts` | نفس الكلام | `drop table public.recovery_redeem_attempts` |
| `create or replace function issue_recovery_code` | ١٢ حرف من `23456789ABCDEFGHJKLMNPQRSTUVWXYZ`، بصمة sha256، صلاحية ساعة، بترجّع الكود مرة واحدة | التعريف القديم من الاستعلام (ب) |
| `create or replace function redeem_recovery_code` | ٢٠ محاولة/ساعة، ٥ للكود، بيحرق الكود، بيحدّث `auth.users.encrypted_password` (bcrypt cost 10)، وبيقطع `auth.refresh_tokens` | التعريف القديم؛ **واللي غيّر كلمة سر بكود ما بيرجعش** (بس يقدر يغيّرها تاني) |
| `revoke/grant` | `anon` ممنوع من الإصدار، مسموح بالاستخدام | `grant execute ... to anon` زي ما كانت |

## ٤) اللي لسه مش متأكد منه في ملفي

- قيم `members.role` الحقيقية (`owner`/`deputy` ولا غيرهم).
- هل فيه عمود حالة عضوية (لو فيه، العضو المفصول لازم يتستثنى من `sufra_is_manager`).
