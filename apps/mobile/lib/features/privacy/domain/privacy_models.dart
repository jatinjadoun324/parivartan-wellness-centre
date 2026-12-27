/// Approved OD-14 / provisional OD-17 policy constants.
const int deletionReviewSlaDays = 7;
const int deletionFulfillmentSlaDays = 30;
const int backupMaxRetentionDays = 90;

/// Provisional localized strings (English & Hindi target per OD-17).
/// Final Hindi legal copy requires human review before production launch.
class PrivacyCopy {
  const PrivacyCopy({
    required this.title,
    required this.ageHeading,
    required this.ageLabel,
    required this.ageNote,
    required this.deletionWarning,
  });

  final String title;
  final String ageHeading;
  final String ageLabel;
  final String ageNote;
  final String deletionWarning;

  static const PrivacyCopy en = PrivacyCopy(
    title: 'Privacy & Data',
    ageHeading: 'Age Eligibility (18+)',
    ageLabel: 'I confirm that I am 18 years of age or older.',
    ageNote:
        'No identity documents are collected for age verification in the initial release.',
    deletionWarning:
        'Submitting a deletion request immediately deactivates your account and '
        'revokes active sessions. Review completes within $deletionReviewSlaDays days; '
        'non-retained personal data is deleted or anonymized within '
        '$deletionFulfillmentSlaDays days. Minimum statutory GST/accounting records '
        'remain detached under a tombstone ID.',
  );

  static const PrivacyCopy hi = PrivacyCopy(
    title: 'गोपनीयता और डेटा',
    ageHeading: 'आयु पात्रता (18+)',
    ageLabel: 'मैं पुष्टि करता/करती हूँ कि मेरी आयु 18 वर्ष या उससे अधिक है।',
    ageNote:
        'प्रारंभिक रिलीज़ में आयु सत्यापन के लिए कोई पहचान दस्तावेज़ नहीं लिए जाते हैं।',
    deletionWarning:
        'खाता हटाने का अनुरोध करने पर आपका खाता तुरंत निष्क्रिय कर दिया जाएगा और '
        'सक्रिय सत्र समाप्त हो जाएंगे। समीक्षा $deletionReviewSlaDays दिनों में और '
        'व्यक्तिगत डेटा हटाने/अनामीकरण की प्रक्रिया $deletionFulfillmentSlaDays दिनों में पूरी होती है।',
  );

  static PrivacyCopy forLanguage(String code) => code == 'hi' ? hi : en;
}

/// Validates explicit 18+ eligibility without collecting government ID documents.
bool canActivateAccountForAge({required bool is18PlusConfirmed}) =>
    is18PlusConfirmed;
