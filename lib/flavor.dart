/// نسخة Google Play تُبنى بـ --dart-define=PLAY=true (ملف AAB فقط).
/// فيها لا يظهر الشحن الخارجي ولا الوكلاء، وكل ما عدا ذلك مطابق.
const kPlay = bool.fromEnvironment('PLAY');
