// WhatsApp contact for buying an Afreet license (no online payment on the website).
// Every WhatsApp button on the page opens this WhatsApp business chat link.
// Note: wa.me/message links do not support a pre-filled message.

const String whatsappLink = 'https://wa.me/message/ULETUUHL4WXYI1';

/// WhatsApp chat link (same for every language).
String whatsappUrl(String lang) => whatsappLink;

/// WhatsApp chat link for buying a plan (same link; the plan cannot be pre-filled).
String whatsappPlanUrl(String lang, {required String plan, required String price}) => whatsappLink;
