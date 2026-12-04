// WhatsApp contact for buying an Afreet license (no online payment on the website).
// Every WhatsApp button on the page opens this QR-code chat link.
// Note: wa.me/qr links do not support a pre-filled message.

const String whatsappLink = 'https://wa.me/qr/ZQ567PTKBIMMJ1?s=v';

/// WhatsApp chat link (same for every language).
String whatsappUrl(String lang) => whatsappLink;

/// WhatsApp chat link for buying a plan (same link; the plan cannot be pre-filled).
String whatsappPlanUrl(String lang, {required String plan, required String price}) => whatsappLink;
