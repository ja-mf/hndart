import 'dart:io';
import '../services/favorites_service.dart';
import '../services/markdown_favorites_service.dart';

/// One-time migration utility to export SQLite favorites to Markdown files
Future<void> migrateSQLiteToMarkdown() async {
  print('Starting migration from SQLite to Markdown...');

  // Initialize old SQLite service
  final sqliteService = FavoritesService();
  await sqliteService.init();

  // Initialize new Markdown service
  final markdownService = MarkdownFavoritesService();
  await markdownService.init();

  // Get all favorites from SQLite
  final favorites = await sqliteService.getAllFavorites();

  print('Found ${favorites.length} favorites in SQLite database');

  // Migrate each favorite
  int migrated = 0;
  int skipped = 0;

  for (final fav in favorites) {
    final storyId = fav['story_id'] as int;

    // Skip if already exists in Markdown
    if (markdownService.isStoryStarred(storyId)) {
      skipped++;
      continue;
    }

    // Import to Markdown
    await markdownService.importFromFreshRSS(
      storyId: storyId,
      title: fav['title'] as String,
      url: fav['url'] as String?,
      author: fav['author'] as String?,
      points: fav['points'] as int?,
      commentCount: fav['comment_count'] as int?,
      timestamp: fav['timestamp'] as int?,
    );

    migrated++;
  }

  print('Migration complete!');
  print('  Migrated: $migrated favorites');
  print('  Skipped (already exist): $skipped favorites');

  // Clean up
  await sqliteService.dispose();
  await markdownService.dispose();
}

/// CLI entry point for migration
Future<void> main() async {
  print('=' * 60);
  print('HNDart Favorites Migration: SQLite → Markdown');
  print('=' * 60);
  print('');

  try {
    await migrateSQLiteToMarkdown();
    print('');
    print('✓ Migration successful!');
    print('');
    print('Next steps:');
    print('  1. Check ~/Dropbox/notes/hackernews/ for your favorites');
    print('  2. Run the app normally to use Markdown-based favorites');
    print('  3. (Optional) Backup ~/.hndart/favorites.db before deleting');
  } catch (e, stackTrace) {
    print('');
    print('✗ Migration failed: $e');
    print('Stack trace: $stackTrace');
    exit(1);
  }
}
