# استخدام بيئة تشغيل دات الرسمية من جوجل
FROM dart:stable

# تحديد مكان العمل داخل السيرفر السحابي
WORKDIR /app

# نسخ ملفات الحزم وتحميلها
COPY pubspec.* ./
RUN dart pub get

# نسخ باقي ملفات "العقل الآلي"
COPY . .
RUN dart pub get --offline

# أمر التشغيل الأبدي للسيرفر
CMD ["dart", "run", "bin/smart_liquidity_server.dart"]