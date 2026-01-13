import '../api/hn_client.dart';

class FeedCacheService {
  final HnClient client;
  final Map<FeedType, Set<int>> _feedCache = {};
  bool _isInitialized = false;

  FeedCacheService({required this.client});

  /// Initialize cache by fetching all feeds in background
  Future<void> initialize() async {
    if (_isInitialized) return;

    final feedTypes = [
      FeedType.top,
      FeedType.newest,
      FeedType.best,
      FeedType.ask,
      FeedType.show,
    ];

    for (final feedType in feedTypes) {
      try {
        final ids = await client.fetchStoryIdsForFeed(feedType);
        _feedCache[feedType] = ids.take(30).toSet();
      } catch (e) {
        _feedCache[feedType] = {};
      }
    }

    _isInitialized = true;
  }

  /// Get all feeds that contain a story
  List<String> getFeeds(int storyId) {
    final feeds = <String>[];

    if (_feedCache[FeedType.top]?.contains(storyId) ?? false) {
      feeds.add('top');
    }
    if (_feedCache[FeedType.newest]?.contains(storyId) ?? false) {
      feeds.add('new');
    }
    if (_feedCache[FeedType.best]?.contains(storyId) ?? false) {
      feeds.add('best');
    }
    if (_feedCache[FeedType.ask]?.contains(storyId) ?? false) {
      feeds.add('ask');
    }
    if (_feedCache[FeedType.show]?.contains(storyId) ?? false) {
      feeds.add('show');
    }

    return feeds;
  }

  /// Update cache for a specific feed
  Future<void> updateFeed(FeedType feedType) async {
    try {
      final ids = await client.fetchStoryIdsForFeed(feedType);
      _feedCache[feedType] = ids.take(30).toSet();
    } catch (e) {
      _feedCache[feedType] = {};
    }
  }
}
