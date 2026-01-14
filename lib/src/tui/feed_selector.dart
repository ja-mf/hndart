import 'package:nocterm/nocterm.dart';

import '../api/hn_client.dart';
import '../models/freshrss_models.dart';

class FeedSelector extends StatelessComponent {
  final FeedSource currentSource;
  final FeedType? currentHnFeed;
  final FreshRSSTag? currentFreshRssCategory;
  final List<FreshRSSTag> freshrssCategories;

  final void Function(FeedSource) onSourceSelected;
  final void Function(FeedType) onHnFeedSelected;
  final void Function(FreshRSSTag) onFreshRssCategorySelected;

  final bool isSearchActive;

  const FeedSelector({
    required this.currentSource,
    this.currentHnFeed,
    this.currentFreshRssCategory,
    required this.freshrssCategories,
    required this.onSourceSelected,
    required this.onHnFeedSelected,
    required this.onFreshRssCategorySelected,
    this.isSearchActive = false,
  });

  String _hnFeedLabel(FeedType feed) {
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [_buildSourceRow(), _buildCategoryRow()],
    );
  }

  Component _buildSourceRow() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1),
      child: Row(
        children: [
          _buildSourceTab(FeedSource.hn, 'Hacker News'),
          _buildSourceTab(FeedSource.freshrss, 'FreshRSS'),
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

  Component _buildCategoryRow() {
    if (isSearchActive) return SizedBox(height: 0);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1),
      child: Row(
        children: [
          if (currentSource == FeedSource.hn)
            ...FeedType.values.map((feed) => _buildHnTab(feed))
          else
            ...freshrssCategories
                .take(9)
                .map((cat) => _buildFreshRssCategoryTab(cat)),
        ],
      ),
    );
  }

  Component _buildSourceTab(FeedSource source, String label) {
    final isActive = currentSource == source;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1),
      child: Text(
        '[$label]',
        style: TextStyle(
          color: isActive ? Colors.brightYellow : Colors.grey,
          fontWeight: isActive ? FontWeight.bold : FontWeight.dim,
          decoration: isActive ? TextDecoration.underline : TextDecoration.none,
        ),
      ),
    );
  }

  Component _buildHnTab(FeedType feed) {
    final isActive =
        currentSource == FeedSource.hn &&
        feed == currentHnFeed &&
        !isSearchActive;
    final label = _hnFeedLabel(feed);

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

  Component _buildFreshRssCategoryTab(FreshRSSTag category) {
    final isActive =
        currentSource == FeedSource.freshrss &&
        category.id == currentFreshRssCategory?.id &&
        !isSearchActive;

    // Get the index (1-9) for the number key shortcut
    final index = freshrssCategories.indexOf(category);
    final numberLabel = index < 9 ? '${index + 1}:' : '';

    // Shorten category label to fit in tab (max 10 chars after number label)
    var label = category.label;
    final maxLength = numberLabel.isEmpty ? 12 : 10;
    if (label.length > maxLength) {
      label = '${label.substring(0, maxLength - 2)}..';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 1),
      child: Text(
        '[$numberLabel$label]',
        style: TextStyle(
          color: isActive ? Colors.yellow : Colors.grey,
          fontWeight: isActive ? FontWeight.bold : FontWeight.dim,
        ),
      ),
    );
  }
}
