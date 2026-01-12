import 'package:nocterm/nocterm.dart';

import '../models/story.dart';
import '../services/poll_service.dart';

class StoryList extends StatelessComponent {
  final List<Story> stories;
  final int selectedIndex;
  final bool isLoading;
  final ScrollController? scrollController;
  final PollService? pollService;

  const StoryList({
    required this.stories,
    required this.selectedIndex,
    required this.isLoading,
    this.scrollController,
    this.pollService,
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

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 1),
          decoration: isSelected
              ? BoxDecoration(color: Colors.brightBlack)
              : (isNew || isUpdated)
                  ? BoxDecoration(color: Colors.blue) // Dim highlight for new/updated stories
                  : null,
          child: Row(
            children: [
              // Index
              SizedBox(
                width: 4,
                child: Text(
                  '${index + 1}.',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.yellow,
                    fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
                  ),
                ),
              ),
              // Hot indicator
              if (hot)
                Text(
                  '🔥',
                  style: TextStyle(
                    color: isSelected ? Colors.brightRed : Colors.red,
                  ),
                ),
              // Score
              SizedBox(
                width: hot ? 4 : 5,
                child: Text(
                  '${story.score}',
                  style: TextStyle(
                    color: isSelected ? Colors.white : (hot ? Colors.brightYellow : Colors.yellow),
                    fontWeight: hot ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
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
              if (highEngagement)
                Text(
                  '💬',
                  style: TextStyle(
                    color: isSelected ? Colors.brightCyan : Colors.cyan,
                  ),
                ),
              // Comment count
              SizedBox(
                width: highEngagement ? 7 : 8,
                child: Text(
                  '${story.commentCount}c',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.cyan,
                    fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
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
