class Comment {
  final int id;
  final String author;
  final String text;
  final int time;
  final int? parent;
  final List<int> kids;
  final bool deleted;
  final bool dead;
  List<Comment> replies;

  Comment({
    required this.id,
    required this.author,
    required this.text,
    required this.time,
    this.parent,
    this.kids = const [],
    this.deleted = false,
    this.dead = false,
    this.replies = const [],
  });

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: (json['id'] as num).toInt(),
      author: json['by'] as String? ?? '[deleted]',
      text: _stripHtml(json['text'] as String? ?? ''),
      time: (json['time'] as num).toInt(),
      parent: (json['parent'] as num?)?.toInt(),
      kids:
          (json['kids'] as List?)?.map((k) => (k as num).toInt()).toList() ??
          [],
      deleted: json['deleted'] as bool? ?? false,
      dead: json['dead'] as bool? ?? false,
    );
  }

  static String _stripHtml(String html) {
    // Basic HTML entity decoding and tag stripping
    return html
        .replaceAll(RegExp(r'<p>'), '\n\n')
        .replaceAll(RegExp(r'<br\s*/?>'), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&gt;', '>')
        .replaceAll('&lt;', '<')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#x2F;', '/')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  Comment copyWith({List<Comment>? replies}) {
    return Comment(
      id: id,
      author: author,
      text: text,
      time: time,
      parent: parent,
      kids: kids,
      deleted: deleted,
      dead: dead,
      replies: replies ?? this.replies,
    );
  }

  /// Calculate total number of descendants (all replies recursively)
  int get treeSize {
    if (replies.isEmpty) return 0;
    return replies.fold(
      replies.length,
      (sum, reply) => sum + reply.treeSize,
    );
  }

  /// Get the timestamp of the most recent comment in this tree (including self)
  int get lastCommentTime {
    if (replies.isEmpty) return time;
    final maxReplyTime = replies.map((r) => r.lastCommentTime).reduce(
          (a, b) => a > b ? a : b,
        );
    return maxReplyTime > time ? maxReplyTime : time;
  }
}
