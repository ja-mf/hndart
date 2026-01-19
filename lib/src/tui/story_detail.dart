import 'package:nocterm/nocterm.dart';

import '../models/comment.dart';
import '../models/story.dart';
import '../services/poll_service.dart';
import '../services/markdown_favorites_service.dart';
import 'app.dart';

class StoryDetail extends StatelessComponent {
  final Story story;
  final List<Comment> comments;
  final int selectedCommentIndex;
  final bool isLoadingComments;
  final int depth; // Current depth in comment stack (0 = top-level)
  final Comment? parentComment; // Parent comment if drilling into replies
  final ScrollController? scrollController;
  final CommentSortMode sortMode;
  final bool treeViewEnabled;
  final Set<int> collapsedCommentIds; // IDs of collapsed comments in tree view
  final PollService? pollService;
  final MarkdownFavoritesService? favoritesService;

  const StoryDetail({
    required this.story,
    required this.comments,
    required this.selectedCommentIndex,
    required this.isLoadingComments,
    required this.depth,
    this.parentComment,
    this.scrollController,
    required this.sortMode,
    this.treeViewEnabled = false,
    this.collapsedCommentIds = const {},
    this.pollService,
    this.favoritesService,
  });

  String _formatRelativeTime(int unixTimestamp) {
    final now = DateTime.now();
    final time = DateTime.fromMillisecondsSinceEpoch(unixTimestamp * 1000);
    final diff = now.difference(time);

    if (diff.inDays >= 365) {
      final years = (diff.inDays / 365).floor();
      return '${years}y';
    } else if (diff.inDays >= 30) {
      final months = (diff.inDays / 30).floor();
      return '${months}mo';
    } else if (diff.inDays > 0) {
      return '${diff.inDays}d';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m';
    } else {
      return 'now';
    }
  }

  @override
  Component build(BuildContext context) {
    // Build header content based on depth
    // Show story header at depth 0, or parent context when drilling into replies
    final headerContent = (depth == 0 || parentComment == null)
        ? _buildStoryHeader()
        : _buildParentContext();

    // Calculate total comments in current view
    int totalComments = 0;
    if (treeViewEnabled) {
      totalComments = _flattenComments(comments, 0).length;
    } else {
      totalComments = comments.length;
    }

    final currentPosition = selectedCommentIndex + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header section (story info or parent comment context)
        headerContent,
        // Divider
        Container(
          padding: EdgeInsets.symmetric(horizontal: 1),
          child: Text(
            '─' * 78,
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
          ),
        ),
        // Comments section (takes remaining space)
        Expanded(child: _buildCommentsSection()),
        // Footer with scroll position
        if (totalComments > 0)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
            child: Text(
              'Comment $currentPosition of $totalComments',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ),
      ],
    );
  }

  Component _buildStoryHeader() {
    final isFavorited = favoritesService?.isStoryStarred(story.id) ?? false;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Star indicator for favorited stories
              if (isFavorited)
                Text(
                  '★ ',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              Expanded(
                child: Text(
                  story.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Text(
                '${story.score} points',
                style: TextStyle(color: Colors.yellow),
              ),
              Text(' | ', style: TextStyle(color: Colors.grey)),
              Text(story.author, style: TextStyle(color: Colors.green)),
              Text(' | ', style: TextStyle(color: Colors.grey)),
              Text(
                '${story.commentCount} comments',
                style: TextStyle(color: Colors.cyan),
              ),
              if (story.url != null) ...[
                Text(' | ', style: TextStyle(color: Colors.grey)),
                Text(
                  story.url!,
                  style: TextStyle(
                    color: Colors.cyan,
                    fontWeight: FontWeight.dim,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Component _buildParentContext() {
    final parent = parentComment!;
    var text = parent.text;
    if (text.length > 150) {
      text = '${text.substring(0, 150)}...';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
      decoration: BoxDecoration(
        border: BoxBorder(left: BorderSide(color: Colors.yellow)),
      ),
      child: Row(
        children: [
          Text('↩ ', style: TextStyle(color: Colors.grey)),
          Text(
            parent.author,
            style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
          ),
          Text(
            ' (depth $depth)',
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
          ),
          Text(' · ', style: TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ),
        ],
      ),
    );
  }

  /// Helper class to track comment with its depth in tree
  List<(Comment, int)> _flattenComments(
    List<Comment> comments,
    int currentDepth,
  ) {
    final result = <(Comment, int)>[];
    for (final comment in comments) {
      result.add((comment, currentDepth));
      // Skip children if this comment is collapsed
      if (comment.replies.isNotEmpty &&
          !collapsedCommentIds.contains(comment.id)) {
        result.addAll(_flattenComments(comment.replies, currentDepth + 1));
      }
    }
    return result;
  }

  Component _buildCommentsSection() {
    if (isLoadingComments) {
      return Center(
        child: Text(
          'Loading comments...',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    if (comments.isEmpty) {
      final message = depth > 0 ? 'No replies' : 'No comments yet';
      return Center(
        child: Text(message, style: TextStyle(color: Colors.grey)),
      );
    }

    if (treeViewEnabled) {
      // Flatten tree structure and show all comments with indentation
      final flatComments = _flattenComments(comments, 0);
      return ListView.builder(
        controller: scrollController,
        itemCount: flatComments.length,
        itemBuilder: (context, index) {
          final (comment, commentDepth) = flatComments[index];
          final isSelected = index == selectedCommentIndex;
          return _buildComment(comment, isSelected, indentLevel: commentDepth);
        },
      );
    }

    return ListView.builder(
      controller: scrollController,
      itemCount: comments.length,
      itemBuilder: (context, index) {
        final comment = comments[index];
        final isSelected = index == selectedCommentIndex;
        return _buildComment(comment, isSelected);
      },
    );
  }

  Component _buildComment(
    Comment comment,
    bool isSelected, {
    int indentLevel = 0,
  }) {
    // Display full comment text
    var text = comment.text;

    // Replace excessive newlines
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    final hasReplies = comment.replies.isNotEmpty;
    final replyCount = comment.replies.length;
    final isCollapsed = collapsedCommentIds.contains(comment.id);
    final isNew = pollService?.isCommentNew(comment.id) ?? false;

    // Calculate left padding: base (2) + indentation (2 per level)
    final leftPadding = (2 + (indentLevel * 2)).toDouble();

    // Determine depth for HN-style links
    final depth = indentLevel;

    return Container(
      padding: EdgeInsets.only(left: leftPadding, top: 1, right: 1),
      decoration: isSelected
          ? BoxDecoration(color: Color.fromRGB(30, 30, 35)) // Very dark grey
          : isNew
          ? BoxDecoration(color: Colors.blue) // Dim highlight for new comments
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Comment header - HN style (single line)
          Row(
            children: [
              // Selection indicator
              if (isSelected)
                Text(
                  '▶ ',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              // Collapse/expand indicator in tree view
              if (treeViewEnabled && hasReplies) ...[
                Text(
                  isCollapsed ? '[+] ' : '[–] ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightYellow : Colors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
              // Author name
              Text(
                comment.author,
                style: TextStyle(
                  color: isSelected ? Colors.brightGreen : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              // Time
              Text(
                ' ${_formatRelativeTime(comment.time)} ago',
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey,
                  fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
                ),
              ),
              // Separator
              Text(
                ' | ',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.dim,
                ),
              ),
              // Navigation links based on depth (faint with highlighted shortcuts)
              if (depth >= 2 && treeViewEnabled) ...[
                Text(
                  'r',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                Text(
                  'oot',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.dim,
                  ),
                ),
                Text(
                  ' | ',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.dim,
                  ),
                ),
              ],
              if (depth >= 1 && treeViewEnabled) ...[
                Text(
                  'p',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                Text(
                  'arent',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.dim,
                  ),
                ),
                Text(
                  ' | ',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.dim,
                  ),
                ),
              ],
              if (treeViewEnabled) ...[
                Text(
                  'prev(',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.dim,
                  ),
                ),
                Text(
                  'N',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                Text(
                  ')',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.dim,
                  ),
                ),
                Text(
                  ' | ',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.dim,
                  ),
                ),
                Text(
                  'n',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                Text(
                  'ext',
                  style: TextStyle(
                    color: Colors.brightBlack,
                    fontWeight: FontWeight.dim,
                  ),
                ),
              ],
              // Metrics inline if has replies
              if (hasReplies) ...[
                Text(
                  ' [',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                Text(
                  '$replyCount ${replyCount == 1 ? 'reply' : 'replies'}',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                Text(
                  ' · ⊕${comment.treeSize}',
                  style: TextStyle(
                    color: isSelected ? Colors.brightMagenta : Colors.magenta,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                if (comment.lastCommentTime != comment.time) ...[
                  Text(
                    ' · ⌚${_formatRelativeTime(comment.lastCommentTime)}',
                    style: TextStyle(
                      color: isSelected ? Colors.brightYellow : Colors.yellow,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
                Text(
                  ']',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ],
            ],
          ),
          // Comment text
          Container(
            child: Text(
              text,
              style: TextStyle(
                color: isSelected ? Colors.white : Color.defaultColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
