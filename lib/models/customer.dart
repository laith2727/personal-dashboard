class Customer {
  final String id;
  final String userId;
  final String name;
  final String? unternehmen;
  final String? instagramHandle;
  final String? email;
  final String? telefon;
  final String? notizen;
  final DateTime createdAt;

  Customer({
    this.id = '',
    this.userId = '',
    required this.name,
    this.unternehmen,
    this.instagramHandle,
    this.email,
    this.telefon,
    this.notizen,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        unternehmen: json['unternehmen'] as String?,
        instagramHandle: json['instagram_handle'] as String?,
        email: json['email'] as String?,
        telefon: json['telefon'] as String?,
        notizen: json['notizen'] as String?,
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
      );

  /// id, user_id und created_at werden von DB/Service gesetzt.
  Map<String, dynamic> toJson() => {
        'name': name,
        'unternehmen': unternehmen,
        'instagram_handle': instagramHandle,
        'email': email,
        'telefon': telefon,
        'notizen': notizen,
      };

  Customer copyWith({
    String? id,
    String? userId,
    String? name,
    String? unternehmen,
    String? instagramHandle,
    String? email,
    String? telefon,
    String? notizen,
    DateTime? createdAt,
  }) =>
      Customer(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        name: name ?? this.name,
        unternehmen: unternehmen ?? this.unternehmen,
        instagramHandle: instagramHandle ?? this.instagramHandle,
        email: email ?? this.email,
        telefon: telefon ?? this.telefon,
        notizen: notizen ?? this.notizen,
        createdAt: createdAt ?? this.createdAt,
      );
}
