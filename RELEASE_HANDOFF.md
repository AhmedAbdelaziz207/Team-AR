# Team-AR — دليل تسليم الإصدار للمتاجر (للمطوّر المسؤول عن البناء والرفع)

> الهدف: بناء نسخة المتجر **مرة واحدة** عبر Shorebird، بحيث كل التحديثات اللاحقة تصل بدون إعادة رفع.
> **لا تبنِ بـ `flutter build appbundle` / `flutter build ipa` أبداً** — أي patch لا يركب إلا على بناء خرج من `shorebird release`.

## 0) قبل أي شيء
- تأكد أن صاحب المشروع عمل **push لكل التعديلات** (أكثر من 150 ملف جديد، منها ملفات `lib/core/*` ضرورية للبناء). لو `flutter analyze` أعطى `uri_does_not_exist` فالرفع ناقص.
- ما يجب أن تستلمه من صاحب المشروع (خارج GitHub عمداً):
  1. **Upload keystore** (`.jks`) وبياناته.
  2. حساب **Shorebird** (`shorebird login`) — `app_id` موجود في `shorebird.yaml`.
  3. حساب Apple Developer + صلاحية App Store Connect + مفتاح APNs في Firebase.
  4. قرار **Bundle ID / Package** (انظر القسم 4).

## 1) الأدوات المطلوبة
| الأداة | الإصدار |
|---|---|
| Shorebird CLI | آخر إصدار (يحمّل Flutter المثبّت `3.47.8` تلقائياً من `shorebird.yaml`) |
| JDK | 17 أو أحدث |
| Android SDK | `compileSdk 36`، NDK `29.0.13599879`، تراخيص مقبولة |
| Gradle / AGP / Kotlin | `8.14.3` / `8.12.3` / `2.2.20` (مضبوطة في المشروع، لا تغيّرها) |
| Mac + Xcode + CocoaPods | لبناء iOS (الحد الأدنى iOS 13) |

شغّل `shorebird doctor` وتأكد من عدم وجود أخطاء.

## 2) Android
1. أنشئ `android/key.properties` (**ملف مُتجاهَل من Git، لا ترفعه**):
   ```properties
   storePassword=<...>
   keyPassword=<...>
   keyAlias=<...>
   storeFile=../upload-keystore.jks
   ```
   وضع ملف الـ keystore في `android/` (مُتجاهَل أيضاً).
2. **ارفع رقم النسخة** في `pubspec.yaml` (`version: 1.0.2+5`) بحيث يكون `+N` **أكبر** من آخر رقم مرفوع على Play.
3. البناء:
   ```bash
   flutter pub get
   shorebird release android
   ```
   الناتج `.aab` يُرفع إلى Play Console يدوياً. البناء **يفشل عمداً** لو `key.properties` غير موجود (حماية من التوقيع بمفتاح debug).
4. للتجربة على جهاز: `shorebird release android --artifact=apk` (يحتاج نفس المفتاح).

## 3) iOS (على Mac)
1. `flutter clean && flutter pub get && cd ios && pod install --repo-update && cd ..`
2. افتح `ios/Runner.xcworkspace` → Target **Runner** → *Signing & Capabilities*: اختر Team، وفعّل **Push Notifications** (ملف `Runner.entitlements` جاهز).
3. ارفع APNs Auth Key (.p8) في Firebase Console → Cloud Messaging.
4. البناء:
   ```bash
   shorebird release ios
   ```
   **لا تضف `--obfuscate`** (غير آمن مع Flutter 3.47.8). ارفع الـ `.ipa` عبر Transporter/Xcode Organizer.
5. ملف `PrivacyInfo.xcprivacy` موجود؛ **اجعل App Privacy في App Store Connect مطابقاً له** (Email, Name, Phone, User ID, Device ID, Health, Fitness, Photos, Other User Content — مرتبطة بالمستخدم، غير مستخدمة للتتبع).

## 4) ⚠️ قرار لازم قبل الرفع: تضارب المعرّفات
الكود الحالي يحتوي معرّفات مختلفة، ولا يجوز تغييرها بدون معرفة أيها **مسجّل فعلياً في المتجر**:
| العنصر | القيمة |
|---|---|
| Android `applicationId` | `com.thecoreapps.team_ar` |
| `google-services.json` (package) | `com.zoony.team_ar` |
| iOS Release/Debug bundle id | `com.teamAr` |
| iOS Profile bundle id + `GoogleService-Info.plist` + `firebase_options.dart` | `com.zoony.teamAr` |

- **Android:** الإشعارات تعمل عبر `firebase_options.dart` (لا يُطبَّق plugin الـ google-services)، لكن لو مفتاح Firebase مقيَّد بالـ package فسيُرفض — تحقق من الإشعارات على نسخة Release.
- **iOS:** إن كان التطبيق على App Store بمعرّف `com.teamAr` فيجب تسجيل تطبيق iOS بنفس المعرّف في Firebase واستبدال `GoogleService-Info.plist` و`iosBundleId` في `firebase_options.dart`؛ وإلا لن تصل إشعارات iOS.

## 5) السيرفر (Supabase `exiovcdrkakpwpvuplzb`) — يقوم به صاحب المشروع قبل/بعد الرفع
1. شغّل ملفات `supabase/migrations/*.sql` بالترتيب (آخرها `20261223_ai_assistant_gateway.sql`).
2. الأسرار: مفاتيح Gemini/Groq/OpenRouter (انظر `scripts/sync_ai_secrets_from_engine.ps1`) و`DAILY_AI_QUOTA=10`.
3. النشر:
   ```bash
   supabase functions deploy analyze-food     --project-ref exiovcdrkakpwpvuplzb --no-verify-jwt --use-api
   supabase functions deploy coach-ai-copilot --project-ref exiovcdrkakpwpvuplzb --no-verify-jwt --use-api
   supabase functions deploy ai-gateway       --project-ref exiovcdrkakpwpvuplzb --no-verify-jwt --use-api
   ```
4. تأكد أن `ai_feature_configs.kill_switch = true` (مساعد الكابتن الذكي **مخفي** عند الإطلاق، وسيُفتح لاحقاً من السيرفر فقط).

## 6) نماذج المتاجر
- **Google Play:** Data safety (البريد، الاسم، الهاتف، الصحة/اللياقة، الصور، الرسائل، معرّف الجهاز)، تصنيف المحتوى، سياسة الخصوصية، وصف الأذونات (الكاميرا، المايكروفون للأوامر الصوتية المستقبلية، الإشعارات). حذف الحساب موجود داخل التطبيق (الملف الشخصي).
- **App Store:** نص أذونات الكاميرا/الصور/المايكروفون/التعرف على الكلام موجود بالعربية في `Info.plist`. اذكر المساعد الذكي بإيجاز في وصف التطبيق.

## 7) اختبار دخان بعد البناء (جهاز حقيقي)
1. تسجيل دخول متدرب وكابتن/أدمن.
2. حاسبة السعرات بالكاميرا تعمل (حد 10 صور/يوم).
3. الإشعارات تصل (FCM) والتذكيرات المحلية تظهر.
4. **لا يظهر أي زر/شاشة للمساعد الذكي** ولا يُطلب إذن المايكروفون.
5. في logcat/Console: رسالة Shorebird `Available on this device`.

## 8) بعد الإطلاق (لا تحتاج متجر)
- تحديث Dart فقط: `shorebird patch android --release-version=<نفس رقم الإصدار>` (وكذلك `ios`). **ممنوع** تغيير: إضافات native في `pubspec.yaml`، الأذونات، إصدار Flutter، الأيقونة/الخطوط.
- فتح المساعد الذكي = تعديل جدول `ai_feature_configs` على Supabase (انظر تعليق آخر ملف الـ migration) — بدون patch.
