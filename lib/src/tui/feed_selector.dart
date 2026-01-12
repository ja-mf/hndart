import 'package:nocterm/nocterm.dart';

import '../api/hn_client.dart';

class FeedSelector extends StatelessComponent {
  final FeedType currentFeed;
  final void Function(FeedType) onFeedSelected;
  final bool isSearchActive;

  const FeedSelector({
    required this.currentFeed,
    required this.onFeedSelected,
    this.isSearchActive = false,
  });

  String _feedLabel(FeedType feed) {
    return switch (feed) {
      FeedType.top => '1:Top',
      FeedType.newest => '2:New',
      FeedType.best => '3:Best',
      FeedType.ask => '4:Ask',
      FeedType.show => '5:Show',
      FeedType.favorites => '6:★Fav',
    };
  }

  @override
  Component build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1, vertical: 0),
      child: Row(
        children: [
          ...FeedType.values.map((feed) => _buildTab(feed)),
          Spacer(),
          if (isSearchActive)
            Text(
              '[Search]',
              style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }

  Component _buildTab(FeedType feed) {
    final isActive = feed == currentFeed && !isSearchActive;
    final label = _feedLabel(feed);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1),
      child: Text(
        '[$label]',
        style: TextStyle(
          color: isActive ? Colors.yellow : Colors.grey,
          fontWeight: isActive ? FontWeight.bold : FontWeight.dim,
        ),
      ),
    );
  }
}
