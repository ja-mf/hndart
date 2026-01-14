import 'freshrss_models.dart';

class Story {
  final int id;
  final String title;
  final String? url;
  final String author;
  final int score;
  final int time;
  final int commentCount;
  final String? text; // Story body text (for Ask HN, Show HN, etc.)
  final String? domain; // Source domain
  final String? sourceFeed; // Feed name (for RSS items)
  final String? freshRSSItemId; // Original FreshRSS item ID for syncing

  Story({
    required this.id,
    required this.title,
    this.url,
    required this.author,
    required this.score,
    required this.time,
    required this.commentCount,
    this.text,
    this.domain,
    this.sourceFeed,
    this.freshRSSItemId,
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      url: json['url'] as String?,
      author: json['by'] as String,
      score: (json['score'] as num).toInt(),
      time: (json['time'] as num).toInt(),
      commentCount: (json['descendants'] as num?)?.toInt() ?? 0,
      text: json['text'] as String?,
    );
  }

  factory Story.fromFreshRSS(FreshRSSItem item) {
    // Generate a numeric ID from the string ID for compatibility with HN-centric parts
    // String IDs are like "tag:google.com,2005:reader/item/000000000000003b"
    final numericId = item.id.hashCode.abs();

    String? domain;
    if (item.url != null) {
      try {
        domain = Uri.parse(item.url!).host;
      } catch (_) {}
    }

    return Story(
      id: numericId,
      title: item.title,
      url: item.url,
      author: item.author,
      score: 0,
      time: item.timestamp,
      commentCount: 0,
      text: item.content,
      domain: domain,
      sourceFeed: item.feedTitle, // Add feed name
      freshRSSItemId: item.id, // Preserve original FreshRSS item ID for syncing
    );
  }

  factory Story.fromAlgoliaJson(Map<String, dynamic> json) {
    final objectID = json['objectID'] as String?;
    final storyId = json['story_id'] as num?;
    final id = objectID != null
        ? int.tryParse(objectID) ?? 0
        : storyId?.toInt() ?? 0;
    final createdAt = json['created_at'] as String?;
    final timestamp = createdAt != null
        ? DateTime.tryParse(createdAt)?.millisecondsSinceEpoch ?? 0
        : (json['created_at_i'] as num?)?.toInt() ?? 0;

    return Story(
      id: id,
      title: json['title'] as String? ?? '',
      url: json['url'] as String?,
      author: json['author'] as String? ?? '',
      score: (json['points'] as num?)?.toInt() ?? 0,
      time: timestamp ~/ 1000,
      commentCount: (json['num_comments'] as num?)?.toInt() ?? 0,
      text: json['story_text'] as String?,
    );
  }

  String get hnUrl => 'https://news.ycombinator.com/item?id=$id';
}
