import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/freshrss_models.dart';

class FreshRSSService {
  final String baseUrl;
  final String username;
  final String password;
  String? _authToken;
  String? _editToken;

  // HN feed stream ID in FreshRSS
  static const String hnFeedStreamId = 'feed/39';

  FreshRSSService({
    required this.baseUrl,
    required this.username,
    required this.password,
  });

  /// Authenticate and get auth token
  Future<void> authenticate() async {
    final url = Uri.parse('$baseUrl/api/greader.php/accounts/ClientLogin');

    final response = await http.post(
      url,
      body: {'Email': username, 'Passwd': password},
    );

    if (response.statusCode == 200) {
      // Parse response: "SID=...\nLSID=...\nAuth=..."
      final lines = response.body.split('\n');
      for (final line in lines) {
        if (line.startsWith('Auth=')) {
          _authToken = line.substring(5);
          break;
        }
      }
    } else {
      throw Exception('Failed to authenticate: ${response.statusCode}');
    }
  }

  /// Fetch all tags (categories)
  Future<List<FreshRSSTag>> fetchTags() async {
    if (_authToken == null) await authenticate();

    final url = Uri.parse(
      '$baseUrl/api/greader.php/reader/api/0/tag/list?output=json',
    );
    final response = await http.get(
      url,
      headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final tags = (data['tags'] as List<dynamic>)
          .map((t) => FreshRSSTag.fromJson(t as Map<String, dynamic>))
          .where(
            (t) =>
                !t.id.contains('state/com.google/') &&
                !t.id.contains('/label/Uncategorized'),
          ) // Filter out system states and Uncategorized
          .toList();
      return tags;
    } else {
      throw Exception('Failed to fetch tags: ${response.statusCode}');
    }
  }

  /// Fetch all subscriptions
  Future<List<FreshRSSSubscription>> fetchSubscriptions() async {
    if (_authToken == null) await authenticate();

    final url = Uri.parse(
      '$baseUrl/api/greader.php/reader/api/0/subscription/list?output=json',
    );
    final response = await http.get(
      url,
      headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final subs = (data['subscriptions'] as List<dynamic>)
          .map((s) => FreshRSSSubscription.fromJson(s as Map<String, dynamic>))
          .toList();
      return subs;
    } else {
      throw Exception('Failed to fetch subscriptions: ${response.statusCode}');
    }
  }

  /// Fetch items for a specific stream (category or feed)
  Future<List<FreshRSSItem>> fetchStreamContents(
    String streamId, {
    int count = 50,
  }) async {
    if (_authToken == null) await authenticate();

    final url = Uri.parse(
      '$baseUrl/api/greader.php/reader/api/0/stream/contents/$streamId?n=$count',
    );
    final response = await http.get(
      url,
      headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>)
          .map((i) => FreshRSSItem.fromJson(i as Map<String, dynamic>))
          .toList();
      return items;
    } else {
      throw Exception(
        'Failed to fetch stream contents: ${response.statusCode}',
      );
    }
  }

  /// Fetch starred items
  Future<List<HNFavorite>> fetchStarredItems({int count = 100}) async {
    if (_authToken == null) {
      await authenticate();
    }

    final url = Uri.parse(
      '$baseUrl/api/greader.php/reader/api/0/stream/contents/user/-/state/com.google/starred?n=$count',
    );

    final response = await http.get(
      url,
      headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>;

      final favorites = <HNFavorite>[];

      for (final item in items) {
        final favorite = _parseItem(item as Map<String, dynamic>);
        if (favorite != null) {
          favorites.add(favorite);
        }
      }

      // Update cache
      _updateStarredCache(favorites);

      return favorites;
    } else {
      throw Exception('Failed to fetch starred items: ${response.statusCode}');
    }
  }

  /// Get edit token (required for star/unstar operations)
  Future<String> _getEditToken() async {
    if (_editToken != null) {
      return _editToken!;
    }

    if (_authToken == null) {
      await authenticate();
    }

    final url = Uri.parse('$baseUrl/api/greader.php/reader/api/0/token');
    final response = await http.get(
      url,
      headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
    );

    if (response.statusCode == 200) {
      _editToken = response.body.trim();
      return _editToken!;
    } else {
      throw Exception('Failed to get edit token: ${response.statusCode}');
    }
  }

  /// Find FreshRSS item ID for a HN story by searching reading-list
  /// Limited to 3 pages (3000 items) to avoid excessive memory usage
  Future<String?> _findItemIdForStory(int storyId) async {
    // Check cache first
    if (_storyToItemId.containsKey(storyId)) {
      return _storyToItemId[storyId];
    }

    if (_authToken == null) {
      await authenticate();
    }

    final hnUrlPattern = 'item?id=$storyId';
    String? continuation;
    int pageCount = 0;
    const maxPages = 3; // Limit to 3000 items to avoid memory issues

    // Search through reading-list with limited pagination
    while (pageCount < maxPages) {
      final urlStr = continuation != null
          ? '$baseUrl/api/greader.php/reader/api/0/stream/contents/user/-/state/com.google/reading-list?n=1000&c=$continuation'
          : '$baseUrl/api/greader.php/reader/api/0/stream/contents/user/-/state/com.google/reading-list?n=1000';

      final url = Uri.parse(urlStr);
      final response = await http.get(
        url,
        headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final items = data['items'] as List<dynamic>;

        // Search current page
        for (final item in items) {
          final summary = item['summary'] as Map<String, dynamic>?;
          final content = summary?['content'] as String? ?? '';

          if (content.contains(hnUrlPattern)) {
            final itemId = item['id'] as String;
            _storyToItemId[storyId] = itemId;
            return itemId;
          }
        }

        // Try next page if available
        continuation = data['continuation'] as String?;
        if (continuation == null || continuation.isEmpty) {
          break; // No more pages
        }
        pageCount++;
      } else {
        break; // API error
      }
    }

    return null;
  }

  /// Star a HN story in FreshRSS (best-effort, returns false if not in feed)
  Future<bool> starStory(int storyId) async {
    try {
      final token = await _getEditToken();

      // Find the FreshRSS item ID for this story
      final itemId = await _findItemIdForStory(storyId);
      if (itemId == null) {
        return false; // Story not found in FreshRSS (too old or not in feed)
      }

      final url = Uri.parse('$baseUrl/api/greader.php/reader/api/0/edit-tag');
      final response = await http.post(
        url,
        headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
        body: {'i': itemId, 'a': 'user/-/state/com.google/starred', 'T': token},
      );

      if (response.statusCode == 200 && response.body.trim() == 'OK') {
        _favoriteStoryIds.add(storyId);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Unstar a HN story in FreshRSS
  Future<bool> unstarStory(int storyId) async {
    try {
      final token = await _getEditToken();

      // Find the FreshRSS item ID for this story
      final itemId = await _findItemIdForStory(storyId);
      if (itemId == null) {
        return false; // Story not found in FreshRSS
      }

      final url = Uri.parse('$baseUrl/api/greader.php/reader/api/0/edit-tag');
      final response = await http.post(
        url,
        headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
        body: {'i': itemId, 'r': 'user/-/state/com.google/starred', 'T': token},
      );

      if (response.statusCode == 200 && response.body.trim() == 'OK') {
        _favoriteStoryIds.remove(storyId);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Check if a story is starred
  bool isStoryStarred(int storyId) {
    // Check in our cached favorite list
    return _favoriteStoryIds.contains(storyId);
  }

  /// Star a RSS item in FreshRSS using its FreshRSS item ID
  /// This is used for items from FreshRSS feeds (not HN stories)
  Future<bool> starRSSItem(String freshRSSItemId) async {
    try {
      final token = await _getEditToken();

      final url = Uri.parse('$baseUrl/api/greader.php/reader/api/0/edit-tag');
      final response = await http.post(
        url,
        headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
        body: {
          'i': freshRSSItemId,
          'a': 'user/-/state/com.google/starred',
          'T': token,
        },
      );

      return response.statusCode == 200 && response.body.trim() == 'OK';
    } catch (e) {
      return false;
    }
  }

  /// Unstar a RSS item in FreshRSS using its FreshRSS item ID
  /// This is used for items from FreshRSS feeds (not HN stories)
  Future<bool> unstarRSSItem(String freshRSSItemId) async {
    try {
      final token = await _getEditToken();

      final url = Uri.parse('$baseUrl/api/greader.php/reader/api/0/edit-tag');
      final response = await http.post(
        url,
        headers: {'Authorization': 'GoogleLogin auth=$_authToken'},
        body: {
          'i': freshRSSItemId,
          'r': 'user/-/state/com.google/starred',
          'T': token,
        },
      );

      return response.statusCode == 200 && response.body.trim() == 'OK';
    } catch (e) {
      return false;
    }
  }

  /// Attempt to sync a batch of story IDs to FreshRSS
  /// Returns set of successfully synced story IDs
  Future<Set<int>> syncStoriesToFreshRSS(Set<int> storyIds) async {
    final synced = <int>{};

    for (final storyId in storyIds) {
      final success = await starStory(storyId);
      if (success) {
        synced.add(storyId);
      }
    }

    return synced;
  }

  Set<int> _favoriteStoryIds = {};

  // Cache mapping HN story ID -> FreshRSS item ID
  final Map<int, String> _storyToItemId = {};

  /// Update local cache of starred story IDs
  void _updateStarredCache(List<HNFavorite> favorites) {
    _favoriteStoryIds = favorites.map((f) => f.storyId).toSet();
  }

  /// Parse a FreshRSS item and extract HN story ID if it's a HN link
  HNFavorite? _parseItem(Map<String, dynamic> item) {
    // Check if this is from Hacker News feed
    final origin = item['origin'] as Map<String, dynamic>?;
    final isHN = origin?['htmlUrl'] == 'https://news.ycombinator.com/';

    if (!isHN) return null;

    final title = item['title'] as String? ?? '';
    final summary = item['summary'] as Map<String, dynamic>?;
    final content = summary?['content'] as String? ?? '';
    final author = item['author'] as String? ?? '';
    final published = item['published'] as int? ?? 0;

    // Extract HN story ID from comments URL
    final hnUrlRegex = RegExp(r'https://news\.ycombinator\.com/item\?id=(\d+)');
    final match = hnUrlRegex.firstMatch(content);

    if (match == null) return null;

    final storyId = int.parse(match.group(1)!);

    // Extract article URL
    String? articleUrl;
    final articleUrlRegex = RegExp(r'Article URL: <a href="([^"]+)">');
    final articleMatch = articleUrlRegex.firstMatch(content);
    if (articleMatch != null) {
      articleUrl = articleMatch.group(1);
    }

    // Extract points and comments count
    int points = 0;
    int commentCount = 0;

    final pointsRegex = RegExp(r'Points: (\d+)');
    final pointsMatch = pointsRegex.firstMatch(content);
    if (pointsMatch != null) {
      points = int.parse(pointsMatch.group(1)!);
    }

    final commentsRegex = RegExp(r'# Comments: (\d+)');
    final commentsMatch = commentsRegex.firstMatch(content);
    if (commentsMatch != null) {
      commentCount = int.parse(commentsMatch.group(1)!);
    }

    return HNFavorite(
      storyId: storyId,
      title: title,
      url: articleUrl,
      author: author,
      points: points,
      commentCount: commentCount,
      timestamp: published,
    );
  }
}

class HNFavorite {
  final int storyId;
  final String title;
  final String? url;
  final String author;
  final int points;
  final int commentCount;
  final int timestamp;

  HNFavorite({
    required this.storyId,
    required this.title,
    this.url,
    required this.author,
    required this.points,
    required this.commentCount,
    required this.timestamp,
  });
}
