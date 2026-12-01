import 'dart:convert';

import 'package:flutter/material.dart';

import 'shotlist.dart';

enum ProjektTyp {
  foto,
  video,
  gespraech,
  kombi;

  static ProjektTyp fromDb(String? value) => ProjektTyp.values.firstWhere(
        (e) => e.name == value,
        orElse: () => ProjektTyp.foto,
      );
}

extension ProjektTypX on ProjektTyp {
  String get db => name;

  String get label => switch (this) {
        ProjektTyp.foto => 'Foto',
        ProjektTyp.video => 'Video',
        ProjektTyp.gespraech => 'Gespräch',
        ProjektTyp.kombi => 'Kombi',
      };

  IconData get icon => switch (this) {
        ProjektTyp.foto => Icons.photo_camera,
        ProjektTyp.video => Icons.videocam,
        ProjektTyp.gespraech => Icons.mic,
        ProjektTyp.kombi => Icons.collections,
      };
}

enum ProjektStatus {
  konzept,
  shooting,
  postProduction,
  erledigt;

  static ProjektStatus fromDb(String? value) =>
      ProjektStatus.values.firstWhere(
        (e) => e.db == value,
        orElse: () => ProjektStatus.konzept,
      );
}

extension ProjektStatusX on ProjektStatus {
  String get db => switch (this) {
        ProjektStatus.konzept => 'konzept',
        ProjektStatus.shooting => 'shooting',
        ProjektStatus.postProduction => 'post_production',
        ProjektStatus.erledigt => 'erledigt',
      };

  String get label => switch (this) {
        ProjektStatus.konzept => 'Konzept',
        ProjektStatus.shooting => 'Shooting',
        ProjektStatus.postProduction => 'Post-Production',
        ProjektStatus.erledigt => 'Erledigt',
      };
}

class ChecklistItem {
  final String text;
  final bool done;
  const ChecklistItem({required this.text, this.done = false});

  factory ChecklistItem.fromJson(Map<String, dynamic> j) => ChecklistItem(
        text: j['text'] as String? ?? '',
        done: j['done'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {'text': text, 'done': done};

  ChecklistItem copyWith({String? text, bool? done}) =>
      ChecklistItem(text: text ?? this.text, done: done ?? this.done);
}

class Project {
  final String id;
  final String userId;
  final String? kundeId;
  final String titel;
  final ProjektTyp typ;
  final ProjektStatus status;
  final List<ShotlistScene> shotlist;
  final DateTime createdAt;
  final double? budget;
  final DateTime? deadline;
  final String? lieferLink;
  final String? notizen;
  final List<ChecklistItem> checkliste;

  Project({
    this.id = '',
    this.userId = '',
    this.kundeId,
    required this.titel,
    required this.typ,
    this.status = ProjektStatus.konzept,
    this.shotlist = const [],
    DateTime? createdAt,
    this.budget,
    this.deadline,
    this.lieferLink,
    this.notizen,
    this.checkliste = const [],
  }) : createdAt = createdAt ?? DateTime.now();

  factory Project.fromJson(Map<String, dynamic> json) => Project(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        kundeId: json['kunde_id'] as String?,
        titel: json['titel'] as String? ?? '',
        typ: ProjektTyp.fromDb(json['projekt_typ'] as String?),
        status: ProjektStatus.fromDb(json['status'] as String?),
        shotlist: _parseShotlist(json['shotlist_daten']),
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
        budget: (json['budget'] as num?)?.toDouble(),
        deadline: json['deadline'] == null
            ? null
            : DateTime.parse(json['deadline'] as String),
        lieferLink: json['liefer_link'] as String?,
        notizen: json['notizen'] as String?,
        checkliste: _parseChecklist(json['checkliste']),
      );

  /// id, user_id und created_at werden von DB/Service gesetzt.
  Map<String, dynamic> toJson() => {
        'kunde_id': kundeId,
        'titel': titel,
        'projekt_typ': typ.db,
        'status': status.db,
        'shotlist_daten': shotlist.map((s) => s.toJson()).toList(),
        'budget': budget,
        'deadline': deadline?.toIso8601String().substring(0, 10),
        'liefer_link': lieferLink,
        'notizen': notizen,
        'checkliste': checkliste.map((c) => c.toJson()).toList(),
      };

  Project copyWith({
    String? id,
    String? userId,
    String? kundeId,
    String? titel,
    ProjektTyp? typ,
    ProjektStatus? status,
    List<ShotlistScene>? shotlist,
    DateTime? createdAt,
    bool clearKunde = false,
    double? budget,
    DateTime? deadline,
    String? lieferLink,
    String? notizen,
    List<ChecklistItem>? checkliste,
    bool clearBudget = false,
    bool clearDeadline = false,
  }) =>
      Project(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        kundeId: clearKunde ? null : (kundeId ?? this.kundeId),
        titel: titel ?? this.titel,
        typ: typ ?? this.typ,
        status: status ?? this.status,
        shotlist: shotlist ?? this.shotlist,
        createdAt: createdAt ?? this.createdAt,
        budget: clearBudget ? null : (budget ?? this.budget),
        deadline: clearDeadline ? null : (deadline ?? this.deadline),
        lieferLink: lieferLink ?? this.lieferLink,
        notizen: notizen ?? this.notizen,
        checkliste: checkliste ?? this.checkliste,
      );
}

List<ChecklistItem> _parseChecklist(dynamic raw) {
  dynamic data = raw;
  if (data is String) {
    if (data.trim().isEmpty) return [];
    data = jsonDecode(data);
  }
  if (data is! List) return [];
  return data
      .whereType<Map>()
      .map((e) => ChecklistItem.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

/// Akzeptiert shotlist_daten als List oder als JSON-String.
List<ShotlistScene> _parseShotlist(dynamic raw) {
  dynamic data = raw;
  if (data is String) {
    if (data.trim().isEmpty) return [];
    data = jsonDecode(data);
  }
  if (data is! List) return [];
  return data
      .whereType<Map>()
      .map((e) => ShotlistScene.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}
