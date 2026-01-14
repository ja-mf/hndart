class FreshRSSTag {
  final String id;
  final String label;

  FreshRSSTag({required this.id, required this.label});

  factory FreshRSSTag.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    // Extract label from ID (e.g., "user/-/label/academic" -> "academic")
    var label = id;
    if (id.contains('/label/')) {
      label = id.split('/label/').last;
    }

    return FreshRSSTag(id: id, label: label);
  }
}

class FreshRSSSubscription {
  final String id;
  final String title;
  final String url;
  final String htmlUrl;
  final List<String> categories;

  FreshRSSSubscription({
    required this.id,
    required this.title,
    required this.url,
    required this.htmlUrl,
    required this.categories,
  });

  factory FreshRSSSubscription.fromJson(Map<String, dynamic> json) {
    final categories =
        (json['categories'] as List<dynamic>?)
            ?.map((c) => (c as Map<String, dynamic>)['id'] as String)
            .toList() ??
        [];

    return FreshRSSSubscription(
      id: json['id'] as String,
      title: json['title'] as String,
      url: json['url'] as String,
      htmlUrl: json['htmlUrl'] as String? ?? '',
      categories: categories,
    );
  }
}

class FreshRSSItem {
  final String id;
  final String title;
  final String? url;
  final String author;
  final int timestamp;
  final String content;
  final String feedId;
  final String feedTitle;

  FreshRSSItem({
    required this.id,
    required this.title,
    this.url,
    required this.author,
    required this.timestamp,
    required this.content,
    required this.feedId,
    required this.feedTitle,
  });

  factory FreshRSSItem.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] as Map<String, dynamic>?;
    final content = summary?['content'] as String? ?? '';
    final origin = json['origin'] as Map<String, dynamic>?;

    return FreshRSSItem(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      url:
          (json['alternate'] as List<dynamic>?)?.firstOrNull?['href']
              as String?,
      author: json['author'] as String? ?? '',
      timestamp: (json['published'] as num?)?.toInt() ?? 0,
      content: content,
      feedId: origin?['streamId'] as String? ?? '',
      feedTitle: origin?['title'] as String? ?? 'Unknown Feed',
    );
  }
}
