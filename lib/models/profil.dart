class Profil {
  final String userId;
  final String plan;
  final String? firmenname;
  final String? inhaber;
  final String? adresse;
  final String? plzOrt;
  final String? steuernummer;
  final String? ustId;
  final String? iban;
  final String? bic;
  final String? email;
  final String? telefon;
  final bool kleinunternehmer;
  final String rechnungsPrefix;

  Profil({
    this.userId = '',
    this.plan = 'free',
    this.firmenname,
    this.inhaber,
    this.adresse,
    this.plzOrt,
    this.steuernummer,
    this.ustId,
    this.iban,
    this.bic,
    this.email,
    this.telefon,
    this.kleinunternehmer = true,
    this.rechnungsPrefix = 'R',
  });

  bool get istPro => plan == 'pro';

  factory Profil.fromJson(Map<String, dynamic> json) => Profil(
        userId: json['user_id'] as String? ?? '',
        plan: json['plan'] as String? ?? 'free',
        firmenname: json['firmenname'] as String?,
        inhaber: json['inhaber'] as String?,
        adresse: json['adresse'] as String?,
        plzOrt: json['plz_ort'] as String?,
        steuernummer: json['steuernummer'] as String?,
        ustId: json['ust_id'] as String?,
        iban: json['iban'] as String?,
        bic: json['bic'] as String?,
        email: json['email'] as String?,
        telefon: json['telefon'] as String?,
        kleinunternehmer: json['kleinunternehmer'] as bool? ?? true,
        rechnungsPrefix: json['rechnungs_prefix'] as String? ?? 'R',
      );

  Map<String, dynamic> toJson() => {
        'firmenname': firmenname,
        'inhaber': inhaber,
        'adresse': adresse,
        'plz_ort': plzOrt,
        'steuernummer': steuernummer,
        'ust_id': ustId,
        'iban': iban,
        'bic': bic,
        'email': email,
        'telefon': telefon,
        'kleinunternehmer': kleinunternehmer,
        'rechnungs_prefix': rechnungsPrefix,
      };

  Profil copyWith({
    String? userId,
    String? plan,
    String? firmenname,
    String? inhaber,
    String? adresse,
    String? plzOrt,
    String? steuernummer,
    String? ustId,
    String? iban,
    String? bic,
    String? email,
    String? telefon,
    bool? kleinunternehmer,
    String? rechnungsPrefix,
  }) =>
      Profil(
        userId: userId ?? this.userId,
        plan: plan ?? this.plan,
        firmenname: firmenname ?? this.firmenname,
        inhaber: inhaber ?? this.inhaber,
        adresse: adresse ?? this.adresse,
        plzOrt: plzOrt ?? this.plzOrt,
        steuernummer: steuernummer ?? this.steuernummer,
        ustId: ustId ?? this.ustId,
        iban: iban ?? this.iban,
        bic: bic ?? this.bic,
        email: email ?? this.email,
        telefon: telefon ?? this.telefon,
        kleinunternehmer: kleinunternehmer ?? this.kleinunternehmer,
        rechnungsPrefix: rechnungsPrefix ?? this.rechnungsPrefix,
      );
}
