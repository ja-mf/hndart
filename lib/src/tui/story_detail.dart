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
  final bool treeViewEnabled;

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
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            story.title,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                  style:
                      TextStyle(color: Colors.cyan, fontWeight: FontWeight.dim),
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
  List<(Comment, int)> _flattenComments(List<Comment> comments, int currentDepth) {
    final result = <(Comment, int)>[];
    for (final comment in comments) {
      result.add((comment, currentDepth));
      if (comment.replies.isNotEmpty) {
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

    // Only show story text at top level (depth == 0) and if text exists
    final showStoryText = depth == 0 && story.text != null && story.text!.isNotEmpty;
    
    if (comments.isEmpty && !showStoryText) {
      final message = depth > 0 ? 'No replies' : 'No comments yet';
      return Center(
        child: Text(message, style: TextStyle(color: Colors.grey)),
      );
    }

    if (treeViewEnabled) {
      // Flatten tree structure and show all comments with indentation
      final flatComments = _flattenComments(comments, 0);
      final itemCount = showStoryText ? flatComments.length + 1 : flatComments.length;
      
      return ListView.builder(
        controller: scrollController,
        itemCount: itemCount,
        itemBuilder: (context, index) {
          // First item is story text if present
          if (showStoryText && index == 0) {
            return _buildStoryText();
          }
          
          // Adjust index for comments
          final commentIndex = showStoryText ? index - 1 : index;
          final (comment, commentDepth) = flatComments[commentIndex];
          final isSelected = commentIndex == selectedCommentIndex;
          return _buildComment(comment, isSelected, indentLevel: commentDepth);
        },
      );
    }

    final itemCount = showStoryText ? comments.length + 1 : comments.length;
    
    return ListView.builder(
      controller: scrollController,
      itemCount: itemCount,
      itemBuilder: (context, index) {
        // First item is story text if present
        if (showStoryText && index == 0) {
          return _buildStoryText();
        }
        
        // Adjust index for comments
        final commentIndex = showStoryText ? index - 1 : index;
        final comment = comments[commentIndex];
        final isSelected = commentIndex == selectedCommentIndex;
        return _buildComment(comment, isSelected);
      },
    );
  }
  
  Component _buildStoryText() {
    if (story.text == null) return SizedBox(height: 0);
    
    // Decode HTML entities
    var text = story.text!
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#x2F;', '/')
        .replaceAll('<p>', '\n\n')
        .replaceAll('</p>', '')
        .replaceAll('<i>', '')
        .replaceAll('</i>', '')
        .replaceAll('<pre><code>', '\n')
        .replaceAll('</code></pre>', '\n')
        .replaceAll('<a href="', '[')
        .replaceAll('" rel="nofollow">', '] ')
        .replaceAll('</a>', '');
    
    // Remove excessive newlines
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    text = text.trim();
    
    return Container(
      padding: EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.black),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '📝 ${story.author}',
            style: TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 1),
          Text(
            text,
            style: TextStyle(color: Colors.white),
          ),
          SizedBox(height: 1),
          Text(
            '─' * 78,
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
          ),
        ],
      ),
    );
  }

  Component _buildComment(Comment comment, bool isSelected, {int indentLevel = 0}) {
    // Display full comment text
    var text = comment.text;

    // Replace excessive newlines
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    final hasReplies = comment.replies.isNotEmpty;
    final replyCount = comment.replies.length;

    // Calculate left padding: base (2) + indentation (2 per level)
    final leftPadding = (2 + (indentLevel * 2)).toDouble();

    return Container(
      padding: EdgeInsets.only(left: leftPadding, top: 1, right: 1),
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
