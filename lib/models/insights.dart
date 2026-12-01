class InstagramInsights {
  final String userId;
  final String? instaUsername;
  final int followerCount;
  final Map<String, dynamic> reachImpressions;
  final int interactions;
  final DateTime? updatedAt;

  const InstagramInsights({
    required this.userId,
    this.instaUsername,
    this.followerCount = 0,
    this.reachImpressions = const {},
    this.interactions = 0,
    this.updatedAt,
  });

  int get reach => (reachImpressions['reach'] as num?)?.toInt() ?? 0;

  /// access_token wird bewusst nie geladen.
  factory InstagramInsights.fromJson(Map<String, dynamic> json) {
    final raw = json['reach_impressions'];
    final reachMap =
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return InstagramInsights(
      userId: json['user_id'] as String? ?? '',
      instaUsername: json['insta_username'] as String?,
      followerCount: (json['follower_count'] as num?)?.toInt() ?? 0,
      reachImpressions: reachMap,
      interactions: (reachMap['interactions'] as num?)?.toInt() ?? 0,
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Nur für den Kontext an die KI gedacht.
  Map<String, dynamic> toJson() => {
        'insta_username': instaUsername,
        'follower_count': followerCount,
        'reach': reach,
        'interactions': interactions,
      };
}
