import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionassist/data/gallery_repository.dart';
import 'package:visionassist/models/gallery_entry.dart';

void main() {
  test('person enrollment requires consent and stays in the local repository', () async {
    final repository = InMemoryGalleryRepository();
    final entry = GalleryEntry(
      id: 'person-1',
      name: 'Test Person',
      kind: GalleryKind.person,
      photo: Uint8List.fromList([1, 2, 3]),
      createdAt: DateTime.utc(2026),
      consentAt: null,
    );

    await expectLater(repository.saveEntry(entry), throwsStateError);
    await repository.saveEntry(
      GalleryEntry(
        id: entry.id,
        name: entry.name,
        kind: entry.kind,
        photo: entry.photo,
        createdAt: entry.createdAt,
        consentAt: DateTime.utc(2026),
      ),
    );
    expect((await repository.listEntries()).single.name, 'Test Person');

    await repository.deleteEntry(entry.id);
    expect(await repository.listEntries(), isEmpty);
  });
}
