import 'package:nocterm/nocterm.dart';

import '../models/story.dart';
import '../services/poll_service.dart';
import '../services/markdown_favorites_service.dart';

class StoryList extends StatelessComponent {
  final List<Story> stories;
  final int selectedIndex;
  final bool isLoading;
  final ScrollController? scrollController;
  final PollService? pollService;
  final MarkdownFavoritesService? favoritesService;

  const StoryList({
    required this.stories,
    required this.selectedIndex,
    required this.isLoading,
    this.scrollController,
    this.pollService,
    this.favoritesService,
  });

  String _formatRelativeTime(int unixTimestamp) {
    final now = DateTime.now();
    final storyTime = DateTime.fromMillisecondsSinceEpoch(unixTimestamp * 1000);
    final diff = now.difference(storyTime);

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

  /// Check if story is "hot" (high score + recent)
  bool _isHot(Story story) {
    final now = DateTime.now();
    final storyTime = DateTime.fromMillisecondsSinceEpoch(story.time * 1000);
    final hoursSincePost = now.difference(storyTime).inHours;

    // Hot if: posted in last 12 hours with 50+ score, or last 24h with 100+ score
    return (hoursSincePost <= 12 && story.score >= 50) ||
        (hoursSincePost <= 24 && story.score >= 100);
  }

  /// Check if story has high engagement (lots of comments)
  bool _hasHighEngagement(Story story) {
    return story.commentCount >= 50;
  }

  @override
  Component build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: Text('Loading stories...', style: TextStyle(color: Colors.grey)),
      );
    }

    if (stories.isEmpty) {
      return Center(
        child: Text('No stories found', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      controller: scrollController,
      itemCount: stories.length,
      itemBuilder: (context, index) {
        final story = stories[index];
        final isSelected = index == selectedIndex;

        final hot = _isHot(story);
        final highEngagement = _hasHighEngagement(story);
        final isNew = pollService?.isStoryNew(story.id) ?? false;
        final isUpdated = pollService?.isStoryUpdated(story.id) ?? false;
        final isFavorited = favoritesService?.isStoryStarred(story.id) ?? false;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 1),
          decoration: isSelected
              ? BoxDecoration(color: Color.fromRGB(0, 70, 100))
              : null,
          child: Row(
            children: [
              // Star indicator for favorited stories
              if (isFavorited)
                Text(
                  '★ ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightYellow : Colors.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              // Update indicator (↻ for updated stories)
              if (isUpdated && !isNew)
                Text(
                  '↻ ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                  ),
                ),
              // New indicator for new stories
              if (isNew)
                Text(
                  '• ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightGreen : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              // Hot indicator (up arrow instead of fire)
              if (hot)
                Text(
                  '↑ ',
                  style: TextStyle(
                    color: isSelected ? Colors.brightRed : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              // Score or Feed Name (for RSS items)
              if (story.sourceFeed != null)
                SizedBox(
                  width: 20,
                  child: Text(
                    story.sourceFeed!.length > 20
                        ? '${story.sourceFeed!.substring(0, 17)}...'
                        : story.sourceFeed!,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.grey,
                      fontWeight: isSelected
                          ? FontWeight.normal
                          : FontWeight.dim,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                SizedBox(
                  width: hot || isFavorited || isNew || isUpdated ? 4 : 5,
                  child: Text(
                    '${story.score}',
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (hot ? Colors.brightYellow : Colors.yellow),
                      fontWeight: hot ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              // Feed Name (for RSS items) shown in fixed-width column
              // Title
              Expanded(
                child: Text(
                  story.title,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Color.defaultColor,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ),
              // High engagement indicator
              if (highEngagement && story.sourceFeed == null)
                Text(
                  '💬',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                  ),
                ),
              // Comment count (only for HN stories, not RSS)
              if (story.sourceFeed == null)
                SizedBox(
                  width: highEngagement ? 7 : 8,
                  child: Text(
                    '${story.commentCount}c',
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.cyan,
                      fontWeight: isSelected
                          ? FontWeight.normal
                          : FontWeight.dim,
                    ),
                  ),
                ),
              // Time
              SizedBox(
                width: 5,
                child: Text(
                  _formatRelativeTime(story.time),
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey,
                    fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
