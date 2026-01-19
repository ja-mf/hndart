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
    return replies.fold(replies.length, (sum, reply) => sum + reply.treeSize);
  }

  /// Get the timestamp of the most recent comment in this tree (including self)
  int get lastCommentTime {
    if (replies.isEmpty) return time;
    final maxReplyTime = replies
        .map((r) => r.lastCommentTime)
        .reduce((a, b) => a > b ? a : b);
    return maxReplyTime > time ? maxReplyTime : time;
  }

  /// Find a comment by ID in this tree (recursive search)
  Comment? findById(int targetId) {
    if (id == targetId) return this;
    for (final reply in replies) {
      final found = reply.findById(targetId);
      if (found != null) return found;
    }
    return null;
  }

  /// Get all root-level comments from a list
  static List<Comment> getRootComments(List<Comment> allComments) {
    return allComments;
  }

  /// Find parent of a comment in a tree
  static Comment? findParent(int commentId, List<Comment> rootComments) {
    for (final root in rootComments) {
      final parent = _findParentRecursive(commentId, root, null);
      if (parent != null) return parent;
    }
    return null;
  }

  static Comment? _findParentRecursive(
    int targetId,
    Comment current,
    Comment? parent,
  ) {
    if (current.id == targetId) return parent;
    for (final reply in current.replies) {
      final found = _findParentRecursive(targetId, reply, current);
      if (found != null) return found;
    }
    return null;
  }

  /// Find the root comment of a given comment
  static Comment? findRoot(int commentId, List<Comment> rootComments) {
    for (final root in rootComments) {
      if (root.findById(commentId) != null) return root;
    }
    return null;
  }

  /// Get depth of a comment in the tree (0 = root level)
  static int getDepth(int commentId, List<Comment> rootComments) {
    for (final root in rootComments) {
      final depth = _getDepthRecursive(commentId, root, 0);
      if (depth >= 0) return depth;
    }
    return -1;
  }

  static int _getDepthRecursive(int targetId, Comment current, int depth) {
    if (current.id == targetId) return depth;
    for (final reply in current.replies) {
      final found = _getDepthRecursive(targetId, reply, depth + 1);
      if (found >= 0) return found;
    }
    return -1;
  }

  /// Get siblings of a comment (comments at same level with same parent)
  static List<Comment> getSiblings(int commentId, List<Comment> rootComments) {
    final parent = findParent(commentId, rootComments);
    if (parent == null) {
      // This is a root comment, siblings are other root comments
      return rootComments;
    }
    return parent.replies;
  }

  /// Extract URLs from comment text
  List<String> get urls {
    final urlPattern = RegExp(r'https?://[^\s)\]]+', caseSensitive: false);
    final matches = urlPattern.allMatches(text);
    return matches.map((m) => m.group(0)!).toList();
  }
}
