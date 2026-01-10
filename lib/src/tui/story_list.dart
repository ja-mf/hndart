import 'package:nocterm/nocterm.dart';

import '../models/story.dart';

class StoryList extends StatelessComponent {
  final List<Story> stories;
  final int selectedIndex;
  final bool isLoading;
  final ScrollController? scrollController;

  const StoryList({
    required this.stories,
    required this.selectedIndex,
    required this.isLoading,
    this.scrollController,
  });

  String _formatRelativeTime(int unixTimestamp) {
    final now = DateTime.now();
    final storyTime = DateTime.fromMillisecondsSinceEpoch(unixTimestamp * 1000);
    final diff = now.difference(storyTime);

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

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 1),
          decoration: isSelected
              ? BoxDecoration(color: Colors.brightBlack)
              : null,
          child: Row(
            children: [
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
              SizedBox(
                width: 5,
                child: Text(
                  '${story.score}',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.yellow,
                  ),
                ),
              ),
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
              SizedBox(
                width: 8,
                child: Text(
                  '${story.commentCount}c',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.cyan,
                    fontWeight: isSelected ? FontWeight.normal : FontWeight.dim,
                  ),
                ),
              ),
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
