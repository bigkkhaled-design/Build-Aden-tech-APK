# تطبيق Aden tech لراوترات MikroTik (RouterOS v6 & v7)

مشروع **Flutter** جاهز للاتصال الحقيقي والمباشر براوترات MikroTik عبر بروتوكول **RouterOS Binary API** (`8728` TCP و `8729` TLS)، ومتوافق تلقائياً مع:
- **RouterOS v7** (بما في ذلك واجهات `wifi` و`wifiwave2` و`health` الجديدة).
- **RouterOS v6.43+** (تسجيل الدخول الحديث).
- **RouterOS v6 الأقدم من 6.43** (تسجيل الدخول بالتحدي `MD5 Challenge` عبر خيار Legacy v6 Login أو تلقائياً).

## 1) تفعيل API داخل راوتر MikroTik
افتح Terminal داخل WinBox وأدخل أحد الأوامر التالية (يُنصح بحصر المنفذ بشبكتك المحلية فقط للأمان):

```rsc
/ip service enable api
/ip service set api address=192.168.88.0/24
```

وللاتصال المشفر **API-SSL (TLS)** على المنفذ `8729`:
```rsc
/ip service enable api-ssl
/ip service set api-ssl address=192.168.88.0/24
```

## 2) تحويل المشروع إلى ملف APK وتثبيته على الجوال
تأكد من تثبيت Flutter SDK على الكمبيوتر ثم نفّذ الأوامر التالية داخل مجلد المشروع:

```bash
flutter create . --org com.adentech --project-name aden_tech
flutter pub get
flutter build apk --release
```

بعد اكتمال البناء ستجد ملف التثبيت في المسار:
`build/app/outputs/flutter-apk/app-release.apk`

انقله إلى جوالك الأندرويد وثبّته مباشرة، وتأكد أن الجوال متصل بنفس شبكة الراوتر (أو عبر VPN / IP عام).

## 3) الشاشات والأدوات المضمنة في Aden tech
- **Connect Screen:** حفظ الراوترات، دعم TLS (`8729`)، ودعم تسجيل الدخول القديم `v6 < 6.43`.
- **Dashboard:** قراءات CPU وRAM والتخزين وUptime والحرارة والفولتية مع تحديث تلقائي كل 4 ثوانٍ.
- **Interfaces:** عرض الواجهات وحالتها وحجم البيانات وتفعيل/تعطيل كل واجهة.
- **IP Settings:** العناوين، DHCP Leases (+ Make Static)، Routes، Pools، ARP، وServices.
- **Firewall & NAT:** Filter Rules وNAT وMangle وAddress Lists مع التفعيل والتعطيل.
- **Hotspot:** المتصلون الآن (+ Kick)، المستخدمون (+ إضافة كرت/مستخدم جديد)، وProfiles.
- **Queues & PPP:** Simple Queues (+ تفعيل/تعطيل)، PPP Secrets وPPP Active (+ Drop).
- **WiFi & Bridge:** تبديل تلقائي بين `/interface/wifi` (v7) و`/interface/wireless` (v6)، بالإضافة إلى Bridges وBridge Ports.
- **System & Tools:** أداة Ping الحقيقية، حفظ Backup، إعادة التشغيل Reboot، Log، Files، وScripts.
- **New Terminal:** إرسال أوامر RouterOS API مباشرة إلى الراوتر الحقيقي.
