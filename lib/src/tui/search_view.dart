import 'package:nocterm/nocterm.dart';

import '../models/story.dart';
import 'story_list.dart';

class SearchView extends StatefulComponent {
  final String query;
  final List<Story> results;
  final int selectedIndex;
  final bool isLoading;
  final void Function(String) onSearch;

  const SearchView({
    required this.query,
    required this.results,
    required this.selectedIndex,
    required this.isLoading,
    required this.onSearch,
  });

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  late TextEditingController _controller;
  bool _showInput = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: component.query);
    _showInput = component.query.isEmpty;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitSearch() {
    if (_controller.text.trim().isNotEmpty) {
      setState(() => _showInput = false);
      component.onSearch(_controller.text.trim());
    }
  }

  @override
  Component build(BuildContext context) {
    return Column(
      children: [
        _buildSearchInput(),
        SizedBox(height: 1),
        Expanded(child: _buildResults()),
      ],
    );
  }

  Component _buildSearchInput() {
    if (!_showInput && component.query.isNotEmpty) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          children: [
            Text('Search: ', style: TextStyle(color: Colors.grey)),
            Text(
              component.query,
              style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Text('Search: ', style: TextStyle(color: Colors.yellow)),
          Expanded(
            child: TextField(
              controller: _controller,
              focused: true,
              placeholder: 'Type query and press Enter...',
              onSubmitted: (_) => _submitSearch(),
            ),
          ),
        ],
      ),
    );
  }

  Component _buildResults() {
    if (component.isLoading) {
      return Center(
        child: Text('Searching...', style: TextStyle(color: Colors.grey)),
      );
    }

    if (component.query.isEmpty) {
      return Center(
        child: Text(
          'Enter a search query',
          style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
        ),
      );
    }

    if (component.results.isEmpty) {
      return Center(
        child: Text(
          'No results found for "${component.query}"',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return StoryList(
      stories: component.results,
      selectedIndex: component.selectedIndex,
      isLoading: false,
    );
  }
}
