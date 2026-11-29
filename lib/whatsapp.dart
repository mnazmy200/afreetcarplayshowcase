// WhatsApp contact for buying an Afreet license (no online payment on the website).
// Number 01551111711 (Egypt) -> international format 201551111711.

const String whatsappNumber = '201551111711';

const Map<String, String> whatsappMessages = {
  'en': 'Hello Afreet Team, I would like to purchase an Afreet license. Please share the available plans and payment details.',
  'ar': 'مرحبًا فريق عفريت، أريد شراء ترخيص لتطبيق Afreet. برجاء إرسال تفاصيل الخطط وطرق الدفع.',
};

/// wa.me link with the pre-filled message in the website's current language.
/// Uri.encodeComponent encodes spaces as %20 (wa.me shows "+" literally).
String whatsappUrl(String lang) {
  final msg = whatsappMessages[lang == 'ar' ? 'ar' : 'en']!;
  return 'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(msg)}';
}
