import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FavoritesService {
  Database? _db;
  final Set<int> _favoriteStoryIds = {};
  final Set<int> _pendingSyncIds = {}; // Stories not yet synced to FreshRSS
  
  /// Initialize the database
  Future<void> init() async {
    // Initialize FFI for desktop
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    
    // Get app data directory
    final homeDir = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.';
    final appDir = path.join(homeDir, '.hndart');
    
    // Create directory if it doesn't exist
    final dir = Directory(appDir);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    
    final dbPath = path.join(appDir, 'favorites.db');
    
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE favorites (
            story_id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            url TEXT,
            author TEXT,
            points INTEGER,
            comment_count INTEGER,
            timestamp INTEGER NOT NULL,
            starred_at INTEGER NOT NULL,
            synced_to_freshrss INTEGER DEFAULT 0
          )
        ''');
      },
    );
    
    // Load favorites into memory
    await _loadFavorites();
  }
  
  /// Load all favorites from DB into memory
  Future<void> _loadFavorites() async {
    if (_db == null) return;
    
    final results = await _db!.query('favorites');
    _favoriteStoryIds.clear();
    _pendingSyncIds.clear();
    
    for (final row in results) {
      final storyId = row['story_id'] as int;
      _favoriteStoryIds.add(storyId);
      
      final synced = row['synced_to_freshrss'] as int;
      if (synced == 0) {
        _pendingSyncIds.add(storyId);
      }
    }
  }
  
  /// Check if a story is starred locally
  bool isStoryStarred(int storyId) {
    return _favoriteStoryIds.contains(storyId);
  }
  
  /// Star a story locally
  Future<void> starStory({
    required int storyId,
    required String title,
    String? url,
    String? author,
    int? points,
    int? commentCount,
    int? timestamp,
  }) async {
    if (_db == null) return;
    
    _favoriteStoryIds.add(storyId);
    _pendingSyncIds.add(storyId);
    
    await _db!.insert(
      'favorites',
      {
        'story_id': storyId,
        'title': title,
        'url': url,
        'author': author ?? '',
        'points': points ?? 0,
        'comment_count': commentCount ?? 0,
        'timestamp': timestamp ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'starred_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'synced_to_freshrss': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  /// Unstar a story locally
  Future<void> unstarStory(int storyId) async {
    if (_db == null) return;
    
    _favoriteStoryIds.remove(storyId);
    _pendingSyncIds.remove(storyId);
    
    await _db!.delete(
      'favorites',
      where: 'story_id = ?',
      whereArgs: [storyId],
    );
  }
  
  /// Mark a story as synced to FreshRSS
  Future<void> markAsSynced(int storyId) async {
    if (_db == null) return;
    
    _pendingSyncIds.remove(storyId);
    
    await _db!.update(
      'favorites',
      {'synced_to_freshrss': 1},
      where: 'story_id = ?',
      whereArgs: [storyId],
    );
  }
  
  /// Get all story IDs that need to be synced to FreshRSS
  Set<int> getPendingSyncIds() {
    return Set.from(_pendingSyncIds);
  }
  
  /// Get all favorites as list
  Future<List<Map<String, dynamic>>> getAllFavorites() async {
    if (_db == null) return [];
    
    return await _db!.query(
      'favorites',
      orderBy: 'starred_at DESC',
    );
  }
  
  /// Import a favorite from FreshRSS (mark as already synced)
  Future<void> importFromFreshRSS({
    required int storyId,
    required String title,
    String? url,
    String? author,
    int? points,
    int? commentCount,
    int? timestamp,
  }) async {
    if (_db == null) return;
    
    // Don't overwrite if already exists
    final existing = await _db!.query(
      'favorites',
      where: 'story_id = ?',
      whereArgs: [storyId],
    );
    
    if (existing.isNotEmpty) return;
    
    _favoriteStoryIds.add(storyId);
    
    await _db!.insert(
      'favorites',
      {
        'story_id': storyId,
        'title': title,
        'url': url,
        'author': author ?? '',
        'points': points ?? 0,
        'comment_count': commentCount ?? 0,
        'timestamp': timestamp ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'starred_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'synced_to_freshrss': 1, // Already synced
      },
    );
  }
  
  /// Close database
  Future<void> dispose() async {
    await _db?.close();
  }
}
