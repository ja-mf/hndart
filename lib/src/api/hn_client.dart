import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/comment.dart';
import '../models/story.dart';

enum FeedSource { hn, freshrss }

enum FeedType { top, newest, best, ask, show, favorites }

class HnClient {
  static const String baseUrl = 'https://hacker-news.firebaseio.com/v0';
  static const String searchUrl = 'https://hn.algolia.com/api/v1';

  final http.Client _httpClient;
  final bool _ownClient;

  HnClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client(),
      _ownClient = httpClient == null;

  Future<List<int>> _fetchStoryIds(String endpoint) async {
    final response = await _httpClient.get(
      Uri.parse('$baseUrl/$endpoint.json'),
    );
    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded.map((id) => id as int).toList();
      }
    }
    return [];
  }

  Future<List<int>> fetchTopStoryIds() => _fetchStoryIds('topstories');

  Future<List<int>> fetchNewStoryIds() => _fetchStoryIds('newstories');

  Future<List<int>> fetchBestStoryIds() => _fetchStoryIds('beststories');

  Future<List<int>> fetchAskStoryIds() => _fetchStoryIds('askstories');

  Future<List<int>> fetchShowStoryIds() => _fetchStoryIds('showstories');

  Future<List<int>> fetchStoryIdsForFeed(FeedType feed) {
    return switch (feed) {
      FeedType.top => fetchTopStoryIds(),
      FeedType.newest => fetchNewStoryIds(),
      FeedType.best => fetchBestStoryIds(),
      FeedType.ask => fetchAskStoryIds(),
      FeedType.show => fetchShowStoryIds(),
      FeedType.favorites => Future.value([]), // Handled separately in app.dart
    };
  }

  Future<List<Story>> searchStories(String query) async {
    if (query.trim().isEmpty) return [];

    try {
      final response = await _httpClient.get(
        Uri.parse(
          '$searchUrl/search?query=${Uri.encodeComponent(query)}&tags=story',
        ),
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        final hits = json['hits'] as List?;
        if (hits != null) {
          return hits
              .map((hit) => Story.fromAlgoliaJson(hit as Map<String, dynamic>))
              .toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<Story?> fetchStory(int id) async {
    try {
      final response = await _httpClient.get(
        Uri.parse('$baseUrl/item/$id.json'),
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic>) {
          return Story.fromJson(json);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<List<Story>> fetchStories(List<int> ids) async {
    final indexedFutures = ids.asMap().entries.map((entry) async {
      final story = await fetchStory(entry.value);
      return (index: entry.key, story: story);
    });

    final results = await Future.wait(indexedFutures);

    final valid = results.where((r) => r.story != null).toList();
    valid.sort((a, b) => a.index.compareTo(b.index));

    return valid.map((r) => r.story!).toList();
  }

  Future<Comment?> fetchComment(int id) async {
    try {
      final response = await _httpClient.get(
        Uri.parse('$baseUrl/item/$id.json'),
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic> && json['type'] == 'comment') {
          return Comment.fromJson(json);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches comments for a story, including nested replies up to [maxDepth].
  /// Returns a flat list with proper nesting via the replies field.
  Future<List<Comment>> fetchCommentsForStory(
    Story story, {
    int maxDepth = 3,
    int maxComments = 50,
  }) async {
    if (story.commentCount == 0) return [];

    // First, fetch the story item to get the kids (top-level comment IDs)
    final storyResponse = await _httpClient.get(
      Uri.parse('$baseUrl/item/${story.id}.json'),
    );
    if (storyResponse.statusCode != 200) return [];

    final storyJson = jsonDecode(storyResponse.body);
    final kids =
        (storyJson['kids'] as List?)?.map((k) => (k as num).toInt()).toList() ??
        [];

    if (kids.isEmpty) return [];

    // Fetch top-level comments
    final topLevelComments = await _fetchCommentsWithReplies(
      kids.take(maxComments).toList(),
      depth: 0,
      maxDepth: maxDepth,
    );

    return topLevelComments;
  }

  Future<List<Comment>> _fetchCommentsWithReplies(
    List<int> ids, {
    required int depth,
    required int maxDepth,
  }) async {
    if (ids.isEmpty) return [];

    final futures = ids.map((id) async {
      final comment = await fetchComment(id);
      if (comment == null || comment.deleted || comment.dead) return null;

      // Recursively fetch replies if we haven't hit max depth
      if (depth < maxDepth && comment.kids.isNotEmpty) {
        final replies = await _fetchCommentsWithReplies(
          comment.kids.take(10).toList(), // Limit replies per comment
          depth: depth + 1,
          maxDepth: maxDepth,
        );
        return comment.copyWith(replies: replies);
      }

      return comment;
    });

    final results = await Future.wait(futures);
    return results.whereType<Comment>().toList();
  }

  void close() {
    if (_ownClient) {
      _httpClient.close();
    }
  }
}
