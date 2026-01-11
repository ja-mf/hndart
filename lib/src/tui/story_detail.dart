import 'package:nocterm/nocterm.dart';

import '../models/comment.dart';
import '../models/story.dart';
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

  const StoryDetail({
    required this.story,
    required this.comments,
    required this.selectedCommentIndex,
    required this.isLoadingComments,
    required this.depth,
    this.parentComment,
    this.scrollController,
    required this.sortMode,
  });

  String _formatRelativeTime(int unixTimestamp) {
    final now = DateTime.now();
    final time = DateTime.fromMillisecondsSinceEpoch(unixTimestamp * 1000);
    final diff = now.difference(time);

    if (diff.inDays > 0) {
      return '${diff.inDays}d';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m';
    } else {
      return 'now';
    }
  }

  /// Generate sort info text based on current sort mode
  String _getSortInfo(Comment comment) {
    switch (sortMode) {
      case CommentSortMode.none:
        return '';
      case CommentSortMode.replies:
        return '↑${comment.replies.length}';
      case CommentSortMode.treeSize:
        final size = comment.treeSize;
        return '⊕$size';
      case CommentSortMode.date:
        return _formatRelativeTime(comment.time);
      case CommentSortMode.lastActivity:
        return '⌚${_formatRelativeTime(comment.lastCommentTime)}';
    }
  }

  @override
  Component build(BuildContext context) {
    // Build header content based on depth
    // Show story header at depth 0, or parent context when drilling into replies
    final headerContent = (depth == 0 || parentComment == null)
        ? _buildStoryHeader()
        : _buildParentContext();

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
      ],
    );
  }

  Component _buildStoryHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            story.title,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 1),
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
            ],
          ),
          if (story.url != null) ...[
            SizedBox(height: 1),
            Text(
              story.url!,
              style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.dim),
            ),
          ],
        ],
      ),
    );
  }

  Component _buildParentContext() {
    final parent = parentComment!;
    var text = parent.text;
    if (text.length > 200) {
      text = '${text.substring(0, 200)}...';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      decoration: BoxDecoration(
        border: BoxBorder(left: BorderSide(color: Colors.yellow)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('↩ Replying to ', style: TextStyle(color: Colors.grey)),
              Text(
                parent.author,
                style: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                ' (depth $depth)',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.dim,
                ),
              ),
            ],
          ),
          Container(
            padding: EdgeInsets.only(left: 2),
            child: Text(
              text,
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ),
        ],
      ),
    );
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

  Component _buildComment(Comment comment, bool isSelected) {
    // Truncate long comments
    var text = comment.text;
    if (text.length > 500) {
      text = '${text.substring(0, 500)}...';
    }

    // Replace excessive newlines
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    final hasReplies = comment.replies.isNotEmpty;
    final replyCount = comment.replies.length;

    return Container(
      padding: EdgeInsets.only(left: 2, top: 1, right: 1),
      decoration: isSelected ? BoxDecoration(color: Colors.brightBlack) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Comment header
          Row(
            children: [
              // Sort info (if active)
              if (sortMode != CommentSortMode.none) ...[
                Text(
                  '${_getSortInfo(comment)} ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightYellow : Colors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
              Text(
                comment.author,
                style: TextStyle(
                  color: isSelected ? Colors.brightGreen : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                ' ${_formatRelativeTime(comment.time)}',
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey,
                  fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
                ),
              ),
              if (hasReplies) ...[
                Text('  ', style: TextStyle(color: Colors.grey)),
                Text(
                  '[$replyCount ${replyCount == 1 ? 'reply' : 'replies'}',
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
