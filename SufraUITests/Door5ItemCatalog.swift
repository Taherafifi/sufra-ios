import Foundation

/// كتالوج معرّفات البنود + طابع سطر الدليل بصيغة المعرّف.
///
/// **ملف مولّد** من `evidence/door5/manifest-1185.csv` بـ`evidence/door5/tools/gen_item_catalog.py`.
/// متعدّلش بإيدك: أي تعديل بيتكتب فوقه، والمانيفست هو المصدر.
///
/// كل بند في السجل له معرّف واحد، والدليل بيطبع سطر واحد لكل معرّف:
///     ITEMS44-ITEM <id> <file>:<line> PASS|FAIL|SKIP <النص أو سبب التوقف>
/// التكرار (نفس البند في نفس التست لأكتر من شخص) بيتطبع `ITEMS44-ITEM-REPEAT` عشان مايبقاش
/// سطرين لنفس المعرّف، إلا لو النتيجة اختلفت — ساعتها التعارض بيطلع سطر ITEM تاني ويبان في الفحص.
enum Door5ItemCatalog {

    /// id \t file \t line \t text — سطر لكل بند من الـ١١٨٥.
    static let table = """
1	RootView.swift	87	المستند مكتوب بنسخة أحدث من التطبيق
2	RootView.swift	90	رقم شكل المستند
3	RootView.swift	153	الرئيسية
4	RootView.swift	167	المشتريات
5	DesignedTabBar.swift	24	الوجبات
6	RootView.swift	190	المخزون
7	RootView.swift	208	المزيد
8	RootView.swift	249	فيه تعديل جديد من حد تاني
9	RootView.swift	253	حمّل الجديد
10	RootView.swift	300	لسه بنتأكد من حسابك في الكتيبة
11	RootView.swift	302	السيرفر ما جاوبش على السؤال اللي بيسأل: الحساب ده مربوط بضابط ولا لسه؟ لحد ما يجاوب، مفيش شاشة بتفتح.
12	RootView.swift	312	خروج من الحساب
13	RootView.swift	316	بنتأكد من حسابك في الكتيبة...
14	RootView.swift	338	حسابك اتفصل من الكتيبة
15	RootView.swift	340	مش مسموح لك تشوف شاشات الكتيبة بعد الفصل. تقدر تنزّل بياناتك وتقراها من الملف، أو تنضم لكتيبة تانية بكود من مسؤولها. لو الفصل حصل بالغلط، كلّم مسؤول الكتيبة.
16	RootView.swift	355	خروج من الحساب
17	RootView.swift	366	إلغاء
18	RootView.swift	391	إلغاء
19	RootView.swift	394	اختار الكتيبة
20	RootView.swift	453	مش عارفين نتأكد من حسابك في الكتيبة
21	RootView.swift	455	النت قطع قبل ما نعرف انت مسؤول ولا ضابط، فمفيش شاشات هتفتح لحد ما نتأكد.
22	RootView.swift	465	خروج من الحساب
23	SignInView.swift	123	سفرة
24	SignInView.swift	126	مخزون ووجبات وقفل يومية
25	SignInView.swift	224	مش معاك كود؟ كلّم المطور
26	SignInView.swift	243	تغيير
27	SignInView.swift	258	الإيميل
28	SignInView.swift	292	كلمة السر
29	SignInView.swift	335	الإيميل تاني
30	SignInView.swift	357	الإيميلين مش زي بعض — اتأكد من الإيميل فوق
31	SignInView.swift	369	كلمة السر تاني
32	SignInView.swift	390	كلمتي السر مش زي بعض — اتأكد من كلمة السر فوق
33	SignInView.swift	443	نسيت كلمة السر؟
34	SignInView.swift	457	عندك كود استرجاع من مسؤول الكتيبة؟
35	SignInView.swift	581	نفس حساب سفرة اللي بتستخدمه على الويب
36	JoinBattalionView.swift	20	حسابك مش مربوط بكتيبة
37	JoinBattalionView.swift	22	اكتب كود الدعوة اللي المسؤول بعتهولك، أو كود الكتيبة لو بتبدأ كتيبة جديدة.
38	JoinBattalionView.swift	37	خروج من الحساب
39	RecoveryCodeView.swift	33	اطلب من مسؤول الكتيبة كود استرجاع. صلاحيته ساعة، وبيدخل مرة واحدة.
40	RecoveryCodeView.swift	94	رجوع لتسجيل الدخول
41	RecoveryCodeView.swift	101	استرجاع بكود
42	RecoveryView.swift	39	مفيش حساب بالاسم ده، أو الحساب ملوش سؤال أمان متسجل. كلّم القائد.
43	RecoveryView.swift	99	قفلنا الشاشة بعد \\(RecoveryLock.maxTries) محاولة. استنى ربع ساعة وجرّب تاني، أو كلّم مسؤول الكتيبة.
44	RecoveryView.swift	116	دخلت بسؤال الأمان
45	SecurityQuestionView.swift	72	الجواب لازم 8 حروف على الأقل. الجواب القصير بيتخمّن بسهولة، والباقي على السيرفر مجرد نص مشفّر.
46	SecurityQuestionView.swift	94	لو نسيت كلمة السر، هتكتب اسمك في شاشة الدخول وتجاوب سؤالك، والتطبيق بيفتح الحساب من غير ما حد يشوف كلمة السر.
47	SecurityQuestionView.swift	100	سؤال الأمان
48	DepartedView.swift	32	السطور دي للقراءة بس. هو مش على القايمة، فمفيش تعديل من هنا.
49	DepartedView.swift	55	الضابط ما يخرجش ولا يتفصل غير لما يصفّي وتبقى ذمته صفر. الأرقام دي هي اللي اتسجلت وقت ما خرج، وبتفضل للقراءة. اللي يتسجل عليه دين بيفضل محسوب في «اللي على الضباط» لحد ما يتقفل، ومش بيتشال بخروجه.
50	DepartedView.swift	64	مفيش أكل مسجل باسمه.
51	DepartedView.swift	79	مفيش دفعات مسجلة باسمه.
52	DepartedView.swift	93	مفيش سطور أساسي باسمه.
53	DeviceCheckView.swift	26	بيفحص...
54	DeviceCheckView.swift	39	ابدأ الفحص: بيجرّب على الجهاز ده الاتصال بالسيرفر، والجلسة، والملف اللي محمّل، وصلاحية الكتابة، والتخزين، والمشاركة، والأرقام بالعربي.
55	DeviceCheckView.swift	66	شارك التقرير
56	DeviceCheckView.swift	73	فحص الجهاز
57	TourView.swift	43	السابق
58	TourView.swift	49	خلصت
59	TourView.swift	57	التالي
60	TourView.swift	62	تخطّي الجولة
61	TourView.swift	69	الجولة بتظهر مرة واحدة في الرئيسية. تقدر ترجعها من «الدليل» في أي وقت.
62	TourView.swift	76	جولة سريعة
63	LockScreen.swift	23	سُفرة مقفولة
64	LockScreen.swift	46	استخدم كلمة السر
65	LockScreen.swift	126	سُفرة
66	OfficerView.swift	48	حسابك مش مربوط بضابط في الكتيبة.
67	OfficerView.swift	51	تحديث
68	OfficerView.swift	57	خروج
69	OfficerView.swift	78	\\(min(unread, 99))
70	OfficerView.swift	97	حسابي
71	OfficerView.swift	111	أهلاً \\(page.name)
72	OfficerView.swift	128	جنيه
73	OfficerView.swift	145	تفصيلة الحساب
74	OfficerView.swift	150	بنود عليك
75	OfficerView.swift	154	بالجنيه
76	OfficerView.swift	234	آخر دفعة \\(Theme.number(last.amount)) جنيه بتاريخ \\(HomeEngine.dayLabel(last.d))
77	OfficerView.swift	240	الدفع بيتسجل من مسؤول الميس. لو في حاجة غلط في كشفك كلّمه.
78	HomeView.swift	129	تراجع
79	HomeView.swift	130	إلغاء
80	HomeView.swift	132	هيرجع المستند لحالته قبل آخر عملية، والرجوع نفسه بيتسجل في السجل.
81	HomeView.swift	230	\\(min(count, 99))
82	HomeView.swift	313	جولة سريعة
83	HomeView.swift	320	خمس خطوات لأول أسبوع
84	HomeView.swift	382	\\(MealEngine.typeLabel(mealType)) النهاردة
85	HomeView.swift	395	الموجودين
86	HomeView.swift	399	\\(present) من \\(s.officerCount)
87	HomeView.swift	626	تاريخ الأسعار
88	HomeView.swift	661	تراجع عن آخر عملية
89	PurchasesView.swift	109	المشتريات
90	PurchasesView.swift	142	تمام
91	PurchasesView.swift	262	احذف
92	PurchasesView.swift	264	إلغاء
93	PurchasesView.swift	434	جنيه
94	PurchasesView.swift	531	عدّت 30 يوم على رفعها. نزّلها على تليفونك لو محتاجها.
95	PurchasesView.swift	540	نزّلها على التليفون
96	PurchasesView.swift	663	جنيه
97	PurchasesView.swift	688	احذف
98	PurchasesView.swift	700	•
99	PurchasesView.swift	737	وحدة تانية (اكتبها)
100	PurchasesView.swift	853	حلّل الجملة
101	PurchasesView.swift	883	المخزن فاضي — الصنف الجديد ده أول واحد.
102	PurchasesView.swift	931	الدفع
103	PurchasesView.swift	951	الخزنة
104	PurchasesView.swift	952	عهدة \\($0)
105	PurchasesView.swift	974	افتح شاشة الغاز
106	PurchasesView.swift	978	التوزيع على الوجبات بيتم من شاشة الغاز: هي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل.
107	PurchasesView.swift	986	اختار صور الفاتورة
108	PurchasesView.swift	992	صوّر الفاتورة
109	PurchasesView.swift	1000	افتح إعدادات الجهاز
110	PurchasesView.swift	1021	الحد 3 صور للفاتورة، وبتتخزن على الموبايل زي ما الويب بيخزنها في المتصفح.
111	PurchasesView.swift	1030	مشتريات جديدة
112	PurchasesView.swift	1034	إلغاء
113	PurchasesView.swift	1193	الصورة مش موجودة على الجهاز ده
114	PurchasesView.swift	1216	تم
115	PurchasesView.swift	1233	مفيش مشتريات تحسب منها الأسعار.
116	PurchasesView.swift	1250	أقل \\(Theme.number(p.min)) · أعلى \\(Theme.number(p.max)) · متوسط \\(Theme.number(p.avg))
117	PurchasesView.swift	1254	أرخص مورد: \\(p.cheapestWho) (\\(Theme.number(p.cheapestPrice)))
118	PurchasesView.swift	1259	الأرقام دي على \\(Theme.number(Double(p.skipped))) مشتريات بوحدة تانية مش بتتحول لـ\\(p.unit) — مش داخلة في الحساب.
119	PurchasesView.swift	1273	تاريخ الأسعار
120	PurchasesView.swift	1288	تم
121	BuyDetailView.swift	29	احذف المشتريات دي
122	BuyDetailView.swift	55	تم
123	BuyDetailView.swift	60	احذف
124	BuyDetailView.swift	61	إلغاء
125	BuyDetailView.swift	63	الصف بيتشال من الحساب ويفضل في السلة ٣٠ يوم.
126	SuppliersView.swift	61	إجمالي المستحق للموردين
127	SuppliersView.swift	69	جنيه
128	SuppliersView.swift	79	عهد مع المسؤولين
129	SuppliersView.swift	91	عليهم
130	SuppliersView.swift	183	مستحقة
131	SuppliersView.swift	197	سداد
132	SuppliersView.swift	202	إلغاء
133	SuppliersView.swift	211	تاريخ السداد
134	SuppliersView.swift	239	سداد
135	SuppliersView.swift	254	حساب المورد وحركاته
136	SuppliersView.swift	291	مفيش مستحقات.
137	SuppliersView.swift	328	مفيش مستحقات
138	SuppliersView.swift	332	حركاته
139	SuppliersView.swift	364	دفع زيادة
140	SuppliersView.swift	420	مفيش مستحقات ولا عهد.
141	SuppliersView.swift	446	سداد المورد بيخرج من الخزنة وبينقص اللي ليه. اللي ليه = ديون افتتاحية + اللي لسه على كل شراء − كل اللي اتدفع له من الخزنة. لو اتدفع له أكتر من اللي ليه بيظهر «دفع زيادة».
142	SuppliersView.swift	467	الموردين والعهد
143	SuppliersView.swift	481	مورد جديد
144	SupplierDetailView.swift	77	قيد مستحق
145	SupplierDetailView.swift	108	الدفعة بتتخصم من أول بضاعة ليه لآخرها.
146	SupplierDetailView.swift	117	غيّر الاسم
147	SupplierDetailView.swift	127	امسحه خالص
148	SupplierDetailView.swift	141	غيّر
149	SupplierDetailView.swift	142	إلغاء
150	SupplierDetailView.swift	144	الاسم بيتغيّر على كل مشترياته ودفعاته، والمستحق فضله زي ما هو.
151	SupplierDetailView.swift	147	امسح
152	SupplierDetailView.swift	148	إلغاء
153	SupplierDetailView.swift	150	المسح للمورد اللي مالوش أي حركات. لو عليه مشتريات أو دفعات، أرشفه بدل ما تمسحه.
154	SupplierDetailView.swift	154	تم
155	StatementsView.swift	46	جهّز كشف كل ضابط وشاركه، وبعدها علّم عليه «تم».
156	StatementsView.swift	51	التمت \\(markedCount) من \\(officers.count)
157	StatementsView.swift	54	ابدأ الإرسال بالترتيب
158	StatementsView.swift	62	هتمشي عليهم واحد واحد، وكل كشف هيتشارك لوحده
159	StatementsView.swift	102	جهّز الكشف، شاركه من هنا، وبعدها «تم». العلامة دي اللي قفل الشهر بيقراها، فمفيش علامة من غير مشاركة.
160	StatementsView.swift	135	إرسال الكشوف
161	StatementsView.swift	244	اتسجل
162	StatementsView.swift	263	تم
163	StatementsView.swift	268	ارجّع العلامة
164	SpendView.swift	77	اختار
165	SpendView.swift	85	مفيش موردين عليهم مستحقات. اختار «حد تاني» واكتب الاسم.
166	SpendView.swift	94	+ مورد جديد
167	SpendView.swift	123	لسه مفيش مصاريف مسجلة.
168	SpendView.swift	166	المصروف بيخرج من الخزنة على طول. لو اللي اتدفع له مورد بينقص دينه، ولو حد تاني (سباك، عامل، بتاع تلاجات) بيتسجل باسمه ومش بينقص دين حد. غاز مدفوع من غير أنبوبة يتسجل من هنا.
169	SpendView.swift	172	مصروف
170	SpendView.swift	191	امسح
171	SpendView.swift	196	إلغاء
172	SpendView.swift	198	السطر بيروح للسلة، وتقدر ترجّعه من هناك.
173	CashBookView.swift	52	الدفتر ده للقراءة — مفيش حركة بتتكتب منه. كل سطر جايب من الشاشة اللي حصلت فيها: التحصيل (دفعة من ضابط)، إيداع أساسي الميس وتكملته، كاش ضيف، عهدة ورجوع عهدة، شراء بضاعة، المصروف وسداد المورد، تصفية ضابط، وتحصيل عجز استلام. الرصيد الافتتاحي من رصيد البداية.
174	CashBookView.swift	55	العدّ اللي بتكتبه تحت بيتسجل للمقارنة بس، ومش بيحرّك الدفتر ولا بيضيف سطر في الدفتر.
175	CashBookView.swift	65	سجّل العدّ
176	CashBookView.swift	86	+\\(Theme.number(row.i))
177	CashBookView.swift	90	−\\(Theme.number(row.o))
178	CashBookView.swift	93	الرصيد \\(Theme.number(row.bal))
179	CashBookView.swift	104	دفتر الخزنة
180	PaymentRequestsView.swift	73	الإيصال
181	PaymentRequestsView.swift	84	تأكيد
182	PaymentRequestsView.swift	94	رفض
183	PaymentRequestsView.swift	121	مفيش طلبات سداد مستنية قرارك.
184	PaymentRequestsView.swift	150	القرار هنا هو اللي بيسجّل السداد في حسابات الميس. الطلب لوحده مش بيحرّك أي رقم، والطلب اللي اتقرر ما بيتقررش تاني.
185	PaymentRequestsView.swift	158	طلبات السداد
186	PaymentRequestsView.swift	168	تأكيد
187	PaymentRequestsView.swift	172	إلغاء
188	PaymentRequestsView.swift	175	رفض الطلب
189	PaymentRequestsView.swift	179	إلغاء
190	PaymentRequestsView.swift	197	إغلاق
191	PaymentRequestsView.swift	205	تمام
192	PaymentRequestsView.swift	207	الصورة اتمسحت (بتتمسح بعد 30 يوم من رفعها)
193	SettleSheet.swift	39	حسابه مقفول بتصفية اتدفعت
194	SettleSheet.swift	49	الصافي
195	SettleSheet.swift	61	الصافي = حسابه الحالي − أساسي الميس اللي دفعه. اللي دفعه بيتحسب دفعة مقدّمة على اللي أكله، فمش بيتخصم مرتين.
196	SettleSheet.swift	83	إلغاء التصفية
197	SettleSheet.swift	92	رجّعه للضباط
198	SettleSheet.swift	95	الرجوع متاح لحد ما الشهر يتقفل. بعد القفل مفيش رجوع.
199	SettleSheet.swift	100	المبلغ
200	SettleSheet.swift	109	التاريخ
201	SettleSheet.swift	114	حسابه خالص، مفيش حركة تتسجل.
202	SettleSheet.swift	127	تصفية
203	SettleSheet.swift	130	المبلغ اتحرك
204	SettleSheet.swift	133	رجوع
205	SettleSheet.swift	135	هيتكتب خروج الفلوس من الخزنة، وهو هيخرج من الضباط ومن كل شاشة بتتعامل معاه، وبياناته تفضل في الدفاتر للقراءة بس. الرجوع متاح لحد ما الشهر يتقفل، وبعد القفل مفيش رجوع.
206	SettleSheet.swift	138	رجّعه للضباط
207	SettleSheet.swift	141	رجوع
208	SettleSheet.swift	143	هيرجع على القايمة ببياناته وحسابه زي ما كان، والفلوس اللي اتحركت في التصفية هتتشال من الخزنة. بعد قفل الشهر مفيش رجوع.
209	SettleSheet.swift	146	إلغاء التصفية
210	SettleSheet.swift	149	رجوع
211	SettleSheet.swift	151	هيتشال سطر التصفية وبس. مفيش فلوس اتحركت، فمفيش حاجة ترجع.
212	SettleSheet.swift	189	إغلاق
213	NewSupplierPrompt.swift	26	ضيف
214	NewSupplierPrompt.swift	27	إلغاء
215	NewSupplierPrompt.swift	29	المورد بيتسجل بالاسم، ومستحقاته بتتكتب من المشتريات أو من دين افتتاحي.
216	MealsView.swift	45	الوجبات
217	MealsView.swift	72	استبدل القالب
218	MealsView.swift	76	سيب القديم
219	MealsView.swift	78	القالب «
220	MealsView.swift	228	احذف
221	MealsView.swift	233	تعديل
222	MealsView.swift	239	كقالب
223	MealsView.swift	246	رجّع توزيع الغاز
224	MealsView.swift	256	الجدول
225	MealsView.swift	257	اقتراح
226	MealsView.swift	283	احذف
227	MealsView.swift	285	إلغاء
228	MealsView.swift	471	دوس على وجبة محفوظة تفتح وجبة جديدة بنفس المكوّنات.
229	MealsView.swift	508	امسح القالب
230	MealsView.swift	569	جنيه
231	MealsView.swift	576	للفرد
232	MealsView.swift	624	اختار الصنف
233	MealsView.swift	659	مفيش أصناف في المخزن. سجّل المشتريات الأول.
234	MealsView.swift	818	مجانية للي أكلها، وتكلفتها بتتقسم بالتساوي على كل الضباط — فاللي ماكلش بيدفع نصيب اللي أكل.
235	MealsView.swift	831	مخزن
236	MealsView.swift	832	صرف
237	MealsView.swift	868	ضيف صنف
238	MealsView.swift	877	التكلفة الجاهزة بتُستخدم بس لو مفيش أصناف مسجلة.
239	MealsView.swift	887	\\(draft.eaters.count) من \\(model.doc.officers.count) ضابط
240	MealsView.swift	905	اختار الضابط
241	MealsView.swift	916	إجمالي التكلفة
242	MealsView.swift	940	غاز من الأنبوبة
243	MealsView.swift	951	الباقي في الأنبوبة \\(Theme.number(cylinder.remainingCents / 100)) جنيه. اللي تكتبه هنا بيتقسم على اللي أكلوا، وبيتخصم من الأنبوبة.
244	MealsView.swift	954	نصيب الواحد غاز \\(Theme.number(draft.gasCents / 100 / Double(draft.eaters.count))) جنيه
245	MealsView.swift	958	مفيش أنبوبة غاز مفتوحة دلوقتي، فمفيش غاز يتحسب على الوجبة دي. سجّل الأنبوبة من المشتريات لو الوجبة استخدمت غاز.
246	MealsView.swift	972	إلغاء
247	MealsView.swift	1035	(إجازة)
248	MealPlanView.swift	75	الأسبوع اللي فات
249	MealPlanView.swift	85	الأسبوع الجاي
250	MealPlanView.swift	108	· \\(MealEngine.kind(existing))
251	MealPlanView.swift	110	· للفرد \\(Theme.number(FinanceEngine.perHead(existing)))
252	MealPlanView.swift	116	تفاصيل
253	MealPlanView.swift	131	سجّل
254	MealPlanView.swift	152	الجدول
255	MealPlanView.swift	161	استبدل الخطة
256	MealPlanView.swift	168	سيبها زي ما هي
257	MealPlanView.swift	170	المكتوب دلوقتي:
258	MealPlanView.swift	320	مفيش آكلين مسجلين.
259	MealPlanView.swift	332	تفاصيل الوجبة
260	MealPlanView.swift	336	تعديل الوجبة
261	MealPlanView.swift	341	إغلاق
262	ArchivedMealsView.swift	22	مفيش وجبات محفوظة للشهر ده.
263	ArchivedMealsView.swift	28	\\(rows.count) وجبة · \\(Theme.number(portions)) نصيب
264	ArchivedMealsView.swift	30	الشهر مقفول — بتتقرا بس
265	ArchivedMealsView.swift	39	جنيه
266	ArchivedMealsView.swift	57	وجبات
267	ArchivedMealsView.swift	68	مدعومة
268	ArchivedMealsView.swift	78	+ غاز \\(Theme.number(row.gas))
269	ArchivedMealsView.swift	89	\\(MealEngine.ingredientsLine(row.meal)) · \\(row.kind)
270	SuggestView.swift	84	المخزون فاضي. سجّل مشتريات أو صرف الأول.
271	SuggestView.swift	95	أصناف مش داخلة في الاقتراح:
272	SuggestView.swift	105	الموجود مش كفاية لأي أكلة.
273	SuggestView.swift	121	يكفي \\(enough) فرد
274	SuggestView.swift	180	الخطة بتوزّع الموجود على الأيام من غير ما تكرر نفس الأكلة قريب، وبتقف لما المخزون يخلص.
275	SuggestView.swift	193	بيتكتب في الجدول اسم الأكلة بس — الحساب بيتم وقت ما تسجّل الوجبة بمكوناتها.
276	SuggestView.swift	207	اقتراح
277	InventoryView.swift	68	جرّب تاني
278	InventoryView.swift	110	المخزون
279	InventoryView.swift	117	تحديث المخزون
280	InventoryView.swift	124	جرد موجّه
281	InventoryView.swift	125	السلة
282	InventoryView.swift	172	جنيه في المخزن
283	InventoryView.swift	203	جرد موجّه
284	InventoryView.swift	216	اقترح وجبة من المخزون
285	InventoryView.swift	253	اللي اتصرف منها بيتخصم من الوجبات المسجلة. ضيفها للمشتريات عشان ترجع للمخزن.
286	InventoryView.swift	260	ضيفها للمشتريات
287	InventoryView.swift	322	باقي: بيتخصم من استهلاك الوجبات
288	InventoryView.swift	339	\\(Theme.number(line.value)) جنيه
289	InventoryView.swift	352	الرصيد = اللي اتشترى − اللي اتصرف في الوجبات المسجلة. لو الرصيد الفعلي مختلف، الجرد بيعدّله.
290	StockDetailView.swift	18	الرصيد اللي فوق هو مجموع السطور دي. أي فرق بينه وبين الجرد الفعلي بيظهر في سطر «جرد».
291	StockDetailView.swift	32	تم
292	StockDetailView.swift	42	الرصيد
293	StockDetailView.swift	44	\\(NumberText.quantity(line.qty)) \\(line.unit)
294	StockDetailView.swift	50	قيمته
295	StockDetailView.swift	52	\\(Theme.number(line.value)) جنيه
296	StockDetailView.swift	58	بالقطعة
297	StockDetailView.swift	78	\\(signed(move.qty)) \\(move.unit)
298	StocktakeView.swift	53	مفيش أصناف. سجّل مشتريات الأول.
299	StocktakeView.swift	65	مفيش حاجة في الصرف. سجّل صرف من «المخزون» الأول.
300	StocktakeView.swift	78	الجرد بيثبت الفعلي كرصيد: الفرق بيتسجل تسوية على الصنف. أي عجز في الجرد بيتسجّل بتمنه.
301	StocktakeView.swift	89	سجّل
302	StocktakeView.swift	91	إلغاء
303	StocktakeView.swift	95	جرد موجّه
304	StocktakeView.swift	108	\\(NumberText.quantity(line.qty)) \\(line.unit)
305	StocktakeView.swift	114	جرد فعلي
306	StocktakeView.swift	124	جرد
307	TrashView.swift	88	السلة فاضية.
308	TrashView.swift	97	باقي \\(item.daysLeft) يوم
309	TrashView.swift	106	استرجاع
310	TrashView.swift	111	حذف نهائي
311	TrashView.swift	122	تفريغ السلة
312	TrashView.swift	130	فرّغها
313	TrashView.swift	131	إلغاء
314	TrashView.swift	139	احذف نهائي
315	TrashView.swift	145	إلغاء
316	TrashView.swift	155	أي حاجة بتتمسح بتفضل هنا 30 يوم وبعدها بتتشال لوحدها.
317	TrashView.swift	161	السلة
318	MoreView.swift	77	المزيد
319	MoreView.swift	135	«سيستم» بيمشي على إعداد الموبايل، وبيتغيّر معاه لو الموبايل اتغيّر والتطبيق مفتوح.
320	MoreView.swift	167	باقي الشاشات متخفية في الوضع المبسّط. ترجّعها من الإعدادات ← طريقة العرض.
321	MoreView.swift	249	الكتيبة
322	MoreView.swift	272	فيه
323	MoreView.swift	402	السطور دي موجودة في المستند بس التطبيق مش قادر يقراها، فمش داخلة في أي حساب. مفيش حاجة اتشالت: التطبيق بيسيبها زي ما هي وما بيكتبش فوقها.
324	MoreView.swift	410	سطور مش مقروءة
325	MoreView.swift	414	تمام
326	AccountsView.swift	39	ضيف الضباط الأول من «الضباط».
327	AccountsView.swift	49	كروت
328	AccountsView.swift	50	جدول
329	AccountsView.swift	71	الحساب
330	AccountsView.swift	99	النثريات المستهلكة بتتقسم بالتساوي على كل الضباط. الغاز والهالك الموزّع بيتحسبوا على الوجبات، يعني على اللي أكل. وأكل الوجبة على اللي أكلها. وأساسي الميس اللي الضابط دفعه بيتحسب دفعة مقدّمة على اللي أكله: الصافي في التصفية = حسابه − اللي دفعه.
331	AccountsView.swift	103	نصيب الفرد من النثريات: \\(Theme.number(accounts.rate))
332	AccountsView.swift	104	وجبات مسجلة: \\(Theme.number(accounts.portions)) نصيب
333	AccountsView.swift	105	مدعوم: \\(Theme.number(accounts.subsTotal))
334	AccountsView.swift	139	أكل \\(Theme.number(row.own))
335	AccountsView.swift	140	نثريات \\(Theme.number(row.incidentals))
336	AccountsView.swift	141	غاز \\(Theme.number(row.gas))
337	AccountsView.swift	142	مدعوم \\(Theme.number(row.share - row.nc))
338	AccountsView.swift	143	مرحّل \\(Theme.number(row.opening))
339	AccountsView.swift	169	كشف
340	AccountsView.swift	173	دفع
341	AccountsView.swift	177	تصفية
342	AccountsView.swift	220	الضابط
343	AccountsView.swift	221	أكل
344	AccountsView.swift	222	نثريات+غاز
345	AccountsView.swift	223	مدعوم
346	AccountsView.swift	224	مرحّل
347	AccountsView.swift	225	مدفوع
348	AccountsView.swift	226	الصافي
349	AccountsView.swift	283	مفيش دفعات.
350	AccountsView.swift	294	حذف
351	AccountsView.swift	328	المبلغ
352	AccountsView.swift	338	الصافي عليه دلوقتي \\(Theme.number(row.standing)) جنيه. الدفعة بتتخصم من حسابه في سطره. وتصفية حسابه مع أساسي الميس ليها شاشتها: «تصفية» جنب اسمه.
353	AccountsView.swift	343	دفع
354	AccountsView.swift	346	إلغاء
355	AccountsView.swift	417	مفيش وجبات على حسابه.
356	AccountsView.swift	437	مشاركة الكشف PDF
357	AccountsView.swift	442	مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني.
358	AccountsView.swift	449	كشف \\(row.name)
359	AccountsView.swift	453	تم
360	MembersView.swift	118	دي شاشة الدعوات زي ما بتظهر مع كتيبة حقيقية — الدعوات بتبعت لما تسجل دخول بكتيبتك.
361	MembersView.swift	159	دعوة نائب:
362	MembersView.swift	172	انسخ
363	MembersView.swift	175	إلغاء
364	MembersView.swift	185	اختار ضابط
365	MembersView.swift	194	+ دعوة نائب مسؤول ميس
366	MembersView.swift	214	اصدر كود استرجاع
367	MembersView.swift	226	انسخ
368	MembersView.swift	264	الدعوات والأعضاء
369	MembersView.swift	275	فصل
370	MembersView.swift	279	إلغاء
371	MembersView.swift	281	إلغاء الدعوة
372	MembersView.swift	285	رجوع
373	MembersView.swift	287	إلغاء الكود
374	MembersView.swift	291	رجوع
375	MembersView.swift	319	انسخ
376	MembersView.swift	321	إلغاء
377	MembersView.swift	329	كوّد كتيبة جديدة
378	MembersView.swift	341	\\(b.members) عضو
379	MembersView.swift	345	بتشوف الأسماء والأعداد بس، مش بيانات الميس.
380	MembersView.swift	556	دعوة
381	MembersView.swift	561	انسخ الكود
382	MembersView.swift	564	إلغاء الكود
383	MembersView.swift	607	فصل
384	PeopleView.swift	55	عهدة
385	PeopleView.swift	56	بضاعة
386	PeopleView.swift	57	عجز كاش
387	PeopleView.swift	64	سدّد
388	PeopleView.swift	80	سدّد
389	PeopleView.swift	92	معاه = العهدة اللي استلمها − اللي رجّعه، والعجز الكاش داخل فيها لأنه مسجّل باسمه. بضاعة = نقص الجرد المسجل باسمه. حسابه = أكله ونثرياته ومرحّله − اللي دفعه.
390	PeopleView.swift	98	حساب الأشخاص
391	CollectionView.swift	83	املا الكل بالمتبقي
392	CollectionView.swift	103	ضيف الضباط الأول.
393	CollectionView.swift	124	كامل
394	CollectionView.swift	163	قرار التفريغ
395	CollectionView.swift	199	الفلوس استلمها مين؟
396	CollectionView.swift	230	تاريخ التحصيل
397	CollectionView.swift	268	اتسجل ✓ —
398	CollectionView.swift	278	الدفعة بتتخصم من حساب الضابط في سطره، فمفيش دفعة من غير ضابط. المبلغ اللي بتكتبه قابل للتعديل قبل الحفظ.
399	CollectionView.swift	284	التحصيل
400	CollectionView.swift	303	إجمالي المتبقي على الضباط
401	CollectionView.swift	311	جنيه
402	CollectionView.swift	481	واقف \\(Theme.number(row.standing))
403	CollectionView.swift	484	−\\(Theme.number(row.dropped))
404	CollectionView.swift	487	= \\(Theme.number(row.after))
405	CollectionView.swift	494	فرّغ الكسور واملا الخانات
406	CollectionView.swift	501	سيبها زي ما هي
407	CollectionView.swift	504	بيملا كل اللي عليه متبقي برقمه، ويسيب اللي ملهوش متبقي ويقولك مين اتساب. أي رقم كتبته بنفسك بيتبدّل باللي بيتملى — عدّله قبل ما تسجّل.
408	CollectionView.swift	508	قرار التفريغ
409	OfficersView.swift	62	مفيش ضباط لسه. ضيف الأسماء من + فوق، وبعدها الشاشات التانية هتشتغل.
410	OfficersView.swift	81	اللي على الضابط = صافي حسابه + اللي ناقص من أساسي الميس. أقل من 0.5 جنيه مسدّد.
411	OfficersView.swift	96	رجّعه للضباط
412	OfficersView.swift	99	رجوع
413	OfficersView.swift	101	هيرجع على القايمة ببياناته وحسابه زي ما كان، والفلوس اللي اتحركت في التصفية هتتشال من الخزنة. بعد قفل الشهر مفيش رجوع.
414	OfficersView.swift	105	الضباط
415	OfficersView.swift	144	\\(rows.count) ضابط
416	OfficersView.swift	149	\\(model.doc.leaves.count) إجازة
417	OfficersView.swift	186	إجازة
418	OfficersView.swift	200	المطلوب \\(Theme.number(row.required))
419	OfficersView.swift	201	دفع \\(Theme.number(row.paid))
420	OfficersView.swift	202	ناقص \\(Theme.number(row.shortfall))
421	OfficersView.swift	207	بياكل ومش دافع أساسي الميس
422	OfficersView.swift	238	افتح السجل
423	OfficersView.swift	269	رصيد متبقّي:
424	OfficersView.swift	279	رجّعه
425	OfficersView.swift	307	مفيش إجازات مسجلة.
426	OfficersView.swift	316	\\(leave.from) ← \\(leave.to)
427	OfficersView.swift	329	تسجيل الإجازة
428	OfficersView.swift	356	\\(parsed.count) اسم جاهز للإضافة
429	OfficersView.swift	362	إضافة ضباط
430	OfficersView.swift	366	إلغاء
431	OfficersView.swift	369	إضافة
432	OfficersView.swift	396	اختار
433	OfficersView.swift	408	تسجيل إجازة
434	OfficersView.swift	411	إلغاء
435	OfficersView.swift	413	حفظ
436	OfficersView.swift	456	سيبها فاضية لو كان معانا من أول الشهر. اللي دخل في نص الشهر نصيبه من النثريات والأكل المدعوم بنسبة أيامه، ووجباته من يوم ما دخل.
437	OfficersView.swift	467	ناقص \\(Theme.number(row.shortfall)) جنيه من أساسي الميس
438	OfficersView.swift	483	حذف الضابط
439	OfficersView.swift	487	حذفه
440	OfficersView.swift	491	إلغاء
441	OfficersView.swift	494	مينفعش يتمسح دلوقتي:
442	OfficersView.swift	498	•
443	OfficersView.swift	510	إلغاء
444	OfficersView.swift	512	حفظ
445	OfficerPayView.swift	39	سداد بإيصال تحويل
446	OfficerPayView.swift	47	تمام
447	OfficerPayView.swift	83	الطلب مش بيتحسب في حسابك غير لما المسؤول يأكده. تقدر تلغيه طول ما هو مستني.
448	OfficerPayView.swift	86	مستني تأكيد المسؤول: \\(Theme.number(pendingTotal)) جنيه — مش محسوب في المدفوع ولا متشال من اللي عليك لحد ما يتأكد.
449	OfficerPayView.swift	102	إلغاء
450	GoneOfficersView.swift	42	اللي على ضابط مشي:
451	GoneOfficersView.swift	45	الرقم ده هو نفسه اللي في التقفيل باسم «اللي على ضابط مشي (دين مسجّل عليه)». السطور اللي تحت هي اللي بتعمله — مفيش رقم هنا برّه الحساب.
452	GoneOfficersView.swift	54	مفيش سجل لضابط مشي برصيد.
453	GoneOfficersView.swift	65	السطور دي للقراءة بس: مش بتتعدّل ومش بتتمسح من هنا، ومفيش تصفية بتتعمل عليها.
454	GoneOfficersView.swift	70	مشيوا وعليهم رصيد
455	GoneOfficersView.swift	78	بلا اسم
456	GoneOfficersView.swift	97	مش داخل في الإجمالي: نوعه مش دين مسجّل
457	HandoversView.swift	51	المسؤول الحالي
458	HandoversView.swift	63	اختار المسلّم عشان يبان اللي في إيده.
459	HandoversView.swift	76	لازم ضابطين على الأقل.
460	HandoversView.swift	87	التاريخ
461	HandoversView.swift	144	لسه مفيش تسليمات.
462	HandoversView.swift	154	\\(record.from) ← \\(record.to)
463	HandoversView.swift	160	فرق \\(Theme.number(record.diff)) — \\(record.reason)
464	HandoversView.swift	171	التسليم
465	HandoversView.swift	183	اختار
466	HandoversView.swift	298	اختار
467	HandoversView.swift	308	من ضمن اللي في إيده عجز كاش قديم \\(Theme.number(old))
468	HandoversView.swift	339	لسه مفيش تسليمات.
469	HandoversView.swift	344	\\(record.from) ← \\(record.to)
470	HandoversView.swift	349	فرق \\(Theme.number(record.diff)) — \\(record.reason)
471	HandoversView.swift	360	تسليم ميس
472	MiscView.swift	44	غاز الأنبوبة
473	MiscView.swift	57	لسه مفيش نثريات مسجلة.
474	MiscView.swift	70	المتبقي آخر الشهر
475	MiscView.swift	80	مستهلك \\(Theme.number(row.usedValue)) جنيه
476	MiscView.swift	102	لسه مفيش ضباط في الكتيبة.
477	MiscView.swift	116	نثرياته = حصته من النثريات المستهلكة بالتساوي على كل الضباط + حصته من الهالك الموزّع، بعدد الوجبات اللي أكلها. غازه رقم لوحده: اللي وجباته سحبته من الأنبوبة، بيتحسب على اللي أكل. وسعر الوجبة اللي فوق رقم تاني بيوصف الشهر، مش حصة أحد.
478	MiscView.swift	122	النثريات
479	MiscView.swift	140	سعر الوجبة من النثريات
480	MiscView.swift	148	جنيه
481	IssuesView.swift	56	الصرف مبيتحسبش عليه فلوس ومبيدخلش في تكلفة الوجبة. الرصيد = اللي اتصرف − اللي استُخدم في وجبات مصدرها صرف.
482	IssuesView.swift	71	الصرف
483	IssuesView.swift	126	مفيش أصناف في المخزن. سجّل المشتريات الأول.
484	IssuesView.swift	217	إلغاء التعديل
485	IssuesView.swift	233	لسه مفيش صرف.
486	IssuesView.swift	247	اتصرف \\(NumberText.quantity(row.issued))
487	IssuesView.swift	248	استُخدم \\(NumberText.quantity(row.usedInMeals))
488	IssuesView.swift	249	هلك \\(NumberText.quantity(row.spoiled))
489	IssuesView.swift	250	جرد \\(NumberText.quantity(row.counted))
490	IssuesView.swift	251	الفعلي \\(NumberText.quantity(row.actual))
491	IssuesView.swift	258	عيب في البيانات: مستهلك أكتر من المصروف بـ \\(NumberText.quantity(row.overUsed))
492	IssuesView.swift	273	لسه مفيش صرف.
493	IssuesView.swift	293	\\(NumberText.quantity(issue.qty)) \\(issue.unit)
494	IssuesView.swift	304	حذف
495	TasksView.swift	52	لسه مفيش مهمات.
496	TasksView.swift	61	\\(Theme.number(task.count))
497	TasksView.swift	68	الفعلي
498	TasksView.swift	76	اعتمد الفعلي
499	TasksView.swift	91	حذف
500	TasksView.swift	119	المهمات
501	ArchiveView.swift	76	الأرشيف
502	ArchiveView.swift	238	وقت القفل ما كانش فيه ملاحظات.
503	ArchiveView.swift	259	معتمدة من
504	ArchiveView.swift	337	•
505	MonthCloseView.swift	196	\\(index + 1). \\(step.title)
506	MonthCloseView.swift	211	غاز الأنبوبة — وزّع التكلفة
507	MonthCloseView.swift	223	\\(line.name): رصيد \\(Theme.number(line.qty)) — بالسالب
508	MonthCloseView.swift	229	نثريات ما اتكتبش متبقيها (هتتحسب اتستهلكت كلها):
509	MonthCloseView.swift	239	خلّصت الجرد
510	MonthCloseView.swift	247	افتح إرسال الكشوف
511	MonthCloseView.swift	268	غاز الأنبوبة — افتحها أو سجّل إن الباقي خلص
512	MonthCloseView.swift	284	غاز الأنبوبة — وزّع التكلفة على الوجبات
513	MonthCloseView.swift	335	القفل بياخد نسخة من الشهر قبل ما يرحّله. لو فيه غلط، فتحه بيرجّع الوجبات والدفعات والعدّ والأرصدة والمرحّل زي ما كانوا بالظبط، ويمسح القفل. العملية نفسها بتتسجل في «تراجع عن آخر عملية».
514	MonthCloseView.swift	339	الشهر ده معتمد في الأرشيف. فك الاعتماد الأول وبعدها افتحه.
515	MonthCloseView.swift	348	تصحيح شهر مقفول
516	MonthCloseView.swift	383	القفل بيحفظ الشهر بأرقامه، وبيرحّل اللي ليّا كله للشهر الجديد — الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر والضباط والموردين، يعني رقم كارت «ليّا». الوجبات والدفعات بتتقفل وتتأرشف بأرقام فترتها، وما بتيجيش مع الشهر الجديد.
517	MonthCloseView.swift	389	قفل الشهر
518	ClosingView.swift	81	أساسي الميس اللي لسه واقف: اللي دفعوه وما أكلوهوش لسه. تصفية اتدفعت بتقفله هو كمان، لأن الفلوس اللي كان بيحتفظ بيها الميس خرجت وقتها.
519	ClosingView.swift	103	من اللي على الضباط \\(Theme.number(card.wasteDistributed)) هالك موزّع على الوجبات، اتحسب عليهم زي الأكل. الهالك اللي على الميس بيتخصم لوحده تحت.
520	ClosingView.swift	147	ليّا = الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر + اللي على الضباط قبل أساسي الميس اللي دفعوه، بما فيهم اللي مرحّل عليهم من الشهر اللي فات + اللي على ضابط مشي. «قبل أساسي الميس» مقصودة: اللي دفعه واقف على الناحية التانية في «أساسي الميس اللي دخل الخزنة»، فلو اتخصم هنا كمان يبقى محسوب مرتين. وده غير «متبقى على الضباط» في الرئيسية: هناك السؤال هو اللي لسه بيتحصّل بعد الدفعة المقدّمة. عليّا = اللي للموردين. الفرق بينهم فلوس الميس، وهو نفسه أساسي الميس اللي لسه واقف + الرصيد المرحّل − الهالك − الضيوف.
521	ClosingView.swift	165	لو العدّ مختلف، الفرق بيتسجل قيد باسمه (عجز جرد) — يتسجل مش يتفسر.
522	ClosingView.swift	171	التقفيل
523	MonitorView.swift	48	حاجة محتاجة انتباهك
524	MonitorView.swift	54	\\(findings.count)
525	MonitorView.swift	59	بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.
526	MonitorView.swift	128	كل حاجة مظبوطة
527	MonitorView.swift	131	بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.
528	MonitorView.swift	154	تراجع عن آخر عملية
529	MonitorView.swift	182	مفيش حاجة محتاجة انتباهك دلوقتي.
530	MonitorView.swift	215	المراقبة
531	MonitorView.swift	222	راجع تاني
532	MonitorView.swift	289	تنبيه
533	MonitorView.swift	293	تم
534	MonitorView.swift	299	تراجع
535	MonitorView.swift	306	إلغاء
536	MonitorView.swift	308	هيرجع المستند لحالته قبل آخر عملية، والرجوع نفسه بيتسجل في السجل.
537	MonitorView.swift	330	المكان: \\(f.place)
538	MonitorView.swift	384	مفيش حاجة هتتنفذ غير لما توافق. التنفيذ بيتسجل في السجل، وتقدر ترجع عنه.
539	MonitorView.swift	398	نفّذ
540	MonitorView.swift	413	إلغاء
541	LogView.swift	32	التصنيف
542	LogView.swift	37	الكل
543	LogView.swift	59	الشخص
544	LogView.swift	64	الكل
545	LogView.swift	119	السجل
546	AuditView.swift	76	آخر فحص
547	AuditView.swift	90	إعادة الفحص
548	AuditView.swift	122	مراجعة الأرقام
549	AuditView.swift	298	التجميع بالقسم بس — مفيش تجميع بالشخص ولا باليوم.
550	AuditView.swift	330	كل حاجة متطابقة. مفيش ملاحظات على البيانات.
551	AuditView.swift	342	المراجع
552	GuideView.swift	91	جولة سريعة
553	GuideView.swift	95	خمس خطوات لأول أسبوع، وكل خطوة بتفتح الشاشة اللي بتتكلم عنها. تقدر تمشيها تاني من هنا في أي وقت.
554	GuideView.swift	103	مفيش نتائج.
555	GuideView.swift	114	الدليل
556	GuideView.swift	170	مكانها:
557	SettingsView.swift	46	الوضع المبسّط
558	SettingsView.swift	72	مفيش خانة للغاز: الغاز بيتوزّع من الأنبوبة على الوجبات اللي استخدمته. ولو دفعت غاز من غير أنبوبة، سجّله من شاشة «مصروف» في المزيد.
559	SettingsView.swift	87	التنبيهات
560	SettingsView.swift	90	تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول.
561	SettingsView.swift	105	النسخة الاحتياطية
562	SettingsView.swift	108	السلة والسجل ودليل الاستخدام ومعالج القفل في «المزيد»، عشان كل حاجة ليها باب واحد.
563	SettingsView.swift	116	الخانات دي لازم تكون أرقام:
564	SettingsView.swift	131	تغيير أساسي الميس مش بيغيّر اللي دفعوه، بس بيحدد المطلوب من كل ضابط ليه رقمه الخاص.
565	SettingsView.swift	137	الإعدادات
566	SettingsView.swift	142	اكتب اللي أنا كتبته
567	SettingsView.swift	147	سيبها زي ما هي
568	SettingsView.swift	313	مشاركة النسخة
569	SettingsView.swift	332	استرجاع من النص
570	SettingsView.swift	338	استرجع
571	SettingsView.swift	339	إلغاء
572	SettingsView.swift	345	النسخة الاحتياطية
573	PrivacyView.swift	33	اللي بيتخزن
574	PrivacyView.swift	35	بيانات الكتيبة: الضباط، الوجبات، المشتريات، الصرف، النثريات، الخزنة، العهد، والتسليمات. كلها في حساب الكتيبة على السيرفر، ومحدش بيشوفها غير أعضائها.
575	PrivacyView.swift	37	صور الفواتير
576	PrivacyView.swift	39	بتتحفظ مضغوطة على مساحة الكتيبة، وبتتمسح بعد 30 يوم مع تنبيه قبلها بيوم.
577	PrivacyView.swift	41	الشات والرسايل
578	PrivacyView.swift	43	رسايل الشات بين أعضاء الكتيبة بتتخزن على السيرفر مع اسم اللي كتبها ووقتها، وأعضاء الكتيبة بس اللي بيشوفوها.
579	PrivacyView.swift	45	سؤال الأمان
580	PrivacyView.swift	47	لو ظبّطت سؤال أمان، بيتخزن السؤال، وطول الجواب، وملح عشوائي، وإيميلك وكلمة سرك مشفّرين بمفتاح بيتعمل من الجواب. الجواب نفسه مش بيتخزن، والسيرفر مش بيقدر يقرا الإيميل ولا كلمة السر. النص المشفّر ده بيتقرا من غير تسجيل دخول، واللي بيحميه إن الجواب مش مكتوب في أي مكان.
581	PrivacyView.swift	49	الجلسة على الموبايل
582	PrivacyView.swift	51	جلسة الدخول بتتحفظ في كيتشين الجهاز بس، مش في السيرفر. لو خرجت من الحساب بتتمسح، ولو مسحت التطبيق بتتمسح معاه.
583	PrivacyView.swift	53	اللي مش بنعمله
584	PrivacyView.swift	55	مفيش بيع بيانات، مفيش إعلانات، ومفيش مشاركة مع أي طرف تالت.
585	PrivacyView.swift	73	حذف حسابي
586	PrivacyView.swift	88	حذف الحساب نهائي ومفيش رجوع
587	PrivacyView.swift	103	احذف حسابي
588	PrivacyView.swift	111	إلغاء
589	PrivacyView.swift	126	تسجيل الخروج
590	PrivacyView.swift	130	الخروج بيمسح الجلسة من الجهاز. بيانات الكتيبة على السيرفر مش بتتأثر.
591	PrivacyView.swift	135	الخصوصية
592	AccountView.swift	27	الاسم
593	AccountView.swift	38	الدور
594	AccountView.swift	49	الكتيبة
595	AccountView.swift	72	سؤال الأمان
596	AccountView.swift	89	تغيير إيميل الدخول
597	AccountView.swift	109	كشف حسابي
598	AccountView.swift	120	كشف حسابي
599	AccountView.swift	140	خروج من الحساب
600	AccountView.swift	157	الخروج بيقفل الجلسة على الجهاز ده، والبيانات بتفضل على حساب الكتيبة.
601	AccountView.swift	167	نسخة البرنامج
602	AccountView.swift	186	حسابي
603	AccountView.swift	189	خروج
604	AccountView.swift	190	إلغاء
605	AccountView.swift	192	هتحتاج تسجل دخول تاني في المرة الجاية.
606	AccountView.swift	237	كلمة السر صح. اكتب الإيميل الجديد.
607	AccountView.swift	274	تغيير الإيميل
608	OpeningBalanceView.swift	117	آخر تحديث
609	OpeningBalanceView.swift	122	إجمالي الموجود في الخزنة
610	OpeningBalanceView.swift	129	في الصندوق
611	OpeningBalanceView.swift	146	نفس أرقام كارت التقفيل. الطرف التاني = أساسي الميس اللي دخل الخزنة + رصيد مرحّل + ديون الموردين − هالك وتالف − ضيوف على الميس.
612	OpeningBalanceView.swift	173	ده الكاش اللي في الصندوق بس، من غير الفلوس اللي في إيد حد.
613	OpeningBalanceView.swift	186	\\(Theme.number(row.q)) \\(row.u) × \\(Theme.number(row.uv))
614	OpeningBalanceView.swift	228	فلوس كانت مع حد قبل البرنامج: مش استلام عهدة جديد ولا حركة في الخزنة.
615	OpeningBalanceView.swift	281	اختار
616	OpeningBalanceView.swift	295	رصيد البداية
617	OpeningBalanceView.swift	304	امسح
618	OpeningBalanceView.swift	308	إلغاء
619	OpeningBalanceView.swift	317	امسح
620	OpeningBalanceView.swift	321	إلغاء
621	OpenBooksView.swift	120	فرق لسه
622	OpenBooksView.swift	146	مقفولة بعد الفتح — الأرصدة الافتتاحية بتتعدل بتسوية، مش من هنا.
623	OpenBooksView.swift	218	اختار
624	OpenBooksView.swift	228	ضيف الضباط الأول.
625	OpenBooksView.swift	239	افتح الحساب
626	OpenBooksView.swift	240	إلغاء
627	OpenBooksView.swift	248	افتح من صفر
628	OpenBooksView.swift	249	إلغاء
629	OpenBooksView.swift	256	املا شهر تجريبي (بيانات وهمية)
630	OpenBooksView.swift	265	املا شهر تجريبي
631	OpenBooksView.swift	266	إلغاء
632	OpenBooksView.swift	272	حق الميس مش رقم بتحسبه — هو الفرق بين الطرفين. لو الفرق مش صفر بيظهر هنا، ويتسجل مش يتفسر.
633	OpenBooksView.swift	278	بداية الحساب
634	GasView.swift	68	مفيش أنبوبة غاز مفتوحة. سجّل أنبوبة من المشتريات، وهي هتفتح لوحدها.
635	GasView.swift	86	افتح الأنبوبة تاني
636	GasView.swift	98	أنبوبة صرف — مجانية: مفيش مبلغ فيها، فمفيش حاجة تتحمّل على الوجبات.
637	GasView.swift	103	\\(waiting.count) وجبة متعلّم عليها استخدام الغاز وهيتشال عنها لما تقفلها.
638	GasView.swift	139	الأنبوبة خلصت — وزّع الباقي كله
639	GasView.swift	151	توزيع في الفترة المفتوحة
640	GasView.swift	153	آخر توزيع حطّ \\(Theme.number(reversible.cents / 100)) جنيه على \\(reversible.mealIds.count) وجبة. تقدر تلغيه وترجّع الباقي للأنبوبة طول ما الفترة دي مفتوحة.
641	GasView.swift	159	إلغاء التوزيع
642	GasView.swift	170	خلصت — سجّلها
643	GasView.swift	175	لسه شغالة
644	GasView.swift	188	مستنية دورها · لسه مقفولة، ومفيش وجبة اتحسب عليها
645	GasView.swift	190	فاضل فيها \\(Theme.number(c.remainingCents / 100)) جنيه، وباقيها هيفضل على الميس لحد ما تبدأها.
646	GasView.swift	200	اقفل الشغالة على الباقي وابدأ المستنية
647	GasView.swift	206	ابدأ استخدامها
648	GasView.swift	213	ابدأ استخدام الأنبوبة \\(String(c.id.suffix(4)))
649	GasView.swift	235	\\(meal.eaters.count) أكلوا
650	GasView.swift	267	غاز الأنبوبة بيتحسب على اللي أكل الوجبة بس. اللي بتكتبه هنا هو اللي فاضل في الأنبوبة، والفرق هو اللي بيتوزّع.
651	GasView.swift	274	غاز الأنبوبة
652	GasView.swift	277	وزّع
653	GasView.swift	278	إلغاء
654	GasView.swift	283	الغي
655	GasView.swift	287	إلغاء
656	ChatView.swift	42	دي رسايل مثال — الشات بيفتح لما تسجل دخول بكتيبتك.
657	ChatView.swift	51	مثال
658	ChatView.swift	149	رد على
659	ChatView.swift	175	مفيش أعضاء
660	ChatView.swift	179	@
661	ChatView.swift	188	@
662	ChatView.swift	226	الشات
663	ChatView.swift	229	تم
664	ChatView.swift	232	سجل الشكاوى
665	ChatView.swift	239	في حاجة غلط؟
666	ChatView.swift	289	شكوى
667	ChatView.swift	297	مفصول
668	ChatView.swift	306	ذكرك
669	ChatView.swift	314	رد عليك
670	ChatView.swift	359	رد
671	ChatView.swift	364	نسخ النص
672	ChatView.swift	566	الحالة
673	ChatView.swift	623	مفيش شكاوى في الحالة دي.
674	ChatView.swift	645	سجل الشكاوى
675	ChatView.swift	675	افتح الوجبة
676	ChatView.swift	689	الرد:
677	ChatView.swift	693	قرار:
678	ChatView.swift	718	القرار في الشكوى بيتكتب من مسؤول الكتيبة.
679	ChatView.swift	740	\\(value)
680	ChatView.swift	780	مفيش حد تاني في الشات لسه.
681	ChatView.swift	789	شوف مين شاف
682	ChatView.swift	803	\\(names.count)
683	ChatView.swift	832	الوجبة \\(mealID) مش في البيانات المحمّلة هنا.
684	ChatView.swift	838	حدّث البيانات
685	ChatView.swift	842	لو الوجبة في كتيبة تانية، مش هتظهر هنا: الشاشة دي بتقرا بيانات كتيبتك.
686	ChatView.swift	849	مرجع وجبة
687	ChatView.swift	853	إغلاق
688	ChatView.swift	908	اختار السطر الغلط، واكتب السبب، وبعدها ابعته للمسؤول.
689	ChatView.swift	942	الشكوى بتوصل في شات الكتيبة، والمسؤول بيرد عليها من سجل الشكاوى.
690	ChatView.swift	948	في حاجة غلط؟
691	ChatView.swift	952	إلغاء
692	RemindersView.swift	22	فكّرني بقفل الشهر
693	RemindersView.swift	28	يوم \\(day)
694	RemindersView.swift	38	الشهر بيقفل بعد آخر يوم فيه، واليوم اللي بتختاره من 1 لـ 28 عشان موجود في كل الشهور.
695	RemindersView.swift	49	فكّرني بجرد المخزن
696	RemindersView.swift	72	تنبيه من عندي
697	RemindersView.swift	84	مرة واحدة بس
698	RemindersView.swift	122	الإشعارات مقفولة للتطبيق من إعدادات الموبايل، فمفيش تنبيه هيرن.
699	RemindersView.swift	128	افتح إعدادات الموبايل
700	RemindersView.swift	137	التنبيهات دي الموبايل بيطلعها بنفسه، فبترن حتى لو التطبيق مقفول. مفيش حاجة بتيجي من السيرفر: مفيش تنبيه بيوصلك عن حركة حد تاني، ومفيش تنبيه بيوصل لضابط تاني من اللي بتعمله هنا.
701	RemindersView.swift	140	التنبيهات متسجلة على الموبايل ده بس. لو غيّرت الموبايل، سجّلها تاني من هنا.
702	RemindersView.swift	146	التنبيهات
703	DailyCloseView.swift	116	تقفيل اليوم
704	DailyCloseView.swift	124	تم
705	DailyCloseView.swift	204	تفاصيل الميزان
706	DailyCloseView.swift	209	الأصول
707	DailyCloseView.swift	219	المصادر
708	DailyCloseView.swift	268	الأصول والمصادر متساويين
709	DailyCloseView.swift	284	فرق \\(Theme.number(abs(model.balance.gap))) جنيه
710	DailyCloseView.swift	287	الفرق بين اللي في الإيد واللي المفروض يكون — بيظهر لما العهد أو الهالك مش مسجلين كاملين
711	DailyCloseView.swift	459	جنيه
712	DailyCloseView.swift	486	لسه ما اتقفلش أي يوم. اقفل يومك من الزرار اللي فوق، وكل يوم تقفله هيتسجل هنا.
713	DailyCloseView.swift	525	\\(d.net < 0 ?
714	DailyCloseView.swift	613	\\(deficitTitle) \\(Theme.number(abs(deficit))) جنيه
715	DailyCloseView.swift	616	· عدّ \\(Theme.number(countValue ?? 0)) من \\(Theme.number(model.drawerCash))
716	DailyCloseView.swift	627	وزّع بالتساوي
717	DailyCloseView.swift	632	كله على الميس
718	DailyCloseView.swift	780	عدّ الخزنة (اختياري)
719	MonthCorrectionSheet.swift	39	الشهر المقفول بيتصلح بسطر عكسي بس: بيرجّع تصحيح موجود على
720	MonthCorrectionSheet.swift	58	اختار
721	MonthCorrectionSheet.swift	79	اكتب التصحيح
722	MonthCorrectionSheet.swift	83	تصحيح شهر مقفول
723	MonthCorrectionSheet.swift	87	إلغاء
724	DebugProjectPicker.swift	38	استخدم المشروع ده
725	DebugProjectPicker.swift	53	رجّع الإنتاج
726	DebugProjectPicker.swift	73	اللوحة دي موجودة في نسخة الاختبار بس. النسخة اللي بتطلع للناس مابتشوفهاش ومابتشوفش القيم دي.
727	MonitorDestination.swift	27	مفيش شاشة بالاسم ده
728	Components.swift	404	✓
729	Components.swift	936	بيحمّل...
730	ScreenKit.swift	255	تم
731	AccountsView.swift	348	بيحفظ...
732	AccountsView.swift	348	حفظ
733	CashBookView.swift	79	من غير تاريخ
734	ChatView.swift	91	مفيش شكاوى.
735	ChatView.swift	91	مفيش رسايل لسه.
736	ChatView.swift	128	رسالة جديدة
737	ChatView.swift	128	\\(pendingNew) رسايل جديدة
738	ChatView.swift	249	إلغاء كتم 
739	ChatView.swift	249	اكتم 
740	ChatView.swift	442	رسالة
741	ChatView.swift	669	 · وجبة 
742	CollectionView.swift	209	الخزنة
743	DailyCloseView.swift	142	بتقفل يوم اليوم
744	DailyCloseView.swift	403	اقفل اليوم
745	DailyCloseView.swift	403	حدّث تقفيل اليوم
746	DailyCloseView.swift	437	المبلغ المعدود
747	DepartedView.swift	98	 — مش نقدي
748	GasView.swift	230	من غير تاريخ
749	GasView.swift	250	من غير تاريخ
750	HandoversView.swift	189	اختار
751	IssuesView.swift	130	مثال: أرز
752	IssuesView.swift	206	تسجيل الصرف
753	IssuesView.swift	206	حفظ التعديل
754	IssuesView.swift	241	فاضي
755	IssuesView.swift	284	من غير تاريخ
756	LogView.swift	70	الكل
757	MealPlanView.swift	263	 قطعة
758	MealsView.swift	663	اختار الصنف
759	MealsView.swift	968	وجبة جديدة
760	MealsView.swift	968	تعديل وجبة
761	MealsView.swift	975	بيحفظ...
762	MealsView.swift	975	سجّل
763	MealsView.swift	975	احفظ
764	MiscView.swift	46	مفيش أنبوبة
765	MonitorView.swift	89	الفترة مفتوحة من يوم
766	MonitorView.swift	89	الفترة مفتوحة من \\(days) يوم
767	MonitorView.swift	283	خطأ
768	MonitorView.swift	283	ملاحظة عادية
769	MonthCloseView.swift	251	إلغاء تخطي إرسال الكشوف
770	MonthCloseView.swift	251	هتخطى إرسال الكشوف
771	MonthCloseView.swift	355	اضغط تاني وده هيفتح \\(closed.label)
772	MonthCloseView.swift	355	افتح الشهر اللي اتقفل
773	OfficerPayView.swift	59	ارفع صورة إثبات التحويل
774	OfficerPayView.swift	59	الصورة مختارة ✓
775	OfficerView.swift	36	خروج
776	OpenBooksView.swift	168	إضافة
777	OpenBooksView.swift	185	إضافة عجز
778	OpenBooksView.swift	202	إضافة دين
779	OpenBooksView.swift	224	إضافة فلوس على ضابط
780	OpenBooksView.swift	244	افتح من صفر (مفيش أرصدة قديمة)
781	OpeningBalanceView.swift	213	إضافة بضاعة
782	OpeningBalanceView.swift	227	إضافة
783	OpeningBalanceView.swift	242	إضافة عجز
784	OpeningBalanceView.swift	270	إضافة دين مورد
785	OpeningBalanceView.swift	287	إضافة فلوس على ضابط
786	PurchasesView.swift	740	اختار الوحدة
787	PurchasesView.swift	1037	بيحفظ...
788	PurchasesView.swift	1037	سجّل
789	SettingsView.swift	307	مفيش نسخة.
790	SettingsView.swift	307	\\(json.count) حرف
791	StatementsView.swift	254	شارك الكشف
792	StatementsView.swift	254	جهّز الكشف
793	StocktakeView.swift	131	القيمة \\(Theme.number(line.value))
794	StocktakeView.swift	131	بلا فلوس
795	SuggestView.swift	123	للفرد \\(Theme.number(costEach))
796	SuggestView.swift	123	من المخزون/الصرف
797	SuggestView.swift	163	مفيش مخزون يكفي \\(head) فرد
798	SuggestView.swift	169	تكلفة \\(Theme.number(slot.cost))
799	SuggestView.swift	169	من المخزون/الصرف
800	SupplierDetailView.swift	101	سداد
801	SupplierDetailView.swift	121	رجّعه للقوايم
802	SupplierDetailView.swift	121	أرشفه — مش بتتعامل معاه
803	TasksView.swift	81	ناقص \\(Theme.number(task.diff))
804	TasksView.swift	81	زيادة \\(Theme.number(-task.diff))
805	AccountView.swift	227	كلمة السر الحالية
806	AccountView.swift	233	تأكيد كلمة السر
807	AccountView.swift	245	الإيميل الجديد
808	AccountView.swift	258	غيّر الإيميل
809	AccountsView.swift	276	آخر الدفعات
810	AccountsView.swift	415	وجباته
811	ArchiveView.swift	156	الشهور المقفولة
812	ArchivedMealsView.swift	48	الوجبات
813	AuditView.swift	103	الفحوص السبعة
814	AuditView.swift	112	الاختلافات (\\(findings.count))
815	BuyDetailView.swift	114	الفاتورة
816	CashBookView.swift	41	الرصيد الحالي (دفتر)
817	CashBookView.swift	61	مقارنة بالعدّ
818	CashBookView.swift	62	العدّ الفعلي (اختياري)
819	CashBookView.swift	74	الدفتر (\\(rows.count) حركة)
820	CashBookView.swift	143	العدّ الفعلي
821	ChatView.swift	608	الشكاوى والاعتراضات
822	ChatView.swift	778	الرسالة دي
823	ChatView.swift	831	مرجع وجبة
824	ChatView.swift	892	في حاجة غلط في إيه؟
825	ChatView.swift	915	السبب
826	ChatView.swift	924	بيتبعت...
827	ChatView.swift	924	ابعت للمسؤول
828	ClosingView.swift	56	عدّ الخزنة
829	ClosingView.swift	77	أساسي الميس المدفوع فعلاً
830	ClosingView.swift	89	ليّا
831	ClosingView.swift	112	عليّا
832	ClosingView.swift	155	سجّل عجز الجرد لو في فرق
833	CollectionView.swift	102	الضباط
834	CollectionView.swift	196	التسجيل
835	CollectionView.swift	257	تسجيل التحصيل
836	DailyCloseView.swift	200	الميزان
837	DailyCloseView.swift	323	حركة اليوم من دفتر الخزنة
838	DailyCloseView.swift	365	التقفيل
839	DailyCloseView.swift	483	أيام مقفولة
840	DebugProjectPicker.swift	17	المشروع (نسخة الاختبار)
841	DeviceCheckView.swift	22	الفحص
842	DeviceCheckView.swift	55	ابدأ الفحص
843	DeviceCheckView.swift	55	أعد الفحص
844	DeviceCheckView.swift	64	التقرير
845	GasView.swift	64	الباقي في الأنبوبة
846	GasView.swift	65	وجبات مستنية غازها
847	GasView.swift	66	وجبات اتحسب عليها غاز
848	GasView.swift	77	أنبوبة مقفولة وفيها باقي
849	GasView.swift	97	قفل أنبوبة الصرف
850	GasView.swift	107	بيقفل...
851	GasView.swift	107	الأنبوبة خلصت — اقفلها
852	GasView.swift	115	توزيع الغاز
853	GasView.swift	116	فاضل كام جنيه في الأنبوبة؟
854	GasView.swift	122	هيتوزّع على \\(plan.meals.count) وجبة
855	GasView.swift	124	يفضل في الأنبوبة
856	GasView.swift	135	بيوزّع...
857	GasView.swift	135	وزّع على الوجبات
858	GasView.swift	148	التراجع عن توزيع
859	GasView.swift	167	تذكير الأنبوبة
860	GasView.swift	185	أنبوبة مستنية دورها
861	GasView.swift	225	مستنية غاز
862	GasView.swift	245	غاز اتحسب
863	GoneOfficersView.swift	40	داخل في إجمالي الميس
864	GoneOfficersView.swift	52	السجل (\\(rows.count))
865	GuideView.swift	87	جولة سريعة
866	GuideView.swift	101	الشاشات والقواعد
867	GuideView.swift	101	نتايج البحث (\\(shown.count))
868	HandoversView.swift	67	المفروض في إيده
869	HandoversView.swift	74	تسليم جديد
870	HandoversView.swift	124	تسجيل التسليم وحفظ التقرير
871	HandoversView.swift	134	سجل التسليمات
872	HandoversView.swift	296	تسليم من شخص
873	HandoversView.swift	304	المفروض في إيده
874	HandoversView.swift	313	المستلِم
875	HandoversView.swift	315	التاريخ
876	HandoversView.swift	317	اللي اتسلّم فعلاً
877	HandoversView.swift	321	سبب الفرق
878	HandoversView.swift	321	مثال: مصروف نقدي مش مسجل
879	HandoversView.swift	324	ملاحظة
880	HandoversView.swift	327	تسجيل التسليم
881	HandoversView.swift	337	السجل
882	HomeView.swift	481	اختصارات
883	HomeView.swift	611	أرقام الفترة
884	InventoryView.swift	239	محتاج انتباه
885	InventoryView.swift	297	موجود في المخزن
886	InventoryView.swift	297	\\(inStock.count) أصناف
887	IssuesView.swift	76	تسجيل صرف
888	IssuesView.swift	231	رصيد الصرف الحالي
889	IssuesView.swift	271	سجل الصرف (\\(issues.count))
890	JoinBattalionView.swift	25	الكود
891	JoinBattalionView.swift	30	بيتحقق...
892	JoinBattalionView.swift	30	انضم للكتيبة
893	MealPlanView.swift	256	المكونات
894	MealPlanView.swift	280	الحساب
895	MealPlanView.swift	281	إجمالي التكلفة
896	MealPlanView.swift	284	مدعومة، موزعة على كل الضباط
897	MealPlanView.swift	287	نصيب كل ضابط
898	MealPlanView.swift	306	غاز الأنبوبة
899	MealPlanView.swift	310	نصيب الغاز — 
900	MealPlanView.swift	318	الآكلين
901	MealsView.swift	450	وجبات محفوظة
902	MealsView.swift	809	الوجبة
903	MealsView.swift	825	المكونات
904	MealsView.swift	883	مين أكل
905	MealsView.swift	893	الضيوف
906	MealsView.swift	914	الحساب
907	MealsView.swift	937	غاز
908	MembersView.swift	107	آخر قرار
909	MembersView.swift	124	الضباط والدعوات
910	MembersView.swift	144	المسؤولون
911	MembersView.swift	192	اسم النائب
912	MembersView.swift	208	كود استرجاع لعضو
913	MembersView.swift	302	لوحة الأدمن — الأكواد
914	MembersView.swift	327	ملاحظة للكود (مثلاً اسم الكتيبة)
915	MembersView.swift	336	الكتائب (\\(battalions.count))
916	MiscView.swift	39	غاز
917	MiscView.swift	55	أصناف النثريات
918	MiscView.swift	85	حفظ
919	MiscView.swift	96	توزيعها على الضباط
920	MonthCloseView.swift	173	الحالة
921	MonthCloseView.swift	173	كل الخطوات خلصت.
922	MonthCloseView.swift	173	لسه في خطوات ناقصة.
923	MonthCloseView.swift	174	خطوات خلصت
924	MonthCloseView.swift	174	\\(steps.filter { $0.ok }.count) من \\(steps.count)
925	MonthCloseView.swift	177	مدة الفترة
926	MonthCloseView.swift	189	خطوات القفل
927	MonthCloseView.swift	221	محتاج مراجعة
928	MonthCloseView.swift	237	الخطوات اللي بتتعلّم بإيدك
929	MonthCloseView.swift	261	غاز مش محسوب في المرحّل
930	MonthCloseView.swift	277	مش هينفع تقفل الشهر دلوقتي
931	MonthCloseView.swift	293	مش هينفع تقفل الشهر دلوقتي
932	MonthCloseView.swift	301	القفل
933	MonthCloseView.swift	333	فتح الشهر المقفول
934	MonthCloseView.swift	334	آخر شهر مقفول
935	OfficerPayView.swift	55	المبلغ
936	OfficerPayView.swift	57	ملاحظة (اختياري)
937	OfficerPayView.swift	65	بيتبعت...
938	OfficerPayView.swift	65	ابعت طلب السداد
939	OfficerView.swift	192	عجز/زيادة عدّ الخزنة
940	OfficersView.swift	305	الإجازات
941	OfficersView.swift	347	اكتب الأسماء، كل اسم في سطر (ولو عايز رقم التليفون اكتبه بعد الاسم بفاصلة)
942	OpenBooksView.swift	133	الموجود
943	OpenBooksView.swift	160	عهدة مع مين
944	OpenBooksView.swift	177	عجز على مين
945	OpenBooksView.swift	194	مدين لمين
946	OpenBooksView.swift	211	فلوس على ضباط من قبل
947	OpenBooksView.swift	237	افتح الحساب
948	OpeningBalanceView.swift	152	1. الكاش
949	OpeningBalanceView.swift	165	حفظ الكاش والغاز
950	OpeningBalanceView.swift	179	2. بضاعة في المخزن (\\(openingStock.count))
951	OpeningBalanceView.swift	220	3. فلوس في إيد ناس (\\(inHands.count))
952	OpeningBalanceView.swift	234	4. عجز موجود من قبل (\\(shortages.count))
953	OpeningBalanceView.swift	246	5. ديون للموردين من قبل (\\(supplierDebts.count))
954	OpeningBalanceView.swift	274	6. فلوس على ضباط من قبل (\\(officerDues.count))
955	PaymentRequestsView.swift	48	آخر قرار
956	PaymentRequestsView.swift	58	مستني قرارك: \\(pending.count) طلب بإجمالي \\(Theme.number(pendingTotal)) جنيه
957	PaymentRequestsView.swift	120	طلبات السداد
958	PaymentRequestsView.swift	129	آخر القرارات
959	PeopleView.swift	40	الأشخاص
960	PrivacyView.swift	63	الحساب
961	PrivacyView.swift	122	الخروج
962	PurchasesView.swift	492	صور على وشك المسح
963	PurchasesView.swift	848	الأصناف
964	PurchasesView.swift	916	الدفع
965	PurchasesView.swift	965	التصنيف
966	PurchasesView.swift	984	صورة الفاتورة
967	RecoveryCodeView.swift	27	الكود من مسؤول الكتيبة
968	RecoveryCodeView.swift	38	كلمة السر الجديدة
969	RecoveryCodeView.swift	90	غيّر كلمة السر
970	RecoveryView.swift	28	اسمك في الكتيبة
971	RecoveryView.swift	31	دوّر
972	RecoveryView.swift	47	فيه أكتر من واحد بالاسم ده
973	RecoveryView.swift	70	سؤال الأمان
974	RecoveryView.swift	94	ادخل
975	RemindersView.swift	20	قفل الشهر
976	RemindersView.swift	47	جرد المخزن
977	RemindersView.swift	70	تنبيه خاص
978	RemindersView.swift	102	بيسجّل...
979	RemindersView.swift	102	حفظ
980	RootView.swift	95	بيحاول...
981	RootView.swift	95	جرّب تاني
982	RootView.swift	309	بيحاول...
983	RootView.swift	309	جرّب تاني
984	RootView.swift	343	بنجهّز الملف...
985	RootView.swift	343	نزّل بياناتي
986	RootView.swift	353	انضم بكود
987	RootView.swift	462	بيحاول...
988	RootView.swift	462	جرّب تاني
989	SecurityQuestionView.swift	27	سؤال الأمان
990	SecurityQuestionView.swift	76	احفظ السؤال
991	SettingsView.swift	44	طريقة العرض
992	SettingsView.swift	57	البيانات الأساسية
993	SettingsView.swift	58	اسم اللي ماسك الميس
994	SettingsView.swift	60	رقم واتساب المسؤول
995	SettingsView.swift	62	أساسي الميس الافتراضي
996	SettingsView.swift	65	رصيد الخزنة الافتتاحي
997	SettingsView.swift	71	النثريات
998	SettingsView.swift	79	حفظ
999	SettingsView.swift	85	التنبيهات
1000	SettingsView.swift	100	النسخة والصيانة
1001	SettingsView.swift	101	فكّرني بالنسخة كل (أيام)
1002	SettingsView.swift	306	النسخة الحالية
1003	SettingsView.swift	322	استرجاع
1004	SpendView.swift	72	مصروف جديد
1005	SpendView.swift	73	المبلغ
1006	SpendView.swift	90	اسم اللي استلم
1007	SpendView.swift	103	سجّل المصروف
1008	SpendView.swift	111	المصاريف المسجلة
1009	StatementsView.swift	109	الضباط
1010	StockDetailView.swift	14	الحركة
1011	StocktakeView.swift	44	بحث
1012	StocktakeView.swift	44	اسم الصنف
1013	StocktakeView.swift	46	قيمة المخزون
1014	StocktakeView.swift	51	المخزون (\\(lines.count)) — قيمة \\(Theme.number(StockEngine.compute(model.doc).totalValue))
1015	StocktakeView.swift	63	الصرف (\\(issuedLines.count)) — كمية بلا فلوس، البضاعة دي مدفوعة
1016	SuggestView.swift	54	لمين ولكام يوم
1017	SuggestView.swift	55	عدد الأفراد
1018	SuggestView.swift	57	عدد الأيام
1019	SuggestView.swift	59	من تاريخ
1020	SuggestView.swift	82	الموجود عندك
1021	SuggestView.swift	102	تقدر تعمل دلوقتي
1022	SuggestView.swift	136	ناقصها حاجة واحدة بس
1023	SuggestView.swift	149	خطة \\(span) يوم لـ \\(head) فرد
1024	SuggestView.swift	187	حط الخطة في الجدول
1025	SupplierDetailView.swift	59	بضاعته
1026	SupplierDetailView.swift	73	قيد في اسمه
1027	SupplierDetailView.swift	116	اسمه وتعريفه
1028	SuppliersView.swift	289	موردين ليهم فلوس
1029	SuppliersView.swift	311	موردين مسجلين
1030	SuppliersView.swift	353	موردين دفعوا زيادة
1031	SuppliersView.swift	381	موردين متأرشفين
1032	SuppliersView.swift	407	العهد مع المسؤولين
1033	TasksView.swift	50	القايمة (\\(tasks.count))
1034	TasksView.swift	98	إضافة مهمة
1035	TasksView.swift	99	الصنف
1036	TasksView.swift	99	تلاجة، بوتجاز، حلة...
1037	TasksView.swift	101	العدد
1038	TasksView.swift	108	ملاحظة
1039	TasksView.swift	110	إضافة
1040	TourView.swift	16	الخطوات
1041	TrashView.swift	86	المحذوفات (\\(items.count))
1042	AccountView.swift	188	تخرج من الحساب؟
1043	AccountView.swift	228	كلمة السر الحالية
1044	AccountView.swift	246	الإيميل الجديد
1045	AccountView.swift	252	الإيميل الجديد تاني
1046	AccountsView.swift	48	العرض
1047	AccountsView.swift	326	دفعة على \\(row.name)
1048	AuditView.swift	294	جمّعها بالقسم
1049	BuyDetailView.swift	59	تحذف المشتريات دي؟
1050	ChatView.swift	79	الشكاوى بس
1051	ChatView.swift	195	اكتب رسالة… اكتب @ لمنشن
1052	ChatView.swift	697	ملاحظة القرار (اختياري)
1053	ChatView.swift	893	السطر الغلط
1054	ChatView.swift	916	اكتب اللي شايفه غلط...
1055	CollectionView.swift	247	تاريخ التحصيل
1056	CollectionView.swift	476	الكسور
1057	DebugProjectPicker.swift	24	عنوان المشروع (https://…supabase.co)
1058	DebugProjectPicker.swift	31	المفتاح العام (anon)
1059	DepartedView.swift	47	تصفية \\(settle.name)
1060	DepartedView.swift	62	اللي أكله (\\(meals.count))
1061	DepartedView.swift	77	اللي دفعه (\\(pays.count))
1062	DepartedView.swift	91	أساسي الميس اللي دخل الخزنة (\\(deposits.count))
1063	GasView.swift	276	تقفل الأنبوبة وتوزّع الباقي؟
1064	GasView.swift	282	تلغي التوزيع؟
1065	GuideView.swift	124	اكتب كلمة: آجل، عهدة، قفل...
1066	HandoversView.swift	104	التاريخ
1067	HandoversView.swift	297	المسلِّم
1068	HomeView.swift	128	ترجع عن: \\(s.undoLabel)
1069	IssuesView.swift	97	التاريخ
1070	IssuesView.swift	111	مشتريات (بفلوس)
1071	IssuesView.swift	119	صرف (من غير فلوس)
1072	IssuesView.swift	200	اختياري
1073	MealPlanView.swift	123	المخطط (اختياري)
1074	MealPlanView.swift	157	فيه خطة مكتوبة في اليوم ده
1075	MealsView.swift	65	تحذف الوجبة دي؟
1076	MealsView.swift	68	فيه قالب بنفس الاسم
1077	MealsView.swift	627	مشتريات (بفلوس)
1078	MealsView.swift	649	صرف (من غير فلوس)
1079	MealsView.swift	810	اسم الوجبة
1080	MealsView.swift	812	النوع
1081	MealsView.swift	816	وجبة مدعومة
1082	MealsView.swift	852	صرف — بدون سعر
1083	MealsView.swift	852	سعر الوحدة
1084	MealsView.swift	859	بالقطعة
1085	MealsView.swift	873	أو اكتب تكلفة الوجبة جاهزة
1086	MealsView.swift	894	عدد الضيوف
1087	MealsView.swift	897	الضيوف
1088	MealsView.swift	904	المضيف
1089	MealsView.swift	909	اسم الضيف (اختياري)
1090	MembersView.swift	184	النائب مربوط بضابط
1091	MembersView.swift	209	العضو
1092	MiscView.swift	73	فاضي = اتستهلك كله
1093	MonitorView.swift	254	الحل المقترح
1094	MonitorView.swift	259	مكانها
1095	MonitorView.swift	298	ترجع عن: \\(model.lastUndoLabel)
1096	MonthCloseView.swift	303	اقفل حتى لو في خطوات ناقصة
1097	MonthCloseView.swift	310	أكد إنك عايز تقفل بالخطوات الناقصة
1098	MonthCorrectionSheet.swift	38	السطر
1099	MonthCorrectionSheet.swift	42	المبلغ بالجنيه
1100	MonthCorrectionSheet.swift	45	السبب
1101	MonthCorrectionSheet.swift	47	سطر عكسي (يرجّع تصحيح قبله)
1102	MonthCorrectionSheet.swift	50	على مين
1103	MonthCorrectionSheet.swift	51	واحد مشي (متصفّى)
1104	MonthCorrectionSheet.swift	54	اسم اللي مشي
1105	MonthCorrectionSheet.swift	57	الضابط
1106	MoreView.swift	128	المظهر
1107	NewSupplierPrompt.swift	24	مورد جديد
1108	NewSupplierPrompt.swift	25	اسم المورد
1109	OfficersView.swift	69	الضباط (\\(rows.count))
1110	OfficersView.swift	95	رجّعه للضباط؟
1111	OfficersView.swift	235	مشيوا وعليهم رصيد (\\(gone.count))
1112	OfficersView.swift	258	اللي سابوا الميس (\\(all.count))
1113	OfficersView.swift	395	الضابط
1114	OfficersView.swift	401	من (2026-12-15)
1115	OfficersView.swift	402	إلى (2026-12-20)
1116	OfficersView.swift	403	ملاحظة (اختياري)
1117	OfficersView.swift	448	بياناته
1118	OfficersView.swift	449	الاسم
1119	OfficersView.swift	450	التليفون (01...)
1120	OfficersView.swift	452	داخل الميس من يوم (2026-12-15)
1121	OfficersView.swift	459	أساسي الميس
1122	OfficersView.swift	460	المطلوب منه
1123	OfficersView.swift	463	اللي دفعه
1124	OfficersView.swift	471	حسابه
1125	OfficersView.swift	485	ينفع ترجّعه من السلة في خلال 30 يوم
1126	OpenBooksView.swift	217	الضابط
1127	OpenBooksView.swift	238	افتح الحساب؟
1128	OpenBooksView.swift	247	افتح الحساب من صفر؟
1129	OpenBooksView.swift	263	الشهر التجريبي بيتملى في نفس الشهر، وممكن تمسحه بعدها
1130	OpenBooksView.swift	406	الخانة
1131	OpeningBalanceView.swift	280	الضابط
1132	OpeningBalanceView.swift	297	تشيل السطر ده؟
1133	OpeningBalanceView.swift	312	تشيل الدين ده؟
1134	PaymentRequestsView.swift	167	المبلغ
1135	PaymentRequestsView.swift	174	السبب
1136	PaymentRequestsView.swift	204	الإيصال مش موجود
1137	PeopleView.swift	61	المبلغ
1138	PurchasesView.swift	137	تحذف المشتريات دي؟
1139	PurchasesView.swift	140	الحذف ما اتنفذش
1140	PurchasesView.swift	727	الوحدة
1141	PurchasesView.swift	850	اشتريت خمسة كيلو طماطم بخمسين جنيه
1142	PurchasesView.swift	877	الصنف
1143	PurchasesView.swift	897	الكمية
1144	PurchasesView.swift	904	عدد القطع (اختياري)
1145	PurchasesView.swift	906	الإجمالي
1146	PurchasesView.swift	946	المبلغ المدفوع
1147	PurchasesView.swift	950	تُدفع من
1148	PurchasesView.swift	958	اشتريناها من / اللي دفع
1149	PurchasesView.swift	966	النوع
1150	RecoveryCodeView.swift	41	كلمة السر الجديدة
1151	RecoveryCodeView.swift	45	كلمة السر الجديدة
1152	RecoveryCodeView.swift	59	كلمة السر تاني
1153	RecoveryCodeView.swift	63	كلمة السر تاني
1154	RecoveryView.swift	29	الاسم زي ما هو في الكتيبة
1155	RecoveryView.swift	77	الجواب
1156	RecoveryView.swift	81	الجواب
1157	RemindersView.swift	26	اليوم
1158	RemindersView.swift	32	الساعة
1159	RemindersView.swift	53	اليوم
1160	RemindersView.swift	59	الساعة
1161	RemindersView.swift	76	نص التنبيه
1162	RemindersView.swift	80	الساعة
1163	SecurityQuestionView.swift	28	اكتب سؤالك بكلامك
1164	SecurityQuestionView.swift	32	الجواب
1165	SecurityQuestionView.swift	35	الجواب
1166	SecurityQuestionView.swift	49	كلمة السر الحالية
1167	SecurityQuestionView.swift	53	كلمة السر الحالية
1168	SettingsView.swift	140	فيه خانة اتغيرت من حد تاني
1169	SettleSheet.swift	33	تصفية \\(row.name)
1170	SettleSheet.swift	129	المبلغ اتحرك؟
1171	SettleSheet.swift	137	رجّعه للضباط؟
1172	SettleSheet.swift	145	إلغاء التصفية؟
1173	SpendView.swift	76	اتدفع لمين
1174	SpendView.swift	99	التاريخ
1175	SpendView.swift	184	تمسح السطر ده؟
1176	StocktakeView.swift	84	تأكيد الجرد
1177	StocktakeView.swift	116	العدّ
1178	SupplierDetailView.swift	139	اسم المورد
1179	SupplierDetailView.swift	140	الاسم الجديد
1180	SupplierDetailView.swift	146	تمسح «\\(name)»؟
1181	SuppliersView.swift	193	المبلغ
1182	SuppliersView.swift	224	تاريخ السداد
1183	TasksView.swift	69	الفعلي
1184	TasksView.swift	103	الحالة
1185	TrashView.swift	128	ده بيمسح كل حاجة في السلة نهائي
"""

    static let byKey: [String: [(String, String)]] = {
        var out: [String: [(String, String)]] = [:]
        for row in table.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = row.split(separator: "\t", maxSplits: 3, omittingEmptySubsequences: false)
            guard parts.count == 4 else { continue }
            let key = "\(parts[1]):\(parts[2])"
            out[key, default: []].append((String(parts[0]), String(parts[3])))
        }
        return out
    }()

    static func norm(_ s: String) -> String {
        s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
            .joined(separator: " ")
    }

    /// معرّف البند من (ملف، سطر، نص). لو المفتاح مش في الكتالوج بيرجع `UNMAPPED` —
    /// وساعتها الفحص `verify_1185.py` بيرصده كمعرّف غريب، مش بيعدّيه.
    static func id(file: String, line: Int, text: String) -> String {
        let key = "\(file):\(line)"
        guard let cands = byKey[key] else { return "UNMAPPED" }
        if cands.count == 1 { return cands[0].0 }
        let t = norm(text)
        if let hit = cands.first(where: { norm($0.1) == t }) { return hit.0 }
        if let hit = cands.first(where: { norm($0.1).hasPrefix(t) || t.hasPrefix(norm($0.1)) }) { return hit.0 }
        if let hit = cands.first(where: { norm($0.1).contains(t) || t.contains(norm($0.1)) }) { return hit.0 }
        return "UNMAPPED"
    }

    /// كل معرّفات المفتاح (ملف، سطر) — واحد أو أكتر. المفتاح المشترك بين بندين بيرجع الاتنين،
    /// والـskip بيستخدمها عشان مايسيبش بند من غير سطر لما النص مايفرّقش بينهم.
    static func ids(file: String, line: Int) -> [String] {
        (byKey["\(file):\(line)"] ?? []).map { $0.0 }
    }
}

/// بيطبع سطر الدليل بالمعرّف، مرة واحدة لكل معرّف.
enum Door5ItemPrinter {

    private static var seen: [String: Bool] = [:]

    static func line(file: String, line: Int, text: String, ok: Bool) {
        let id = Door5ItemCatalog.id(file: file, line: line, text: text)
        if let prev = seen[id] {
            if prev == ok {
                // بادئة REPEAT مالهاش «ITEM» جواها: verify_1185.py بيعتبر أي سطر فيه
                // ITEMS44-ITEM ومش بالصيغة الكاملة «سطر مشوّه»، والتكرار مش سطر دليل.
                print("ITEMS44-REPEAT \(id) \(ok ? "PASS" : "FAIL") \(text)")
                return
            }
            // تعارض على نفس البند: بيطلع سطر ITEM تاني عشان الفحص يشوفه، مش يتخفي.
            print("ITEMS44-ITEM \(id) \(file):\(line) \(ok ? "PASS" : "FAIL") \(text)")
            seen[id] = prev && ok
            return
        }
        seen[id] = ok
        print("ITEMS44-ITEM \(id) \(file):\(line) \(ok ? "PASS" : "FAIL") \(text)")
    }

    static func skip(file: String, line: Int, reason: String, itemText: String? = nil) {
        let picked = Door5ItemCatalog.id(file: file, line: line, text: itemText ?? reason)
        // مفتاح مشترك بين بندين (زي MonitorView.swift:283 «خطأ» و«ملاحظة عادية»): السبب مش نص
        // البند، فالبحث بيرجع UNMAPPED — وساعتها بنطبع سطر لكل بند على نفس المفتاح بدل ما البند
        // يضيع من الفحص. الصف اللي اتوقف هو نفس السطر في الكود، فالسبب واحد للاتنين.
        let targets = picked == "UNMAPPED" ? Door5ItemCatalog.ids(file: file, line: line) : [picked]
        if targets.isEmpty {
            print("ITEMS44-ITEM UNMAPPED \(file):\(line) SKIP \(reason)")
            return
        }
        for id in targets {
            if seen[id] != nil { continue }
            seen[id] = false
            print("ITEMS44-ITEM \(id) \(file):\(line) SKIP \(reason)")
        }
    }
}
