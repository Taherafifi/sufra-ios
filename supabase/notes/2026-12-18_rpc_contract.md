# عقد التطبيق مع الـRPCs

كل نداء بيعمله التطبيق على قاعدة الإنتاج. **اللي مكتوب هنا هو اللي التطبيق بيبعته واللي بيتوقعه**،
مقروء من الكود نفسه (الملف والسطر في العمود الأخير). لما تيجي توقيعات الدوال الحقيقية، المقارنة
سطر بسطر.

`token` معناه: **لا** = النداء بيروح بالـanon key بس (المستخدم مش داخل)، **أيوه** = بتوكن جلسة
المستخدم.

## الأمان والاسترجاع

| الدالة | اللي بيتبعت | token | اللي التطبيق بيتوقعه | فين |
|---|---|---|---|---|
| `recover_key` | `{"p_name": string}` | لا | مصفوفة كائنات: `display_name, question, salt, nonce, ciphertext, iters` (عدد صحيح) | `AppModel.swift:242` |
| `set_security_key` | `{"p_question": string, "p_answer_len": int, "p_salt": string, "p_nonce": string, "p_ciphertext": string, "p_iters": int}` | أيوه | void | `AppModel.swift:311` |
| `redeem_recovery_code` | `{"p_code": string, "p_new_password": string}` | **لا** | void (أي 2xx) | `AppModel.swift:417` |
| `issue_recovery_code` | `{"p_officer_user": uuid}` | أيوه | **JSON string** فيه الكود نفسه | `AppModel.swift:431` |
| `delete_my_account` | `{}` | أيوه | void؛ والرفض بييجي في رسالة الخطأ بكلمة `owner_has_members` | `AppModel.swift:454` |
| `code_kind` | `{"p_code": string}` | لا | **نص خام** واحد من: `battalion, deputy, officer, used, expired, empty, unknown, null` | `SignUp.swift:46` |

## المستند

| الدالة | اللي بيتبعت | token | اللي التطبيق بيتوقعه | فين |
|---|---|---|---|---|
| `save_data_v2` | `{"p_base": int, "p_data": object}` | أيوه | **رقم** = النسخة الجديدة بعد الحفظ | `AppModel.swift:734` |

## الشات

| الدالة | اللي بيتبعت | token | اللي التطبيق بيتوقعه | فين |
|---|---|---|---|---|
| `send_message` | `{"p_body": string, "p_mentions": [string], "p_kind"?: "complaint", "p_reply_to"?: number}` | أيوه | void | `AppModelChat.swift:57` |
| `mark_read` | `{}` | أيوه | void | `AppModelChat.swift:68` |
| `chat_receipts` | `{}` | أيوه | مصفوفة `ChatReceipt` | `AppModelChat.swift:111` |
| `chat_typing_now` | `{}` | أيوه | مصفوفة كائنات فيها `name` | `AppModelChat.swift:128` |
| `chat_set_typing` | `{}` | أيوه | void | `AppModelChat.swift:146` |
| `set_muted` | `{"p_user": string, "p_muted": bool}` | أيوه | void | `AppModelChat.swift:161` |
| `mentions_count` | `{}` | أيوه | **عدد صحيح** | `AppModelChat.swift:173` |

## الأعضاء والدعوات

| الدالة | اللي بيتبعت | token | اللي التطبيق بيتوقعه | فين |
|---|---|---|---|---|
| `create_invite` | `{"p_kind": string, "p_name": string, "p_officer_ref": uuid \| null}` | أيوه | void | `AppModelInvites.swift:121` |
| `revoke_invite` | `{"p_code": string}` | أيوه | void | `AppModelInvites.swift:135` |
| `join_with_code` | `{"p_code": string}` | أيوه | void | `AppModelInvites.swift:154` |
| `discharge_member` | `{"p_user": uuid, "p_name": string, "p_fee_full": 0, "p_prorated": 0, "p_paid": 0, "p_bal": 0, "p_cash": 0, "p_served": 0, "p_period": 0}` | أيوه | void | `AppModelInvites.swift:189` |
| `is_admin` | `{}` | أيوه | النص فيه `true` | `AppModelInvites.swift:250` |
| `admin_codes` | `{}` | أيوه | مصفوفة `AdminCode` (`code, note, battalion_name, used_at, expires_at`) | `AppModelInvites.swift:258` |
| `admin_battalions` | `{}` | أيوه | مصفوفة `AdminBattalion` (`name, members`) | `AppModelInvites.swift:266` |
| `admin_new_code` | `{"p_note": string}` | أيوه | void | `AppModelInvites.swift:276` |
| `admin_revoke_code` | `{"p_code": string}` | أيوه | void | `AppModelInvites.swift:289` |
| `register_battalion` | `{"p_code": string, "p_name": string, "p_my_name": string}` | أيوه | void (الحالة < 400 = نجاح) | `SignUp.swift:147` |

## طلبات السداد

| الدالة | اللي بيتبعت | token | اللي التطبيق بيتوقعه | فين |
|---|---|---|---|---|
| `submit_payment` | `{"p_amount": number, "p_note": string, "p_proof": string, "p_key": string}` | أيوه | void | `AppModelPayments.swift:69` |
| `cancel_payment` | `{"p_id": int}` | أيوه | void | `AppModelPayments.swift:86` |
| `decide_payment` | `{"p_id": int, "p_confirm": bool, "p_amount": number \| null, "p_note": string}` | أيوه | void | `AppModelPayments.swift:117` |
| `get_payment_proof` | `{"p_id": int}` | أيوه | نص بيبدأ بـ`data:image/` | `AppModelPayments.swift:134` |

## الجداول اللي التطبيق بيقراها مباشرة (مش RPC)

`battalion_data`, `invites`, `members`, `messages`, `payment_requests` — كلها GET.
**`security_keys` مش فيهم**، ومفيش أي قراءة مباشرة عليه.

## اللي التطبيق بيعتمد عليه في شكل الخطأ

- رسالة الخطأ بتتقري من `message` في جسم الرد، وبيتدوّر فيها على كلمات معيّنة:
  `owner_has_members`، `too_many_tries`، `not_manager`، `not_in_battalion`، `question_recovery_closed`،
  `code_not_found`، `code_used`، `code_expired`، `code_burned`، `password_too_short`، `user_not_found`.
- **أي تغيير في نص أو كود الخطأ بيكسر الترجمة العربية**، والرسالة هتظهر إنجليزي للمستخدم.
