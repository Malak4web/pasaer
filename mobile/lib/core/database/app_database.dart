import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/content_models.dart';

/// قاعدة بيانات SQLite المحلية (Offline-First) لتطبيق بصائر:
/// - كاش المصحف بـ 8 روايات
/// - دفتر طالب العلم (مع تتبع حالة المزامنة السحابية)
/// - المحفوظات والمفضلة
/// - علامات المصحف
/// - الصوتيات المحمّلة للاستماع بدون إنترنت
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  final Map<String, String> _webQuranCache = {};
  final Map<String, StudyNoteModel> _webNotes = {};
  final Map<String, ContentItem> _webSaved = {};
  final Map<String, Map<String, dynamic>> _webBookmarks = {};

  Future<Database> get db async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    final path = p.join(root, 'basaer_offline_v1.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE quran_cache (
            riwayah_id TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE study_notes (
            client_id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            source_type TEXT,
            source_ref TEXT,
            updated_at_ms INTEGER NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE saved_items (
            item_key TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            payload TEXT NOT NULL,
            saved_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE quran_bookmarks (
            ayah_key TEXT PRIMARY KEY,
            surah INTEGER NOT NULL,
            surah_name TEXT NOT NULL,
            ayah INTEGER NOT NULL,
            text TEXT NOT NULL,
            saved_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE downloaded_audios (
            audio_id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            local_path TEXT NOT NULL,
            duration INTEGER,
            downloaded_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  // ---- Quran Cache ----
  Future<String?> getCachedRiwayah(String riwayahId) async {
    if (kIsWeb) return _webQuranCache[riwayahId];
    final d = await db;
    final rows = await d.query(
      'quran_cache',
      where: 'riwayah_id = ?',
      whereArgs: [riwayahId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['payload'] as String?;
  }

  Future<void> saveRiwayahCache(String riwayahId, String payload) async {
    if (kIsWeb) {
      _webQuranCache[riwayahId] = payload;
      return;
    }
    final d = await db;
    await d.insert(
      'quran_cache',
      {
        'riwayah_id': riwayahId,
        'payload': payload,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Study Notes ----
  Future<List<StudyNoteModel>> getAllNotes() async {
    if (kIsWeb) {
      final list = _webNotes.values.toList()
        ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
      return list;
    }
    final d = await db;
    final rows = await d.query('study_notes', orderBy: 'updated_at_ms DESC');
    return rows
        .map(
          (r) => StudyNoteModel(
            clientId: r['client_id'] as String,
            title: r['title'] as String,
            body: r['body'] as String,
            sourceType: r['source_type'] as String?,
            sourceRef: r['source_ref'] as String?,
            updatedAtMs: r['updated_at_ms'] as int,
            synced: (r['synced'] as int? ?? 0) == 1,
          ),
        )
        .toList();
  }

  Future<void> upsertNote(StudyNoteModel note) async {
    if (kIsWeb) {
      _webNotes[note.clientId] = note;
      return;
    }
    final d = await db;
    await d.insert(
      'study_notes',
      note.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteNote(String clientId) async {
    if (kIsWeb) {
      _webNotes.remove(clientId);
      return;
    }
    final d = await db;
    await d.delete('study_notes', where: 'client_id = ?', whereArgs: [clientId]);
  }

  // ---- Saved Items ----
  Future<List<ContentItem>> getSavedItems() async {
    if (kIsWeb) return _webSaved.values.toList();
    final d = await db;
    final rows = await d.query('saved_items', orderBy: 'saved_at DESC');
    return rows.map((r) {
      final map = jsonDecode(r['payload'] as String) as Map<String, dynamic>;
      return ContentItem.fromJson(map);
    }).toList();
  }

  Future<bool> isSaved(String key) async {
    if (kIsWeb) return _webSaved.containsKey(key);
    final d = await db;
    final rows = await d.query(
      'saved_items',
      columns: ['item_key'],
      where: 'item_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<bool> toggleSaved(ContentItem item) async {
    if (kIsWeb) {
      if (_webSaved.containsKey(item.key)) {
        _webSaved.remove(item.key);
        return false;
      }
      _webSaved[item.key] = item;
      return true;
    }
    final d = await db;
    final exists = await isSaved(item.key);
    if (exists) {
      await d.delete('saved_items', where: 'item_key = ?', whereArgs: [item.key]);
      return false;
    } else {
      await d.insert(
        'saved_items',
        {
          'item_key': item.key,
          'type': item.type,
          'payload': jsonEncode(item.toSavedMap()),
          'saved_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return true;
    }
  }

  // ---- Quran Bookmarks ----
  Future<List<Map<String, dynamic>>> getQuranBookmarks() async {
    if (kIsWeb) return _webBookmarks.values.toList();
    final d = await db;
    return d.query('quran_bookmarks', orderBy: 'saved_at DESC');
  }

  Future<bool> toggleQuranBookmark({
    required int surah,
    required String surahName,
    required int ayah,
    required String text,
  }) async {
    final key = '$surah:$ayah';
    if (kIsWeb) {
      if (_webBookmarks.containsKey(key)) {
        _webBookmarks.remove(key);
        return false;
      }
      _webBookmarks[key] = {
        'ayah_key': key,
        'surah': surah,
        'surah_name': surahName,
        'ayah': ayah,
        'text': text.length > 160 ? text.substring(0, 160) : text,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      };
      return true;
    }
    final d = await db;
    final rows = await d.query(
      'quran_bookmarks',
      where: 'ayah_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      await d.delete('quran_bookmarks', where: 'ayah_key = ?', whereArgs: [key]);
      return false;
    }
    await d.insert(
      'quran_bookmarks',
      {
        'ayah_key': key,
        'surah': surah,
        'surah_name': surahName,
        'ayah': ayah,
        'text': text.length > 160 ? text.substring(0, 160) : text,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  // ---- Downloaded Audios ----
  Future<String?> getDownloadedAudioPath(int audioId) async {
    if (kIsWeb) return null;
    final d = await db;
    final rows = await d.query(
      'downloaded_audios',
      where: 'audio_id = ?',
      whereArgs: [audioId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['local_path'] as String?;
  }

  Future<void> saveDownloadedAudio({
    required int audioId,
    required String title,
    required String localPath,
    int? duration,
  }) async {
    final d = await db;
    await d.insert(
      'downloaded_audios',
      {
        'audio_id': audioId,
        'title': title,
        'local_path': localPath,
        'duration': duration,
        'downloaded_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getAllDownloadedAudios() async {
    if (kIsWeb) return const [];
    final d = await db;
    return d.query('downloaded_audios', orderBy: 'downloaded_at DESC');
  }
}
