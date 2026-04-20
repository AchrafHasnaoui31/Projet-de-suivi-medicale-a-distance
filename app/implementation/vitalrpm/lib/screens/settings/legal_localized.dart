/// Long-form legal copy by app language code (en / fr / ar).
/// Replace or extend with counsel-approved text for production.
class LegalLocalized {
  LegalLocalized._();

  static String privacyPolicy(String languageCode) {
    switch (languageCode) {
      case 'ar':
        return _privacyAr;
      case 'fr':
        return _privacyFr;
      default:
        return _privacyEn;
    }
  }

  static String termsOfService(String languageCode) {
    switch (languageCode) {
      case 'ar':
        return _termsAr;
      case 'fr':
        return _termsFr;
      default:
        return _termsEn;
    }
  }

  static const _privacyEn = '''
SmartHealth supports remote monitoring between patients and healthcare professionals.

What we process
• Account details (name, email, role) you provide at registration.
• Health data you enter or sync (e.g. blood pressure, weight), and related timestamps.
• In-app messages between you and your care team when you use chat.
• Technical data required to operate the app (device type, crash logs where enabled).

Why we process it
To deliver the service, connect you with your clinician, show your history, and keep the app reliable and secure.

Who sees your data
Your linked healthcare provider can access information needed for follow-up, according to their practice policies. We do not sell your health data.

Security
We use authentication, transport encryption, and cloud infrastructure designed for confidentiality. You must protect your password and device.

Your choices
Update profile information in the app. For account deletion or data requests, contact your clinic or the support address shown in Help.

Changes
We may update this notice. Material changes will be reflected in the app. Continued use means you accept the updated notice.

Last updated: April 2026.''';

  static const _privacyFr = '''
SmartHealth facilite le suivi à distance entre patients et professionnels de santé.

Données traitées
• Informations de compte (nom, e-mail, rôle) fournies à l’inscription.
• Données de santé saisies ou synchronisées (ex. tension, poids) et horodatages.
• Messages dans l’application entre vous et votre équipe soignante.
• Données techniques nécessaires au fonctionnement (type d’appareil, journaux d’erreur si activés).

Finalités
Fournir le service, vous mettre en relation avec votre clinicien, afficher votre historique et assurer la sécurité.

Accès
Votre professionnel lié peut accéder aux informations utiles au suivi, selon les règles de son établissement. Nous ne vendons pas vos données de santé.

Sécurité
Authentification, chiffrement en transit et infrastructure cloud conformes aux usages. Vous devez protéger votre mot de passe et votre appareil.

Vos droits
Modifiez votre profil dans l’application. Pour suppression de compte ou demandes spécifiques, contactez votre structure ou l’assistance indiquée dans Aide.

Évolutions
Cette politique peut être mise à jour. L’utilisation continue vaut acceptation de la version affichée dans l’app.

Dernière mise à jour : avril 2026.''';

  static const _privacyAr = '''
تدعم SmartHealth المراقبة عن بُعد بين المرضى ومقدمي الرعاية الصحية.

البيانات التي نعالجها
• بيانات الحساب (الاسم، البريد، نوع المستخدم) عند التسجيل.
• بيانات صحية تدخلها أو تزامنها (مثل ضغط الدم، الوزن) مع التوقيت.
• رسائل داخل التطبيق بينك وبين فريق الرعاية.
• بيانات تقنية لضمان التشغيل (نوع الجهاز، سجلات الأعطال عند التفعيل).

الغرض من المعالجة
تقديم الخدمة، ربطك بطبيبك، عرض السجل، والحفاظ على الأمان.

من يرى بياناتك
يمكن لمقدم الرعاية المرتبط الاطلاع على ما يلزم للمتابعة وفق سياسات منشأته. لا نبيع بياناتك الصحية.

الأمان
نستخدم المصادقة والتشفير أثناء النقل وبنية سحابية آمنة. يجب حماية كلمة المرور والجهاز.

خياراتك
حدّث ملفك من التطبيق. لحذف الحساب أو طلبات البيانات، تواصل مع العيادة أو الدعم من قسم المساعدة.

التغييرات
قد نحدّث هذا الإشعار. الاستمرار يعني قبول النسخة المعروضة.

آخر تحديث: أبريل 2026.''';

  static const _termsEn = '''
By using SmartHealth, you agree to these terms.

The service
The app is a tool for remote monitoring and communication alongside professional care. It does not provide medical diagnosis or emergency response.

Your responsibilities
Provide accurate information, keep credentials confidential, and use the app lawfully. Patients remain under the clinical responsibility of their healthcare providers.

Acceptable use
No attempt to disrupt the service, access others’ data, or misuse chat. We may suspend accounts that violate these rules or applicable law.

Disclaimer
The app is provided “as is” to the extent permitted by law. Your clinician makes medical decisions; contact emergency services when needed.

Intellectual property
The app, branding, and content are owned by the project operators or licensors. You receive a personal, non-transferable licence to use the app.

Termination
You may stop using the app at any time. We may suspend or end access for legal, security, or operational reasons.

Governing law
Local requirements may apply depending on your region and healthcare provider. Contact your organisation for jurisdiction-specific questions.

Last updated: April 2026.''';

  static const _termsFr = '''
En utilisant SmartHealth, vous acceptez les présentes conditions.

Le service
L’application est un outil de suivi et d’échanges complémentaire au soin professionnel. Elle ne remplace pas un diagnostic ni les urgences.

Vos obligations
Fournir des informations exactes, protéger vos identifiants et utiliser l’app licitement. Le patient reste sous la responsabilité clinique de son professionnel.

Usage acceptable
Interdiction de perturber le service, d’accéder aux données d’autrui ou d’abuser du chat. Suspension possible en cas de violation ou d’exigence légale.

Avertissement
L’app est fournie dans la mesure permise par la loi. Les décisions médicales relèvent du clinicien ; composez les services d’urgence en cas de besoin.

Propriété intellectuelle
L’application et ses éléments appartiennent aux détenteurs de droits. Licence personnelle et non transférable.

Résiliation
Vous pouvez cesser l’utilisation à tout moment. Nous pouvons suspendre l’accès pour des motifs légaux, de sécurité ou opérationnels.

Droit applicable
Des règles locales peuvent s’ajouter selon votre région et votre établissement.

Dernière mise à jour : avril 2026.''';

  static const _termsAr = '''
باستخدامك SmartHealth فإنك توافق على هذه الشروط.

الخدمة
التطبيق أداة للمراقبة والتواصل مع الرعاية المهنية. لا يقدم تشخيصًا طبيًا ولا يستبدل الطوارئ.

التزاماتك
تقديم معلومات دقيقة، حماية بيانات الدخول، والاستخدام المشروع. يبقى المريض تحت المسؤولية السريرية لمقدم الرعاية.

الاستخدام المقبول
يُحظر تعطيل الخدمة أو الوصول لبيانات الآخرين أو إساءة استخدام الدردشة. قد نعلق الحساب عند المخالفة.

إخلاء مسؤولية
يُقدَّم التطبيق «كما هو» ضمن حدود القانون. القرارات الطبية للطبيب؛ اتصل بخدمات الطوارئ عند الحاجة.

الملكية الفكرية
التطبيق والعلامات محمية؛ ترخيص شخصي غير قابل للتحويل.

إنهاء الاستخدام
يمكنك التوقف في أي وقت. قد نوقف الوصول لأسباب قانونية أو أمنية أو تشغيلية.

القانون الواجب
قد تنطبق قواعد محلية حسب منطقتك ومقدم الرعاية.

آخر تحديث: أبريل 2026.''';
}
