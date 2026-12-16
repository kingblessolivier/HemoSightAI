// One screening record (docs/06_mobile_system_design.md, section 6; decisions D19, D25).
// No photos. Child name, home details and caregiver phone are optional and stay on the
// phone (D25); the phone number never leaves it.

abstract final class Label {
  static const anemic = 'likely_anemic';
  static const notAnemic = 'likely_not_anemic';
}

abstract final class Referral {
  static const notNeeded = 'not_needed';
  static const pending = 'pending';
  static const completed = 'completed';
  static const notDone = 'not_done';
}

/// Yes/no signs asked at screening (decision D25). Stored as the list of keys answered yes.
abstract final class Risk {
  static const palePalms = 'pale_palms';
  static const tired = 'tired';
  static const fever = 'fever';
  static const dewormed = 'dewormed';
  static const iron = 'iron';
  static const all = [palePalms, tired, fever, dewormed, iron];
}

/// Children with Hb below this are anemic (WHO, 6-59 months).
const anemiaHbCutoff = 11.0;

/// A referred child is overdue after this many days without an outcome.
const followUpDays = 14;

class Screening {
  Screening({
    required this.id,
    required this.createdAt,
    this.childCode,
    this.childName,
    this.isibo,
    this.location,
    this.caregiverPhone,
    this.healthCentre,
    this.risks = const [],
    required this.ageMonths,
    required this.sex,
    required this.village,
    required this.label,
    required this.probability,
    required this.threshold,
    required this.modelVersion,
    required this.retakes,
    required this.referralStatus,
    this.hb,
    this.outcomeAt,
  });

  final String id;
  final DateTime createdAt;
  final String? childCode;
  final String? childName;
  final String? isibo; // smaller area or landmark inside the village
  final String? location; // 'District / Sector / Cell' of the village (Rwanda location list)
  final String? caregiverPhone;
  final String? healthCentre;
  final List<String> risks;
  final int ageMonths;
  final String sex; // 'F' or 'M'
  final String village;
  final String label;
  final double probability;
  final double threshold;
  final String modelVersion;
  final int retakes;
  final String referralStatus;
  final double? hb;
  final DateTime? outcomeAt;

  bool get referred => label == Label.anemic;
  bool get pending => referralStatus == Referral.pending;
  DateTime get dueBy => createdAt.add(const Duration(days: followUpDays));
  bool overdue(DateTime now) => pending && now.isAfter(dueBy);
  bool? get confirmedAnemic => hb == null ? null : hb! < anemiaHbCutoff;

  /// Name if known, else the code, else null.
  String? get displayName => (childName?.isNotEmpty ?? false) ? childName : ((childCode?.isNotEmpty ?? false) ? childCode : null);

  String get ageGroup => ageMonths < 12 ? '6-11' : (ageMonths < 24 ? '12-23' : '24-59');

  Map<String, Object?> toMap() => {
    'id': id,
    'created_at': createdAt.millisecondsSinceEpoch,
    'child_code': childCode,
    'child_name': childName,
    'isibo': isibo,
    'location': location,
    'caregiver_phone': caregiverPhone,
    'health_centre': healthCentre,
    'risks': risks.join(','),
    'age_months': ageMonths,
    'sex': sex,
    'village': village,
    'label': label,
    'probability': probability,
    'threshold': threshold,
    'model_version': modelVersion,
    'retakes': retakes,
    'referral_status': referralStatus,
    'hb_g_dl': hb,
    'outcome_at': outcomeAt?.millisecondsSinceEpoch,
  };

  factory Screening.fromMap(Map<String, Object?> m) => Screening(
    id: m['id'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    childCode: m['child_code'] as String?,
    childName: m['child_name'] as String?,
    isibo: m['isibo'] as String?,
    location: m['location'] as String?,
    caregiverPhone: m['caregiver_phone'] as String?,
    healthCentre: m['health_centre'] as String?,
    risks: ((m['risks'] as String?) ?? '').split(',').where((e) => e.isNotEmpty).toList(),
    ageMonths: m['age_months'] as int,
    sex: m['sex'] as String,
    village: m['village'] as String,
    label: m['label'] as String,
    probability: (m['probability'] as num).toDouble(),
    threshold: (m['threshold'] as num).toDouble(),
    modelVersion: m['model_version'] as String,
    retakes: m['retakes'] as int,
    referralStatus: m['referral_status'] as String,
    hb: (m['hb_g_dl'] as num?)?.toDouble(),
    outcomeAt: m['outcome_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(m['outcome_at'] as int),
  );
}

class QualityEvent {
  QualityEvent(this.createdAt, this.problems);
  final DateTime createdAt;
  final List<String> problems;
}
