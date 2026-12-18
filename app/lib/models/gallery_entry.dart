import 'dart:typed_data';

enum GalleryKind {
  person,
  object;

  static GalleryKind parse(String value) => switch (value) {
        'person' => GalleryKind.person,
        'object' => GalleryKind.object,
        _ => throw FormatException('Unknown gallery kind: $value'),
      };
}

class GalleryEntry {
  const GalleryEntry({
    required this.id,
    required this.name,
    required this.kind,
    required this.photo,
    required this.createdAt,
    required this.consentAt,
  });

  final String id;
  final String name;
  final GalleryKind kind;
  final Uint8List photo;
  final DateTime createdAt;
  final DateTime? consentAt;

  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'photo': photo,
        'created_at': createdAt.toUtc().toIso8601String(),
        'consent_at': consentAt?.toUtc().toIso8601String(),
      };

  factory GalleryEntry.fromRow(Map<String, Object?> row) {
    final rawPhoto = row['photo'];
    if (rawPhoto is! Uint8List) {
      throw const FormatException('Gallery photo is not stored as a byte array.');
    }
    return GalleryEntry(
      id: row['id']! as String,
      name: row['name']! as String,
      kind: GalleryKind.parse(row['kind']! as String),
      photo: rawPhoto,
      createdAt: DateTime.parse(row['created_at']! as String),
      consentAt: row['consent_at'] == null
          ? null
          : DateTime.parse(row['consent_at']! as String),
    );
  }
}
