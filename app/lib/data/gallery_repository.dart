import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/gallery_entry.dart';

abstract interface class GalleryRepository {
  Future<List<GalleryEntry>> listEntries();
  Future<void> saveEntry(GalleryEntry entry);
  Future<void> deleteEntry(String id);
  Future<void> recordEvent(String event, DateTime occurredAt);
  Future<void> close();
}

class SqliteGalleryRepository implements GalleryRepository {
  SqliteGalleryRepository._(this._database);

  final Database _database;

  static Future<SqliteGalleryRepository> open() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }
    final databasePath = path.join(await getDatabasesPath(), 'visionassist.db');
    final database = await openDatabase(
      databasePath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE gallery_entries (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            kind TEXT NOT NULL CHECK (kind IN ('person', 'object')),
            photo BLOB NOT NULL,
            created_at TEXT NOT NULL,
            consent_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            started_at TEXT NOT NULL,
            ended_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE events (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            event TEXT NOT NULL,
            occurred_at TEXT NOT NULL
          )
        ''');
      },
    );
    return SqliteGalleryRepository._(database);
  }

  @override
  Future<List<GalleryEntry>> listEntries() async {
    final rows = await _database.query('gallery_entries', orderBy: 'created_at DESC');
    return rows.map(GalleryEntry.fromRow).toList(growable: false);
  }

  @override
  Future<void> saveEntry(GalleryEntry entry) async {
    if (entry.name.trim().isEmpty) {
      throw ArgumentError.value(entry.name, 'name', 'A name is required.');
    }
    if (entry.photo.isEmpty) {
      throw ArgumentError.value(entry.photo, 'photo', 'An image is required.');
    }
    if (entry.consentAt == null) {
      throw StateError('Enrollment requires recorded consent or usage permission.');
    }
    await _database.insert(
      'gallery_entries',
      entry.toRow(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> deleteEntry(String id) async {
    final deleted = await _database.delete(
      'gallery_entries',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted == 0) {
      throw StateError('Gallery entry not found: $id');
    }
  }

  @override
  Future<void> recordEvent(String event, DateTime occurredAt) async {
    await _database.insert('events', {
      'event': event,
      'occurred_at': occurredAt.toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> close() => _database.close();
}

class InMemoryGalleryRepository implements GalleryRepository {
  final Map<String, GalleryEntry> _entries = {};
  final List<({String event, DateTime occurredAt})> events = [];

  @override
  Future<List<GalleryEntry>> listEntries() async {
    final entries = _entries.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  @override
  Future<void> saveEntry(GalleryEntry entry) async {
    if (entry.consentAt == null) {
      throw StateError('Enrollment requires recorded consent or usage permission.');
    }
    _entries[entry.id] = entry;
  }

  @override
  Future<void> deleteEntry(String id) async {
    if (_entries.remove(id) == null) {
      throw StateError('Gallery entry not found: $id');
    }
  }

  @override
  Future<void> recordEvent(String event, DateTime occurredAt) async {
    events.add((event: event, occurredAt: occurredAt));
  }

  @override
  Future<void> close() async {}

  Uint8List? photoFor(String id) => _entries[id]?.photo;
}
