# Digital Control — Project #5
# Team Execution & Defense Guide (دليل التنفيذ والمناقشة للـ Team)

**Project:** Sampler Location & Inter-Sample Behavior Simulator  
**Course Deliverable:** Project #5 (Section 2: Sampling Time & Discrete Block Diagrams)

---

## 1. أعضاء الفريق وتوزيع الأدوار (Team Ownership Matrix)

| # | الاسم | الرقم الجامعي | الدور الهندسي | الملفات المسؤولة عنها | معيار القبول (Definition of Done) |
|---|---|---|---|---|---|
| 1 | **مصطفى السيد الحسانين المعلم** | `403066` | Project Lead, Architecture & Interactive App UI | `main_runner.m`, `app/SamplerSimulatorApp.m`, repo management | تشغيل الواجهة التفاعلية بـ Live Sliders لـ $K$ و $T$ بدون أي أخطاء وتبديل الحالات قدام الدكتور بسلاسة. |
| 2 | **عبدالله حسن محمد سلامة** | `403030` | Math & Z-Transform Modeling Lead | `config/default_plants.m`, `core/get_discrete_models.m`, Section 2 in Technical Report | اشتقاق الـ 5 معادلات باليد وإثبات تطابق Long Division لأول 5 عينات مع الكود بدقة `< 1e-10`. |
| 3 | **اسلام مجدي حسني فتوح خورشيد** | `403009` | Hybrid Simulation & Simulink Validation Lead | `core/simulate_hybrid_loop.m`, `simulink_validation/build_and_verify_simulink.m`, `tests/run_verification_tests.m` | عمل المحرك الهجين بـ `expm()` وتشغيل ملف Simulink ومطابقة خرج Simulink مع الكود لكل الـ 5 دوائر. |
| 4 | **يوسف حسين مرسي خطاب** | `—` | Inter-Sample Oscillations & Stability Lead | `core/simulate_hidden_oscillations.m`, `core/compute_metrics.m`, `core/compute_stability_limits.m` | إثبات حالتي الخداع البصري (Aliasing + Deadbeat Ringing + 2-Step Fix) وحساب $T_{\max}$ و $K_{\max}$ لكل Configuration. |
| 5 | **عبد الله خالد مسلم محمد على** | `403031` | Scientific Visualization & Technical Report Lead | `plotting/*.m`, `docs/TECHNICAL_REPORT.md`, `README.md` | مراجعة الرسومات الستة وتنسيق التقرير النهائي وتجهيز الـ Demo Slides للمناقشة. |

> **ملاحظة:** يوسف حسين مرسي خطاب — لم يتم تزويد الرقم الجامعي عند إعداد المستند، يُرجى إضافته قبل التسليم النهائي.

---

## 2. خطوات التشغيل في MATLAB (Step-by-Step Quick Start)

1. افتح MATLAB وانتقل إلى مجلد المشروع (Current Folder).
2. شغّل الاختبارات الرياضية الآلية أولاً للتأكد من صحة كل المعادلات:
   ```matlab
   run('tests/run_verification_tests.m')
   ```
3. شغّل الـ Runner الرئيسي لاستخراج الجداول والرسومات كاملةً:
   ```matlab
   main_runner
   ```
4. شغّل الواجهة التفاعلية (MATLAB App) للعرض الحي أمام الدكتور:
   ```matlab
   app = SamplerSimulatorApp();
   ```
5. (اختياري — إذا كان Simulink مُثبّتاً) لبناء وتشغيل `five_configs_verify.slx` والتحقق المتقاطع مع الكود:
   ```matlab
   build_and_verify_simulink()
   ```
6. (اختياري — للتحقق المستقل خارج MATLAB عبر Python/SciPy):
   ```bash
   uv run --with numpy --with scipy --with matplotlib python3 verification/verify_all_math.py
   ```

---

## 3. قائمة التحقق قبل المناقشة (Pre-Defense Checklist)

- [ ] التأكد من تشغيل `main_runner` على جهاز العرض قبل الدخول للدكتور (يفضّل فتح `SamplerSimulatorApp()` وتجهيز Tab 1).
- [ ] حفظ نسخة PDF من `docs/TECHNICAL_REPORT.md` على فلاشة أو Laptop احتياطي.
- [ ] إضافة الرقم الجامعي الخاص بـ **يوسف حسين مرسي خطاب** في `README.md` و `docs/TECHNICAL_REPORT.md`.
- [ ] تشغيل `build_and_verify_simulink()` على جهاز به Simulink لالتقاط Screenshot لملف `five_configs_verify.slx` وإضافته لعرض المناقشة.
- [ ] أن يكون كل عضو جاهزاً لشرح جزئيته (وخاصة معادلات الـ Configurations 3 و 4 وحالة الـ Deadbeat Ringing).

---

## 4. سيناريو العرض الحي أمام الدكتور (3-Minute Live Demo Script)

1. **Tab 1 (`5-Config Overlay`) — عند $K = 1.0, T = 0.5\text{ s}$:**
   - وضّح للدكتور إننا اخترنا $H(s) = \frac{2}{s+2}$ (Sensor ديناميكي، ليس Unity!) و Type-1 Plant $G_p(s) = \frac{K}{s(s+1)}$.
   - عند النقطة الاسمية ($K = 1.0, T = 0.5\text{ s}$) جميع الـ 5 Configurations **مستقرة**.
   - حوّل الـ Dropdown من **Step** إلى **Ramp** عشان الدكتور يشوف فرق الـ Tracking Error وازاي **Config 3** أقل خطأ.
2. **اسحب الـ Slider بتاع `T` تدريجياً لفوق (مثلاً من `0.5 s` إلى `0.72 s` ثم `1.0 s` ثم `1.8 s`):**
   - خلّي الدكتور يلاحظ الـ **Live Stability Badges** على الشمال!
   - عند `T > 0.685 s`: **Config 2 (Dual)** بتقلب **UNSTABLE** أولاً!
   - عند `T > 0.756 s` (مثلاً `T = 1.0 s`): **Config 5 (Cascaded)** بتقلب **UNSTABLE** كمان بينما **C1/C3/C4** لسه مستقرة!
   - بعد `T > 1.703 s`: الجميع بيقلب **UNSTABLE**!
3. **Tab 2 (`The Illusion Plot`):**
   - اعرض **Mode 1: Stroboscopic Aliasing** — قارن الشمال ("What the Computer Sees") باليمين ("What the Plant Actually Does")، ونوّه إن العينات هادية بينما الخرج الحقيقي بيقفز بعنف بين العينات!
   - بدّل الـ Dropdown إلى **Mode 2: Deadbeat Ringing** — ورّي الدكتور إن `y[k] = 1` بالظبط لكل $k \ge 1$ بينما $u[k]$ بيتأرجح بعنف، وإن **2-Step Ripple-Free Fix** بيقضي على الـ Ripple تماماً بعد $2T$.
4. **Tab 3 (`Z-Plane & Stability`) و Tab 4 (`Metrics & Analytical Proof`):**
   - اعرض جدول تطابق أول 5 عينات بين **Analytical Long Division** و **Hybrid `expm()` Solver** (الخطأ $< 10^{-10}$!).

---

## 5. أصعب 6 أسئلة متوقعة من الدكتور وإجاباتها النموذجية (Viva Q&A)

### س1: ليه ما استخدمتوش `H(s) = 1` (Unity Feedback)؟
**الإجابة:** لو $H(s) = 1$، هيبقى $G_h H(z) = G_h(z)$ و $H_h(z) = 1$، فهيتطابق **Config 1** مع **Config 2** رياضياً بالكامل، وتختفي الفكرة الأساسية للمشروع! استخدام Sensor ديناميكي $H(s) = \frac{2}{s+2}$ بيضمن إن $G_h H(z) \neq G_h(z) H_h(z)$ ويحافظ في نفس الوقت على $H(0) = 1$ لمقارنة عادلة للـ Steady-State Error.

### س2: ليه `feedback(c2d(G,T), c2d(H,T))` في MATLAB غلط لحساب Config 1؟
**الإجابة:** لأن `c2d(G,T)` و `c2d(H,T)` بتفترض وجود Sampler مستقل قبل كل بلوك، فالناتج بيكون $G_h(z) H_h(z)$ (وهو Config 2 وليس Config 1). الصح لـ Config 1 إننا نضرب `G*H` في الـ s-domain الأول وبعدين نعمل `c2d(G*H, T, 'zoh')` عشان نجيب $G_h H(z)$ لأن $\mathcal{Z}\{G(s)H(s)\} \neq G(z)H(z)$.

### س3: إزاي رسمتوا Config 3 و Config 4 وهما أصلاً ملهمش Transfer Function $Y(z)/R(z)$؟
**الإجابة:** في **Config 3** و **Config 4**، الإشارة المستمرة $R(s)$ بتدخل على بلوك مستمر قبل أول Sampler، فبتظهر جوه التحويل $RG_p(z)$ أو $RG_1(z)$ ومش بنقدر نعزل $R(z)$ كعامل مشترك. عشان نحاكيهم بدقة للـ Continuous Time كله، بنينا محرك State-Space هجين بـ Matrix Exponential (`expm(M*dt)`) بيحدّث قيم الـ ZOH فقط عند $t = kT$ ويحل المعادلات التفاضلية المستمرة بدقة Machine Precision بين العينات.

### س4: إزاي Config 1 و Config 3 عندهم نفس العينات بالظبط في الـ Unit Step رغم إن Config 3 ملهاش $Y(z)/R(z)$؟
**الإجابة:** في الـ Unit Step، $R(z) = \frac{z}{z-1}$ و $RG_p(z) = \frac{z}{z-1} G_h(z)$، وكمان $G_p H_h(z) = G_h H(z)$ لنفس الـ ZOH، فبسط ومقام $Y_3(z)$ بيتساووا تماماً مع $Y_1(z)$ عند نقاط العينات $t = kT$ فقط! لكن **بين العينات** المسار الأمامي في Config 3 مستمر (Continuous) وفي Config 1 متدرج (ZOH Staircase)، فبتتباعد القيمتين $y_1(t) \neq y_3(t)$ بوضوح، وفي حالة الـ **Unit Ramp** بيختلفوا حتى عند لحظات العينات $t = kT$.

### س5: ليه الـ 1-Step Deadbeat بيعمل Ripple رغم إن $y[k] = 1$ بالظبط من أول عينة؟
**الإجابة:** لأننا في التصميم لغينا الـ Sampling Zero بتاع الـ ZOH (اللي عند $z_0 = -0.718$ سالب على المحور الحقيقي) فبقى Controller Pole عند $z = -0.718$! القطب السالب ده بيخلي إشارة التحكم $u[k]$ تقلب إشارتها كل عينة (Alternating Sign Ringing)، فالنبات المستمر بيرجع ينزل ويطلع بين العينات عشان يمر بالنقطة $1.0$ عند $t = kT$. الحل هو **2-Step Ripple-Free Deadbeat** اللي بيسيب الـ Sampling Zero بدون إلغاء، فبتستقر $u[k] = 0$ و $y(t) \equiv 1$ للأبد بعد $2T$.

### س6: إيه الفرق العملي بين `impulse(Y_z)` و `filter(num, den, [1 0 0 ...])`؟
**الإجابة:** في MATLAB، الدالة `impulse(Y_z)` للأنظمة المتقطعة بتقسم الخرج على زمن العينات `T` (لإنها بتحسب وحدة المساحة $\delta(t)$ مش الـ Kronecker delta $\delta[k]$)، وده بيطلّع قيم مضروبة في $1/T$ غلط لو ما انتبهتش! استخدام `filter(num, den, [1, zeros(1, N-1)])` بيحسب متسلسلة الـ Power Series (Long Division) الحقيقية مباشرةً بدون أي Scaling Error.
