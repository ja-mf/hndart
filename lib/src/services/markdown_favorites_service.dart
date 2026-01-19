import 'dart:io';
import 'package:path/path.dart' as path;

/// Internal class to represent a favorite loaded from Markdown
class MarkdownFavorite {
  final int storyId;
  final String title;
  final String? url;
  final String author;
  final int points;
  final int commentCount;
  final int timestamp;
  final int starredAt;
  final bool syncedToFreshrss;
  final File file;

  MarkdownFavorite({
    required this.storyId,
    required this.title,
    this.url,
    required this.author,
    required this.points,
    required this.commentCount,
    required this.timestamp,
    required this.starredAt,
    required this.syncedToFreshrss,
    required this.file,
  });

  Map<String, dynamic> toMap() {
    return {
      'story_id': storyId,
      'title': title,
      'url': url,
      'author': author,
      'points': points,
      'comment_count': commentCount,
      'timestamp': timestamp,
      'starred_at': starredAt,
      'synced_to_freshrss': syncedToFreshrss ? 1 : 0,
    };
  }
}

/// Markdown-based favorites service
/// Stores each favorite as a .md file in ~/Dropbox/notes/hackernews/
/// Syncs via Dropbox, no git required
class MarkdownFavoritesService {
  late final Directory _baseDir;
  final Map<int, MarkdownFavorite> _indexById = {};

  /// Initialize the service
  Future<void> init() async {
    // Get base directory path
    final homeDir =
        Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        '.';
    final dirPath = path.join(homeDir, 'Dropbox', 'notes', 'hackernews');

    _baseDir = Directory(dirPath);

    // Create directory if it doesn't exist
    if (!_baseDir.existsSync()) {
      _baseDir.createSync(recursive: true);
      print('Created favorites directory: $dirPath');
    }

    // Scan directory and build index
    await _buildIndex();
    print('Loaded ${_indexById.length} favorites from $dirPath');
  }

  /// Scan directory and build in-memory index
  Future<void> _buildIndex() async {
    _indexById.clear();

    if (!_baseDir.existsSync()) return;

    final files = _baseDir.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.md'),
    );

    for (final file in files) {
      try {
        final favorite = await _parseFavoriteFile(file);
        if (favorite != null) {
          _indexById[favorite.storyId] = favorite;
        }
      } catch (e) {
        print('Error parsing ${file.path}: $e');
      }
    }
  }

  /// Parse a Markdown favorite file
  Future<MarkdownFavorite?> _parseFavoriteFile(File file) async {
    final content = await file.readAsString();
    final lines = content.split('\n');

    // Check for YAML frontmatter
    if (lines.isEmpty || lines.first.trim() != '---') {
      return null;
    }

    // Find end of frontmatter
    int endIndex = -1;
    for (int i = 1; i < lines.length; i++) {
      if (lines[i].trim() == '---') {
        endIndex = i;
        break;
      }
    }

    if (endIndex == -1) return null;

    // Parse YAML frontmatter (simple key: value parser)
    final Map<String, String> metadata = {};
    for (int i = 1; i < endIndex; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      final colonIndex = line.indexOf(':');
      if (colonIndex == -1) continue;

      final key = line.substring(0, colonIndex).trim();
      var value = line.substring(colonIndex + 1).trim();

      // Remove quotes if present
      if (value.startsWith('"') && value.endsWith('"')) {
        value = value.substring(1, value.length - 1);
      }

      metadata[key] = value;
    }

    // Extract required fields
    final storyId = int.tryParse(metadata['id'] ?? '');
    if (storyId == null) return null;

    return MarkdownFavorite(
      storyId: storyId,
      title: metadata['title'] ?? '',
      url: metadata['article_url'],
      author: metadata['author'] ?? '',
      points: int.tryParse(metadata['points'] ?? '0') ?? 0,
      commentCount: int.tryParse(metadata['comments'] ?? '0') ?? 0,
      timestamp: _parseTimestamp(metadata['date']) ?? 0,
      starredAt: _parseTimestamp(metadata['starred_at']) ?? 0,
      syncedToFreshrss: metadata['synced_to_freshrss'] == 'true',
      file: file,
    );
  }

  /// Parse timestamp from ISO string or unix timestamp
  int? _parseTimestamp(String? value) {
    if (value == null) return null;

    // Try parsing as unix timestamp first
    final unixTime = int.tryParse(value);
    if (unixTime != null) return unixTime;

    // Try parsing as ISO date
    final date = DateTime.tryParse(value);
    if (date != null) return date.millisecondsSinceEpoch ~/ 1000;

    return null;
  }

  /// Check if a story is starred
  bool isStoryStarred(int storyId) {
    return _indexById.containsKey(storyId);
  }

  /// Star a story (create Markdown file)
  Future<void> starStory({
    required int storyId,
    required String title,
    String? url,
    String? author,
    int? points,
    int? commentCount,
    int? timestamp,
  }) async {
    await _saveStoryMarkdown(
      storyId: storyId,
      title: title,
      url: url,
      author: author,
      points: points,
      commentCount: commentCount,
      timestamp: timestamp,
      syncedToFreshrss: false,
    );
  }

  /// Unstar a story (delete Markdown file)
  Future<void> unstarStory(int storyId) async {
    final favorite = _indexById[storyId];
    if (favorite == null) return;

    // Delete file
    if (favorite.file.existsSync()) {
      await favorite.file.delete();
    }

    // Remove from index
    _indexById.remove(storyId);
  }

  /// Mark a story as synced to FreshRSS
  Future<void> markAsSynced(int storyId) async {
    final favorite = _indexById[storyId];
    if (favorite == null) return;

    // Read current content
    final content = await favorite.file.readAsString();

    // Replace synced_to_freshrss line
    final updatedContent = content.replaceFirst(
      RegExp(r'synced_to_freshrss:\s*\w+'),
      'synced_to_freshrss: true',
    );

    // Write updated content
    await favorite.file.writeAsString(updatedContent);

    // Update index
    _indexById[storyId] = MarkdownFavorite(
      storyId: favorite.storyId,
      title: favorite.title,
      url: favorite.url,
      author: favorite.author,
      points: favorite.points,
      commentCount: favorite.commentCount,
      timestamp: favorite.timestamp,
      starredAt: favorite.starredAt,
      syncedToFreshrss: true,
      file: favorite.file,
    );
  }

  /// Get all favorites (for HN Favorites tab)
  Future<List<Map<String, dynamic>>> getAllFavorites() async {
    final favorites = _indexById.values.toList();

    // Sort by starred_at descending (newest first)
    favorites.sort((a, b) => b.starredAt.compareTo(a.starredAt));

    return favorites.map((f) => f.toMap()).toList();
  }

  /// Get all story IDs that haven't been synced to FreshRSS
  Set<int> getPendingSyncIds() {
    return _indexById.values
        .where((f) => !f.syncedToFreshrss)
        .map((f) => f.storyId)
        .toSet();
  }

  /// Import a favorite from FreshRSS (don't re-save if already exists)
  /// This is for one-time migration from FreshRSS starred items
  Future<void> importFromFreshRSS({
    required int storyId,
    required String title,
    String? url,
    String? author,
    int? points,
    int? commentCount,
    int? timestamp,
  }) async {
    // Don't overwrite if already exists
    if (_indexById.containsKey(storyId)) return;

    // Save with synced_to_freshrss = true (already in FreshRSS)
    await _saveStoryMarkdown(
      storyId: storyId,
      title: title,
      url: url,
      author: author,
      points: points,
      commentCount: commentCount,
      timestamp: timestamp,
      syncedToFreshrss: true,
    );
  }

  /// Internal method to save story markdown (used by starStory and importFromFreshRSS)
  Future<void> _saveStoryMarkdown({
    required int storyId,
    required String title,
    String? url,
    String? author,
    int? points,
    int? commentCount,
    int? timestamp,
    bool syncedToFreshrss = false,
  }) async {
    // Generate filename
    final filename = _generateFilename(storyId, title);
    final file = File(path.join(_baseDir.path, filename));

    // Generate content
    final now = DateTime.now();
    final starredAt = now.toIso8601String();
    final dateStr = timestamp != null
        ? DateTime.fromMillisecondsSinceEpoch(
            timestamp * 1000,
          ).toIso8601String().split('T')[0]
        : now.toIso8601String().split('T')[0];

    final hnUrl = 'https://news.ycombinator.com/item?id=$storyId';
    final escapedTitle = title.replaceAll('"', '\\"');

    final content =
        '''---
id: $storyId
title: "$escapedTitle"
date: $dateStr
author: ${author ?? 'unknown'}
points: ${points ?? 0}
comments: ${commentCount ?? 0}
hn_url: $hnUrl
article_url: ${url ?? ''}
starred_at: $starredAt
synced_to_freshrss: $syncedToFreshrss
---

# $title

**Author:** ${author ?? 'unknown'} | **Score:** ${points ?? 0} points | **Comments:** ${commentCount ?? 0}

${url != null ? '[Read Article]($url) | ' : ''}[HN Discussion]($hnUrl)

---

*Starred on ${now.toIso8601String().split('T')[0]}*
''';

    // Write file
    await file.writeAsString(content);

    // Update index
    _indexById[storyId] = MarkdownFavorite(
      storyId: storyId,
      title: title,
      url: url,
      author: author ?? '',
      points: points ?? 0,
      commentCount: commentCount ?? 0,
      timestamp: timestamp ?? (now.millisecondsSinceEpoch ~/ 1000),
      starredAt: now.millisecondsSinceEpoch ~/ 1000,
      syncedToFreshrss: syncedToFreshrss,
      file: file,
    );
  }

  /// Generate a safe filename from story ID and title
  String _generateFilename(int storyId, String title) {
    // Create slug from title
    var slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '') // Remove special chars
        .replaceAll(RegExp(r'\s+'), '_') // Spaces to underscores
        .replaceAll(RegExp(r'_+'), '_'); // Collapse multiple underscores

    // Truncate to reasonable length
    if (slug.length > 50) {
      slug = slug.substring(0, 50);
    }

    // Remove trailing underscores
    slug = slug.replaceAll(RegExp(r'_+$'), '');

    // Format: {storyId}_{slug}.md
    return '${storyId}_$slug.md';
  }

  /// Dispose (no-op for file-based service)
  Future<void> dispose() async {
    // Nothing to close
  }
}
