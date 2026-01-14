import 'dart:io';

import 'package:nocterm/nocterm.dart';

import '../api/hn_client.dart';
import '../models/comment.dart';
import '../models/extracted_article.dart';
import '../models/story.dart';
import '../services/article_extractor.dart';
import '../services/poll_service.dart';
import '../services/simple_nvim_preview.dart';
import '../services/freshrss_service.dart';
import '../services/favorites_service.dart';
import 'article_preview.dart';
import 'feed_selector.dart';
import 'search_view.dart';
import 'story_detail.dart';
import 'story_list.dart';

import '../models/freshrss_models.dart';

enum AppView { list, detail, search, preview }

enum PreviewLayout { full, split }

enum CommentSortMode {
  none, // Default: no sorting (API order)
  replies, // Sort by direct reply count
  treeSize, // Sort by total descendants
  date, // Sort by comment date (newest first)
  lastActivity, // Sort by last comment in tree (most recent first)
}

enum StorySortMode {
  none, // Default: feed order
  score, // Sort by points/score (highest first)
  comments, // Sort by comment count (most first)
  date, // Sort by date (newest first)
}

class HnApp extends StatefulComponent {
  @override
  State<HnApp> createState() => _HnAppState();
}

/// Represents a level in the comment navigation stack
class CommentLevel {
  final List<Comment> comments;
  final int selectedIndex;
  final Comment? parentComment; // null for top-level

  CommentLevel({
    required this.comments,
    this.selectedIndex = 0,
    this.parentComment,
  });

  CommentLevel copyWith({int? selectedIndex}) {
    return CommentLevel(
      comments: comments,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      parentComment: parentComment,
    );
  }
}

class _HnAppState extends State<HnApp> {
  final HnClient _client = HnClient();
  AppView _currentView = AppView.list;

  // Navigation state
  FeedSource _currentSource = FeedSource.hn;
  FeedType _currentHnFeed = FeedType.top;
  FreshRSSTag? _currentFreshRssCategory;

  // FreshRSS Data
  List<FreshRSSTag> _freshrssCategories = [];

  List<Story> _stories = [];
  List<Story> _searchResults = [];
  int _selectedIndex = 0;
  bool _isLoading = true;
  String _searchQuery = '';
  Story? _selectedStory;
  StorySortMode _storySortMode = StorySortMode.none;
  bool _showStorySortDialog = false;
  int _selectedStorySortOption = 0;

  // FreshRSS service for best-effort sync
  FreshRSSService? _freshRSSService;

  // Local favorites storage (source of truth)
  late final FavoritesService _favoritesService;

  // Comment state for detail view - hierarchical navigation
  List<CommentLevel> _commentStack = [];
  bool _isLoadingComments = true;
  CommentSortMode _commentSortMode = CommentSortMode.none;
  bool _showSortDialog = false;
  int _selectedSortOption = 0; // Selected option in sort dialog
  bool _treeViewEnabled = false; // Toggle for tree view with indentation
  Set<int> _collapsedCommentIds = {}; // Track collapsed comments in tree view
  final ScrollController _commentScrollController = ScrollController();
  final ScrollController _storyScrollController = ScrollController();

  // Article preview state
  final ArticleExtractor _articleExtractor = ArticleExtractor();
  ExtractedArticle? _extractedArticle;
  bool _isLoadingArticle = false;
  AppView? _previousView; // To return to previous view
  PreviewLayout _previewLayout = PreviewLayout.split; // Default to split view
  bool _previewPanelFocused = false; // Which panel has focus in split mode
  final ScrollController _previewScrollController = ScrollController();

  // Polling service for new/updated content
  late final PollService _pollService;

  // Simple nvim preview service
  late final SimpleNvimPreview _nvimPreview;

  @override
  void initState() {
    super.initState();
    _pollService = PollService(_client);
    _pollService.startPolling(() => setState(() {}));
    _nvimPreview = SimpleNvimPreview();
    _favoritesService = FavoritesService();

    // Initialize services and load data
    _initializeServices();
  }

  /// Initialize FreshRSS and Favorites services
  Future<void> _initializeServices() async {
    // Initialize local favorites DB
    await _favoritesService.init();

    // Initialize FreshRSS if credentials are available
    final freshRSSUrl =
        Platform.environment['FRESHRSS_URL'] ?? 'http://bugger:8080';
    final freshRSSUser = Platform.environment['FRESHRSS_USER'] ?? 'jam';
    final freshRSSPass = Platform.environment['FRESHRSS_PASS'] ?? 'mongoose';

    _freshRSSService = FreshRSSService(
      baseUrl: freshRSSUrl,
      username: freshRSSUser,
      password: freshRSSPass,
    );

    // Load FreshRSS categories/tags
    try {
      final tags = await _freshRSSService!.fetchTags();

      // Add synthetic Favorites category at the beginning
      final favoritesTag = FreshRSSTag(
        id: 'user/-/state/com.google/starred',
        label: 'Favorites',
      );
      final allTags = [favoritesTag, ...tags];

      setState(() {
        _freshrssCategories = allTags;
        if (allTags.isNotEmpty) {
          _currentFreshRssCategory = allTags.first;
        }
      });
      // Debug logging
      print(
        'FreshRSS: Loaded ${allTags.length} categories (including Favorites)',
      );
      for (final tag in allTags) {
        print('  - ${tag.label} (${tag.id})');
      }
    } catch (e) {
      // Log FreshRSS errors for debugging
      print('FreshRSS Error: $e');
    }

    // One-time migration: Import FreshRSS stars to local DB
    try {
      final freshRSSFavorites = await _freshRSSService!.fetchStarredItems();
      for (final fav in freshRSSFavorites) {
        await _favoritesService.importFromFreshRSS(
          storyId: fav.storyId,
          title: fav.title,
          url: fav.url,
          author: fav.author,
          points: fav.points,
          commentCount: fav.commentCount,
          timestamp: fav.timestamp,
        );
      }
    } catch (e) {
      // Silently ignore errors during migration
    }

    _loadStories();
  }

  @override
  void dispose() {
    _pollService.dispose();
    _nvimPreview.dispose();
    _favoritesService.dispose();
    _client.close();
    _commentScrollController.dispose();
    _storyScrollController.dispose();
    _previewScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadStories() async {
    setState(() {
      _isLoading = true;
      _stories = [];
      _selectedIndex = 0;
    });
    // Reset scroll position for new feed
    _storyScrollController.jumpTo(0);

    // Try to sync pending favorites to FreshRSS on every feed refresh
    if (_freshRSSService != null) {
      try {
        final pendingIds = _favoritesService.getPendingSyncIds();
        if (pendingIds.isNotEmpty) {
          final syncedIds = await _freshRSSService!.syncStoriesToFreshRSS(
            pendingIds,
          );
          // Mark successfully synced stories
          for (final storyId in syncedIds) {
            await _favoritesService.markAsSynced(storyId);
          }
        }
      } catch (e) {
        // Silently fail - sync is best-effort
      }
    }

    if (_currentSource == FeedSource.hn) {
      List<int> ids;
      if (_currentHnFeed == FeedType.favorites) {
        // Load favorites from local DB
        try {
          final favorites = await _favoritesService.getAllFavorites();
          ids = favorites.map((f) => f['story_id'] as int).toList();
        } catch (e) {
          // Failed to load favorites, show empty list
          setState(() {
            _stories = [];
            _isLoading = false;
          });
          return;
        }
      } else {
        ids = await _client.fetchStoryIdsForFeed(_currentHnFeed);
        ids = ids.take(75).toList();
      }

      final stories = await _client.fetchStories(ids);
      final sortedStories = _sortStories(stories);

      setState(() {
        _stories = sortedStories;
        _isLoading = false;
      });

      // Mark stories as seen after loading
      _pollService.markStoriesAsSeen(_stories);
    } else {
      // FreshRSS Source
      if (_currentFreshRssCategory == null) {
        setState(() {
          _stories = [];
          _isLoading = false;
        });
        return;
      }

      try {
        final items = await _freshRSSService!.fetchStreamContents(
          _currentFreshRssCategory!.id,
        );
        final stories = items.map((i) => Story.fromFreshRSS(i)).toList();
        final sortedStories = _sortStories(stories);

        setState(() {
          _stories = sortedStories;
          _isLoading = false;
        });
      } catch (e) {
        setState(() {
          _stories = [];
          _isLoading = false;
        });
      }
    }
  }

  void _switchSource(FeedSource source) {
    if (source != _currentSource) {
      setState(() {
        _currentSource = source;
      });
      _loadStories();
    }
  }

  void _switchHnFeed(FeedType feed) {
    if (feed != _currentHnFeed || _currentSource != FeedSource.hn) {
      setState(() {
        _currentSource = FeedSource.hn;
        _currentHnFeed = feed;
      });
      _loadStories();
    }
  }

  void _switchFreshRssCategory(FreshRSSTag category) {
    setState(() {
      _currentSource = FeedSource.freshrss;
      _currentFreshRssCategory = category;
      _selectedIndex = 0;
    });
    _loadStories();
  }

  /// Sort a list of stories based on current sort mode
  List<Story> _sortStories(List<Story> stories) {
    if (_storySortMode == StorySortMode.none) {
      return stories;
    }

    final sorted = List<Story>.from(stories);

    switch (_storySortMode) {
      case StorySortMode.score:
        sorted.sort((a, b) => b.score.compareTo(a.score));
        break;
      case StorySortMode.comments:
        sorted.sort((a, b) => b.commentCount.compareTo(a.commentCount));
        break;
      case StorySortMode.date:
        sorted.sort((a, b) => b.time.compareTo(a.time));
        break;
      case StorySortMode.none:
        break;
    }

    return sorted;
  }

  Future<void> _loadComments(Story story) async {
    setState(() {
      _isLoadingComments = true;
      _commentStack = [];
      _collapsedCommentIds.clear(); // Clear collapsed state for new story
    });
    // Reset scroll position for new story
    _commentScrollController.jumpTo(0);

    final comments = await _client.fetchCommentsForStory(
      story,
      maxDepth: 4,
      maxComments: 50,
    );

    final sortedComments = _sortComments(comments);

    setState(() {
      _commentStack = [
        CommentLevel(comments: sortedComments, selectedIndex: 0),
      ];
      _isLoadingComments = false;
    });

    // Mark comments as seen after loading
    _pollService.markCommentsAsSeen(sortedComments);
  }

  void _enterDetailView(Story story) {
    setState(() {
      _selectedStory = story;
      _currentView = AppView.detail;
      _commentStack = [];
      _isLoadingComments = true;
    });
    _loadComments(story);
  }

  /// Load preview for current story (split mode navigation)
  Future<void> _loadPreviewForCurrentStory() async {
    if (_selectedStory == null || _selectedStory!.url == null) {
      return;
    }

    setState(() {
      _isLoadingArticle = true;
      _extractedArticle = null;
    });
    _previewScrollController.jumpTo(0);

    // Extract article in background
    final article = await _articleExtractor.extract(_selectedStory!.url!);

    setState(() {
      _extractedArticle = article;
      _isLoadingArticle = false;
    });
  }

  /// Enter article preview mode
  Future<void> _enterPreviewMode() async {
    if (_selectedStory == null || _selectedStory!.url == null) {
      return; // Can't preview stories without URLs
    }

    setState(() {
      _previousView = _currentView;
      _currentView = AppView.preview;
      _isLoadingArticle = true;
      _extractedArticle = null;
      _previewPanelFocused = false; // Start with left panel focused
    });
    _previewScrollController.jumpTo(0);

    // Extract article in background
    final article = await _articleExtractor.extract(_selectedStory!.url!);

    setState(() {
      _extractedArticle = article;
      _isLoadingArticle = false;
    });
  }

  /// Exit article preview mode
  void _exitPreviewMode() {
    setState(() {
      _currentView = _previousView ?? AppView.detail;
      _previousView = null;
      _extractedArticle = null;
    });
  }

  /// Open current story article in nvim (tmux split)
  Future<void> _openArticleInNvim() async {
    if (_selectedStory == null || _selectedStory!.url == null) return;

    // Extract article content
    final article = await _articleExtractor.extract(_selectedStory!.url!);

    if (!article.success) {
      // If extraction failed, just show error
      await _nvimPreview.openInNvim(
        _selectedStory!.title,
        'Error extracting article: ${article.error ?? "Unknown error"}',
      );
      return;
    }

    final content = StringBuffer();

    // Add metadata
    content.writeln('**URL:** ${_selectedStory!.url}');
    content.writeln();
    content.writeln('---');
    content.writeln();

    // Add article markdown content
    content.writeln(article.markdown);

    await _nvimPreview.openInNvim(_selectedStory!.title, content.toString());
  }

  /// Toggle favorite status of a story
  Future<void> _toggleFavorite(Story story) async {
    final isStarred = _favoritesService.isStoryStarred(story.id);

    if (isStarred) {
      // Unstar: remove from local DB
      await _favoritesService.unstarStory(story.id);

      // Try to unstar in FreshRSS (best-effort)
      if (_freshRSSService != null) {
        if (story.freshRSSItemId != null) {
          // FreshRSS item: use direct item ID
          _freshRSSService!.unstarRSSItem(story.freshRSSItemId!);
        } else {
          // HN story: use legacy method
          _freshRSSService!.unstarStory(story.id);
        }
      }

      // If we're in the favorites feed, remove from current list
      if ((_currentSource == FeedSource.hn &&
              _currentHnFeed == FeedType.favorites) ||
          (_currentSource == FeedSource.freshrss &&
              _currentFreshRssCategory?.id ==
                  'user/-/state/com.google/starred')) {
        setState(() {
          _stories = _stories.where((s) => s.id != story.id).toList();
          if (_selectedIndex >= _stories.length && _stories.isNotEmpty) {
            _selectedIndex = _stories.length - 1;
          }
        });
      } else {
        setState(() {});
      }
    } else {
      // Star: add to local DB
      await _favoritesService.starStory(
        storyId: story.id,
        title: story.title,
        url: story.url,
        author: story.author,
        points: story.score,
        commentCount: story.commentCount,
        timestamp: story.time,
      );

      // Try to star in FreshRSS (best-effort, async in background)
      if (_freshRSSService != null) {
        if (story.freshRSSItemId != null) {
          // FreshRSS item: use direct item ID
          _freshRSSService!.starRSSItem(story.freshRSSItemId!).then((success) {
            if (success) {
              _favoritesService.markAsSynced(story.id);
            }
          });
        } else {
          // HN story: use legacy method
          _freshRSSService!.starStory(story.id).then((success) {
            if (success) {
              _favoritesService.markAsSynced(story.id);
            }
          });
        }
      }

      setState(() {});
    }
  }

  /// Toggle preview layout (full/split)
  void _togglePreviewLayout() {
    setState(() {
      _previewLayout = _previewLayout == PreviewLayout.full
          ? PreviewLayout.split
          : PreviewLayout.full;
    });
  }

  /// Get current comment level
  CommentLevel? get _currentLevel =>
      _commentStack.isNotEmpty ? _commentStack.last : null;

  /// Get currently selected comment
  Comment? get _selectedComment {
    final level = _currentLevel;
    if (level == null || level.comments.isEmpty) return null;

    if (_treeViewEnabled) {
      // In tree view, flatten and get by index
      final flatComments = _flattenCommentsForTreeView(level.comments);
      if (level.selectedIndex >= 0 &&
          level.selectedIndex < flatComments.length) {
        return flatComments[level.selectedIndex].$1;
      }
      return null;
    }

    return level.comments[level.selectedIndex];
  }

  /// Flatten comments for tree view (respecting collapsed state)
  List<(Comment, int)> _flattenCommentsForTreeView(
    List<Comment> comments, [
    int depth = 0,
  ]) {
    final result = <(Comment, int)>[];
    for (final comment in comments) {
      result.add((comment, depth));
      if (comment.replies.isNotEmpty &&
          !_collapsedCommentIds.contains(comment.id)) {
        result.addAll(_flattenCommentsForTreeView(comment.replies, depth + 1));
      }
    }
    return result;
  }

  /// Toggle collapse state of selected comment
  void _toggleCollapseComment() {
    final comment = _selectedComment;
    if (comment == null || comment.replies.isEmpty) return;

    setState(() {
      if (_collapsedCommentIds.contains(comment.id)) {
        _collapsedCommentIds.remove(comment.id);
      } else {
        _collapsedCommentIds.add(comment.id);
      }
    });
  }

  /// Collect all comment IDs from a list recursively
  Set<int> _collectAllCommentIds(List<Comment> comments) {
    final ids = <int>{};
    for (final comment in comments) {
      ids.add(comment.id);
      if (comment.replies.isNotEmpty) {
        ids.addAll(_collectAllCommentIds(comment.replies));
      }
    }
    return ids;
  }

  /// Expand all comments in tree view
  void _expandAll() {
    setState(() {
      _collapsedCommentIds.clear();
    });
  }

  /// Collapse all comments in tree view
  void _collapseAll() {
    final level = _currentLevel;
    if (level == null) return;

    setState(() {
      // Collect all comment IDs that have replies
      final allIds = _collectAllCommentIds(level.comments);
      final idsWithReplies = allIds.where((id) {
        // Find comment by ID and check if it has replies
        Comment? findComment(List<Comment> comments, int targetId) {
          for (final comment in comments) {
            if (comment.id == targetId) return comment;
            final found = findComment(comment.replies, targetId);
            if (found != null) return found;
          }
          return null;
        }

        final comment = findComment(level.comments, id);
        return comment != null && comment.replies.isNotEmpty;
      }).toSet();

      _collapsedCommentIds = idsWithReplies;
    });
  }

  /// Sort a list of comments based on current sort mode
  List<Comment> _sortComments(List<Comment> comments) {
    if (_commentSortMode == CommentSortMode.none) {
      return comments;
    }

    final sorted = List<Comment>.from(comments);

    switch (_commentSortMode) {
      case CommentSortMode.replies:
        sorted.sort((a, b) => b.replies.length.compareTo(a.replies.length));
        break;
      case CommentSortMode.treeSize:
        sorted.sort((a, b) => b.treeSize.compareTo(a.treeSize));
        break;
      case CommentSortMode.date:
        sorted.sort((a, b) => b.time.compareTo(a.time));
        break;
      case CommentSortMode.lastActivity:
        sorted.sort((a, b) => b.lastCommentTime.compareTo(a.lastCommentTime));
        break;
      case CommentSortMode.none:
        break;
    }

    return sorted;
  }

  /// Show sort selection dialog
  void _showSortSelectionDialog() {
    setState(() {
      _showSortDialog = true;
      // Set selected option to current sort mode
      _selectedSortOption = _commentSortMode.index;
    });
  }

  /// Set sort mode and apply to current comments
  void _setSortMode(CommentSortMode mode) {
    setState(() {
      _commentSortMode = mode;
      _showSortDialog = false;
      // Re-sort current level
      if (_currentLevel != null) {
        final sortedComments = _sortComments(_currentLevel!.comments);
        _commentStack[_commentStack.length - 1] = CommentLevel(
          comments: sortedComments,
          selectedIndex: 0,
          parentComment: _currentLevel!.parentComment,
        );
      }
    });
    // Reset scroll to top after sorting
    _commentScrollController.jumpTo(0);
  }

  /// Show story sort selection dialog
  void _showStorySortSelectionDialog() {
    setState(() {
      _showStorySortDialog = true;
      // Set selected option to current sort mode
      _selectedStorySortOption = _storySortMode.index;
    });
  }

  /// Set story sort mode and apply to current stories
  void _setStorySortMode(StorySortMode mode) {
    setState(() {
      _storySortMode = mode;
      _showStorySortDialog = false;
      // Re-sort stories
      _stories = _sortStories(_stories);
      _selectedIndex = 0;
    });
    // Reset scroll to top after sorting
    _storyScrollController.jumpTo(0);
  }

  /// Drill into the selected comment's replies
  void _drillIntoReplies() {
    final comment = _selectedComment;
    if (comment == null || comment.replies.isEmpty) return;

    final sortedReplies = _sortComments(comment.replies);

    setState(() {
      _commentStack.add(
        CommentLevel(
          comments: sortedReplies,
          selectedIndex: 0,
          parentComment: comment,
        ),
      );
    });
    // Reset scroll to top for new level
    _commentScrollController.jumpTo(0);
  }

  /// Go back up one level
  bool _goBack() {
    if (_commentStack.length > 1) {
      setState(() {
        _commentStack.removeLast();
      });
      // Ensure the selected item in the parent level is visible
      TerminalBinding.instance.addPostFrameCallback((_) {
        _commentScrollController.ensureIndexVisible(
          index: _currentLevel?.selectedIndex ?? 0,
        );
      });
      return true;
    }
    return false;
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _searchQuery = query;
      _searchResults = [];
      _selectedIndex = 0;
    });

    final results = await _client.searchStories(query);

    setState(() {
      _searchResults = results;
      _isLoading = false;
    });
  }

  void _openStoryUrl(Story story) {
    final url = story.url ?? story.hnUrl;
    Process.run('open', [url]);
  }

  void _openCommentUrl(Comment comment) {
    final url = 'https://news.ycombinator.com/item?id=${comment.id}';
    Process.run('open', [url]);
  }

  bool _handleKeyEvent(KeyboardEvent event) {
    final key = event.logicalKey;

    // Dispatch to view-specific handlers first (search uses Escape to cancel)
    if (_currentView == AppView.list) {
      return _handleListKeyEvent(event);
    } else if (_currentView == AppView.detail) {
      return _handleDetailKeyEvent(event);
    } else if (_currentView == AppView.search) {
      return _handleSearchKeyEvent(key);
    } else if (_currentView == AppView.preview) {
      return _handlePreviewKeyEvent(event);
    }

    return false;
  }

  bool _handleListKeyEvent(KeyboardEvent event, {bool inSplitPreview = false}) {
    final key = event.logicalKey;

    // Quit
    if (key == LogicalKey.escape || key == LogicalKey.keyQ) {
      shutdownApp();
      return true;
    }

    // Ctrl+P: Open article in nvim
    if (key == LogicalKey.keyP && event.modifiers.ctrl) {
      if (_stories.isNotEmpty) {
        _selectedStory = _stories[_selectedIndex];
        _openArticleInNvim();
      }
      return true;
    }

    // Handle story sort dialog key events FIRST (before other handlers)
    if (_showStorySortDialog) {
      if (key == LogicalKey.escape) {
        setState(() => _showStorySortDialog = false);
        return true;
      }

      // Arrow navigation in sort dialog
      if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
        if (_selectedStorySortOption > 0) {
          setState(() => _selectedStorySortOption--);
        }
        return true;
      }

      if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
        if (_selectedStorySortOption < StorySortMode.values.length - 1) {
          setState(() => _selectedStorySortOption++);
        }
        return true;
      }

      // Enter to select
      if (key == LogicalKey.enter) {
        _setStorySortMode(StorySortMode.values[_selectedStorySortOption]);
        return true;
      }

      // Legacy key bindings for direct selection
      if (key == LogicalKey.keyN) {
        _setStorySortMode(StorySortMode.none);
        return true;
      }
      if (key == LogicalKey.keyP) {
        _setStorySortMode(StorySortMode.score);
        return true;
      }
      if (key == LogicalKey.keyC) {
        _setStorySortMode(StorySortMode.comments);
        return true;
      }
      if (key == LogicalKey.keyD) {
        _setStorySortMode(StorySortMode.date);
        return true;
      }
      return false;
    }

    if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
      if (_selectedIndex > 0) {
        setState(() => _selectedIndex--);
        _storyScrollController.ensureIndexVisible(index: _selectedIndex);

        // Update preview if in split mode
        if (inSplitPreview && _stories.isNotEmpty) {
          final story = _stories[_selectedIndex];
          if (story.url != null) {
            setState(() => _selectedStory = story);
            _loadPreviewForCurrentStory();
          }
        }
      }
      return true;
    }

    if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
      if (_selectedIndex < _stories.length - 1) {
        setState(() => _selectedIndex++);
        _storyScrollController.ensureIndexVisible(index: _selectedIndex);

        // Update preview if in split mode
        if (inSplitPreview && _stories.isNotEmpty) {
          final story = _stories[_selectedIndex];
          if (story.url != null) {
            setState(() => _selectedStory = story);
            _loadPreviewForCurrentStory();
          }
        }
      }
      return true;
    }

    if (key == LogicalKey.enter) {
      if (_stories.isNotEmpty) {
        _enterDetailView(_stories[_selectedIndex]);
      }
      return true;
    }

    if (key == LogicalKey.keyO) {
      if (_stories.isNotEmpty) {
        _openStoryUrl(_stories[_selectedIndex]);
      }
      return true;
    }

    // Toggle favorite (star/unstar in FreshRSS) - using * key
    if (key == LogicalKey.asterisk ||
        (key == LogicalKey.digit8 && event.modifiers.shift)) {
      if (_stories.isNotEmpty && _freshRSSService != null) {
        final story = _stories[_selectedIndex];
        _toggleFavorite(story);
      }
      return true;
    }

    // Preview article
    if (key == LogicalKey.keyP) {
      if (_stories.isNotEmpty) {
        final story = _stories[_selectedIndex];
        if (story.url != null) {
          setState(() => _selectedStory = story);
          _enterPreviewMode();
        }
      }
      return true;
    }

    if (key == LogicalKey.slash) {
      setState(() {
        _currentView = AppView.search;
        _searchResults = [];
        _searchQuery = '';
      });
      return true;
    }

    if (key == LogicalKey.tab && !inSplitPreview) {
      _switchSource(
        _currentSource == FeedSource.hn ? FeedSource.freshrss : FeedSource.hn,
      );
      return true;
    }

    if (key == LogicalKey.digit1) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.top);
      } else if (_freshrssCategories.isNotEmpty) {
        _switchFreshRssCategory(_freshrssCategories[0]);
      }
      return true;
    }
    if (key == LogicalKey.digit2) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.newest);
      } else if (_freshrssCategories.length > 1) {
        _switchFreshRssCategory(_freshrssCategories[1]);
      }
      return true;
    }
    if (key == LogicalKey.digit3) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.best);
      } else if (_freshrssCategories.length > 2) {
        _switchFreshRssCategory(_freshrssCategories[2]);
      }
      return true;
    }
    if (key == LogicalKey.digit4) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.ask);
      } else if (_freshrssCategories.length > 3) {
        _switchFreshRssCategory(_freshrssCategories[3]);
      }
      return true;
    }
    if (key == LogicalKey.digit5) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.show);
      } else if (_freshrssCategories.length > 4) {
        _switchFreshRssCategory(_freshrssCategories[4]);
      }
      return true;
    }
    if (key == LogicalKey.digit6) {
      if (_currentSource == FeedSource.hn) {
        _switchHnFeed(FeedType.favorites);
      } else if (_freshrssCategories.length > 5) {
        _switchFreshRssCategory(_freshrssCategories[5]);
      }
      return true;
    }
    if (key == LogicalKey.digit7 && _currentSource == FeedSource.freshrss) {
      if (_freshrssCategories.length > 6) {
        _switchFreshRssCategory(_freshrssCategories[6]);
      }
      return true;
    }
    if (key == LogicalKey.digit8 && _currentSource == FeedSource.freshrss) {
      if (_freshrssCategories.length > 7) {
        _switchFreshRssCategory(_freshrssCategories[7]);
      }
      return true;
    }
    if (key == LogicalKey.digit9 && _currentSource == FeedSource.freshrss) {
      if (_freshrssCategories.length > 8) {
        _switchFreshRssCategory(_freshrssCategories[8]);
      }
      return true;
    }

    // Reload stories and trigger manual poll
    if (key == LogicalKey.keyR) {
      _loadStories();
      _pollService.manualPoll(() => setState(() {}));
      return true;
    }

    // Show sort selection dialog
    if (key == LogicalKey.keyS) {
      _showStorySortSelectionDialog();
      return true;
    }

    // Navigation and Selection
    if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
      if (_selectedIndex > 0) {
        setState(() => _selectedIndex--);
        _storyScrollController.ensureIndexVisible(index: _selectedIndex);
      }
      return true;
    }

    if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
      if (_selectedIndex < _stories.length - 1) {
        setState(() => _selectedIndex++);
        _storyScrollController.ensureIndexVisible(index: _selectedIndex);
      }
      return true;
    }

    if (key == LogicalKey.enter ||
        key == LogicalKey.arrowRight ||
        key == LogicalKey.keyL) {
      if (_stories.isNotEmpty) {
        _enterDetailView(_stories[_selectedIndex]);
      }
      return true;
    }

    return false;
  }

  bool _handleDetailKeyEvent(
    KeyboardEvent event, {
    bool inSplitPreview = false,
  }) {
    final key = event.logicalKey;

    // Quit
    if (key == LogicalKey.escape || key == LogicalKey.keyQ) {
      shutdownApp();
      return true;
    }

    // Ctrl+P: Open article in nvim
    if (key == LogicalKey.keyP && event.modifiers.ctrl) {
      _openArticleInNvim();
      return true;
    }

    // In split preview, don't handle h key for back navigation (but allow arrow-left for tree collapse)
    if (inSplitPreview && key == LogicalKey.keyH) {
      return false;
    }

    // Back navigation (h, Left arrow, or Backspace)
    if (key == LogicalKey.keyH ||
        key == LogicalKey.arrowLeft ||
        key == LogicalKey.backspace) {
      // In tree view, arrow left collapses the selected comment if it has replies and is expanded
      if (_treeViewEnabled && key == LogicalKey.arrowLeft) {
        final comment = _selectedComment;
        if (comment != null &&
            comment.replies.isNotEmpty &&
            !_collapsedCommentIds.contains(comment.id)) {
          _toggleCollapseComment();
          return true;
        }
      }

      // In split preview, don't exit the preview with arrow-left
      if (inSplitPreview && key == LogicalKey.arrowLeft) {
        return false;
      }

      // Try to go back up the comment stack first
      if (!_goBack()) {
        // If at top level, exit detail view
        setState(() {
          _currentView = AppView.list;
          _selectedStory = null;
          _commentStack = [];
        });
      }
      return true;
    }

    if (key == LogicalKey.keyO && _selectedStory != null) {
      _openStoryUrl(_selectedStory!);
      return true;
    }

    // Toggle favorite (star/unstar in FreshRSS) - using * key
    if (key == LogicalKey.asterisk ||
        (key == LogicalKey.digit8 && event.modifiers.shift)) {
      if (_selectedStory != null && _freshRSSService != null) {
        _toggleFavorite(_selectedStory!);
      }
      return true;
    }

    // Open selected comment in browser
    if (key == LogicalKey.keyC) {
      final comment = _selectedComment;
      if (comment != null) {
        _openCommentUrl(comment);
      }
      return true;
    }

    // Toggle article preview
    if (key == LogicalKey.keyP) {
      if (_selectedStory != null && _selectedStory!.url != null) {
        _enterPreviewMode();
      }
      return true;
    }

    // Toggle tree view
    if (key == LogicalKey.keyT) {
      setState(() => _treeViewEnabled = !_treeViewEnabled);
      return true;
    }

    // Expand all in tree view (Shift+E or capital E)
    if (key == LogicalKey.keyE && _treeViewEnabled) {
      _expandAll();
      return true;
    }

    // Collapse all in tree view (Shift+C or capital C) - only if not opening comment URL
    if (key == LogicalKey.keyC && _treeViewEnabled) {
      // First check if there's a selected comment - if so, this might be 'c' for comment URL
      // But since we want Shift+C (capital C), we need to detect shift key
      // For simplicity, let's use a different key: use 'X' for collapse all
      return false; // Let the open comment handler below handle lowercase 'c'
    }

    // Collapse all in tree view (X key)
    if (key == LogicalKey.keyX && _treeViewEnabled) {
      _collapseAll();
      return true;
    }

    // Show sort selection dialog
    if (key == LogicalKey.keyS) {
      _showSortSelectionDialog();
      return true;
    }

    // Handle sort dialog key events
    if (_showSortDialog) {
      if (key == LogicalKey.escape) {
        setState(() => _showSortDialog = false);
        return true;
      }

      // Arrow navigation in sort dialog
      if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
        if (_selectedSortOption > 0) {
          setState(() => _selectedSortOption--);
        }
        return true;
      }

      if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
        if (_selectedSortOption < CommentSortMode.values.length - 1) {
          setState(() => _selectedSortOption++);
        }
        return true;
      }

      // Enter to select
      if (key == LogicalKey.enter) {
        _setSortMode(CommentSortMode.values[_selectedSortOption]);
        return true;
      }

      // Legacy key bindings for direct selection
      if (key == LogicalKey.keyN) {
        _setSortMode(CommentSortMode.none);
        return true;
      }
      if (key == LogicalKey.keyR) {
        _setSortMode(CommentSortMode.replies);
        return true;
      }
      if (key == LogicalKey.keyZ) {
        // Changed from T to avoid clash
        _setSortMode(CommentSortMode.treeSize);
        return true;
      }
      if (key == LogicalKey.keyD) {
        _setSortMode(CommentSortMode.date);
        return true;
      }
      if (key == LogicalKey.keyA) {
        _setSortMode(CommentSortMode.lastActivity);
        return true;
      }
      return false;
    }

    final level = _currentLevel;
    if (level == null) return false;

    // Get the maximum index based on view mode
    final maxIndex = _treeViewEnabled
        ? _flattenCommentsForTreeView(level.comments).length - 1
        : level.comments.length - 1;

    // Comment navigation
    if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
      if (level.selectedIndex > 0) {
        final newIndex = level.selectedIndex - 1;
        setState(() {
          _commentStack[_commentStack.length - 1] = level.copyWith(
            selectedIndex: newIndex,
          );
        });
        _commentScrollController.ensureIndexVisible(index: newIndex);
      }
      return true;
    }

    if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
      if (level.selectedIndex < maxIndex) {
        final newIndex = level.selectedIndex + 1;
        setState(() {
          _commentStack[_commentStack.length - 1] = level.copyWith(
            selectedIndex: newIndex,
          );
        });
        _commentScrollController.ensureIndexVisible(index: newIndex);
      }
      return true;
    }

    // Enter, Right arrow, or l to drill into replies / expand in tree view
    if (key == LogicalKey.enter ||
        key == LogicalKey.arrowRight ||
        key == LogicalKey.keyL) {
      final comment = _selectedComment;
      if (comment != null && comment.replies.isNotEmpty) {
        if (_treeViewEnabled && key == LogicalKey.arrowRight) {
          // In tree view, arrow right expands
          if (_collapsedCommentIds.contains(comment.id)) {
            _toggleCollapseComment();
          }
        } else if (_treeViewEnabled && key == LogicalKey.enter) {
          // In tree view, enter drills into replies normally
          _drillIntoReplies();
        } else if (!_treeViewEnabled) {
          // Not in tree view, drill into replies
          _drillIntoReplies();
        }
      }
      return true;
    }

    return false;
  }

  bool _handleSearchKeyEvent(LogicalKey key) {
    if (key == LogicalKey.escape) {
      setState(() {
        _currentView = AppView.list;
        _searchResults = [];
        _searchQuery = '';
      });
      return true;
    }

    if (key == LogicalKey.keyQ) {
      shutdownApp();
      return true;
    }

    if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
      if (_selectedIndex > 0) {
        setState(() => _selectedIndex--);
      }
      return true;
    }

    if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
      if (_selectedIndex < _searchResults.length - 1) {
        setState(() => _selectedIndex++);
      }
      return true;
    }

    if (key == LogicalKey.enter && _searchResults.isNotEmpty) {
      _enterDetailView(_searchResults[_selectedIndex]);
      return true;
    }

    if (key == LogicalKey.keyO && _searchResults.isNotEmpty) {
      _openStoryUrl(_searchResults[_selectedIndex]);
      return true;
    }

    return false;
  }

  bool _handlePreviewKeyEvent(KeyboardEvent event) {
    final key = event.logicalKey;

    // Ctrl+P: Open article in nvim
    if (key == LogicalKey.keyP && event.modifiers.ctrl) {
      _openArticleInNvim();
      return true;
    }
    // Quit
    if (key == LogicalKey.keyQ) {
      shutdownApp();
      return true;
    }

    // Toggle fullscreen (F key)
    if (key == LogicalKey.keyF) {
      _togglePreviewLayout();
      return true;
    }

    // Toggle favorite (star/unstar in FreshRSS) - using * key
    if (key == LogicalKey.asterisk ||
        (key == LogicalKey.digit8 && event.modifiers.shift)) {
      if (_selectedStory != null && _freshRSSService != null) {
        _toggleFavorite(_selectedStory!);
      }
      return true;
    }

    // Tab to switch focus between panels in split mode
    if (key == LogicalKey.tab && _previewLayout == PreviewLayout.split) {
      setState(() => _previewPanelFocused = !_previewPanelFocused);
      return true;
    }

    // Exit preview (Escape, p, or h) - but NOT arrow-left in split mode when left panel focused
    if (key == LogicalKey.escape ||
        key == LogicalKey.keyP ||
        key == LogicalKey.keyH) {
      _exitPreviewMode();
      return true;
    }

    // Arrow-left exits only in full mode or when preview panel is focused
    if (key == LogicalKey.arrowLeft) {
      if (_previewLayout == PreviewLayout.full || _previewPanelFocused) {
        _exitPreviewMode();
        return true;
      }
      // Otherwise, fall through to let detail view handle it
    }

    // In split mode, delegate to appropriate panel
    if (_previewLayout == PreviewLayout.split) {
      if (_previewPanelFocused) {
        // Preview panel focused - handle preview scrolling
        if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
          final currentScroll = _previewScrollController.offset;
          if (currentScroll > 0) {
            _previewScrollController.jumpTo(
              (currentScroll - 3).clamp(0, double.infinity),
            );
          }
          return true;
        }

        if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
          final currentScroll = _previewScrollController.offset;
          _previewScrollController.jumpTo(currentScroll + 3);
          return true;
        }
      } else {
        // Left panel focused - delegate to previous view handler
        if (_previousView == AppView.detail) {
          return _handleDetailKeyEvent(event, inSplitPreview: true);
        } else if (_previousView == AppView.list) {
          return _handleListKeyEvent(event, inSplitPreview: true);
        }
      }
    } else {
      // Full screen mode - normal preview scrolling
      if (key == LogicalKey.arrowUp || key == LogicalKey.keyK) {
        final currentScroll = _previewScrollController.offset;
        if (currentScroll > 0) {
          _previewScrollController.jumpTo(
            (currentScroll - 3).clamp(0, double.infinity),
          );
        }
        return true;
      }

      if (key == LogicalKey.arrowDown || key == LogicalKey.keyJ) {
        final currentScroll = _previewScrollController.offset;
        _previewScrollController.jumpTo(currentScroll + 3);
        return true;
      }
    }

    // Open article in browser
    if (key == LogicalKey.keyO) {
      if (_selectedStory != null) {
        _openStoryUrl(_selectedStory!);
      }
      return true;
    }

    return false;
  }

  @override
  Component build(BuildContext context) {
    // Build feed selector or empty placeholder for consistent layout
    final feedRow =
        (_currentView == AppView.list || _currentView == AppView.search)
        ? FeedSelector(
            currentSource: _currentSource,
            currentHnFeed: _currentHnFeed,
            currentFreshRssCategory: _currentFreshRssCategory,
            freshrssCategories: _freshrssCategories,
            onSourceSelected: _switchSource,
            onHnFeedSelected: _switchHnFeed,
            onFreshRssCategorySelected: _switchFreshRssCategory,
            isSearchActive: _currentView == AppView.search,
          )
        : SizedBox(height: 0);

    return Focusable(
      focused: true,
      onKeyEvent: _handleKeyEvent,
      child: Container(
        // Use key to force rebuild when view changes
        key: ValueKey('container-${_currentView.name}'),
        decoration: BoxDecoration(
          border: BoxBorder.all(
            style: BoxBorderStyle.rounded,
            color: Colors.yellow,
          ),
        ),
        child: Stack(
          children: [
            Column(
              key: ValueKey('column-${_currentView.name}'),
              children: [
                _buildHeader(),
                feedRow,
                Expanded(
                  key: ValueKey('expanded-${_currentView.name}'),
                  child: _buildContent(),
                ),
                _buildStatusBar(),
              ],
            ),
            if (_showSortDialog) _buildSortDialog(),
            if (_showStorySortDialog) _buildStorySortDialog(),
          ],
        ),
      ),
    );
  }

  Component _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        'Hacker News Explorer',
        style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold),
      ),
    );
  }

  Component _buildContent() {
    if (_currentView == AppView.preview) {
      // Full screen preview
      if (_previewLayout == PreviewLayout.full) {
        return ArticlePreview(
          article: _extractedArticle,
          isLoading: _isLoadingArticle,
          scrollController: _previewScrollController,
          showHeader:
              _previousView !=
              AppView.detail, // Hide header if from detail view
        );
      }

      // Split view: previous view on left, preview on right
      final leftView = _previousView == AppView.detail && _selectedStory != null
          ? StoryDetail(
              story: _selectedStory!,
              comments: _currentLevel?.comments ?? [],
              selectedCommentIndex: _currentLevel?.selectedIndex ?? 0,
              isLoadingComments: _isLoadingComments,
              depth: _commentStack.length - 1,
              parentComment: _currentLevel?.parentComment,
              scrollController: _commentScrollController,
              sortMode: _commentSortMode,
              treeViewEnabled: _treeViewEnabled,
              collapsedCommentIds: _collapsedCommentIds,
              pollService: _pollService,
            )
          : StoryList(
              stories: _stories,
              selectedIndex: _selectedIndex,
              isLoading: _isLoading,
              scrollController: _storyScrollController,
              pollService: _pollService,
              favoritesService: _favoritesService,
            );

      return Row(
        children: [
          Expanded(child: leftView),
          Container(width: 1, decoration: BoxDecoration(color: Colors.grey)),
          Expanded(
            child: ArticlePreview(
              article: _extractedArticle,
              isLoading: _isLoadingArticle,
              scrollController: _previewScrollController,
              showHeader: false, // Always hide header in split view
            ),
          ),
        ],
      );
    }

    if (_currentView == AppView.detail && _selectedStory != null) {
      return StoryDetail(
        story: _selectedStory!,
        comments: _currentLevel?.comments ?? [],
        selectedCommentIndex: _currentLevel?.selectedIndex ?? 0,
        isLoadingComments: _isLoadingComments,
        depth: _commentStack.length - 1,
        parentComment: _currentLevel?.parentComment,
        scrollController: _commentScrollController,
        sortMode: _commentSortMode,
        treeViewEnabled: _treeViewEnabled,
        collapsedCommentIds: _collapsedCommentIds,
        pollService: _pollService,
      );
    }

    if (_currentView == AppView.search) {
      return SearchView(
        query: _searchQuery,
        results: _searchResults,
        selectedIndex: _selectedIndex,
        isLoading: _isLoading,
        onSearch: _performSearch,
      );
    }

    return StoryList(
      stories: _stories,
      selectedIndex: _selectedIndex,
      isLoading: _isLoading,
      scrollController: _storyScrollController,
      pollService: _pollService,
      favoritesService: _favoritesService,
    );
  }

  Component _buildStatusBar() {
    String hints;
    if (_currentView == AppView.preview) {
      if (_previewLayout == PreviewLayout.split) {
        if (_previewPanelFocused) {
          // Preview panel focused
          hints =
              'Tab:Comments  j/k:Scroll  F:Fullscreen  h/←/Esc:Back  o:Open  q:Quit';
        } else {
          // Comments panel focused
          if (_previousView == AppView.detail && _treeViewEnabled) {
            final hasReplies =
                _selectedComment != null &&
                _selectedComment!.replies.isNotEmpty;
            if (hasReplies) {
              hints =
                  'Tab:Preview  →:Exp  ←:Col  e:ExpAll  x:ColAll  ⏎:Drill  t:Tree  s:Sort  o:Open  q:Quit';
            } else {
              hints =
                  'Tab:Preview  e:ExpAll  x:ColAll  t:Tree  s:Sort  o:Open  c:Comment  q:Quit';
            }
          } else if (_previousView == AppView.detail) {
            hints =
                'Tab:Preview  j/k:Nav  l/→:Replies  t:Tree  s:Sort  o:Open  c:Comment  q:Quit';
          } else {
            hints = 'Tab:Preview  j/k:Nav  l/→:Detail  o:Open  q:Quit';
          }
        }
      } else {
        hints = 'j/k:Scroll  F:Split  h/←/p/Esc:Back  o:Open  q:Quit';
      }
    } else if (_currentView == AppView.detail) {
      final hasReplies =
          _selectedComment != null && _selectedComment!.replies.isNotEmpty;
      final canGoBack = _commentStack.length > 1;
      final hasUrl = _selectedStory != null && _selectedStory!.url != null;

      if (_treeViewEnabled && hasReplies) {
        // In tree view with replies, show expand/collapse hints
        hints = hasUrl
            ? 'j/k:Nav  →:Exp  ←:Col  e:ExpAll  x:ColAll  ⏎:Drill  h/⌫:Back  t:Tree  s:Sort  p:Prev  o:Open  *:★Fav  q:Quit'
            : 'j/k:Nav  →:Exp  ←:Col  e:ExpAll  x:ColAll  ⏎:Drill  h/⌫:Back  t:Tree  s:Sort  o:Open  c:Comm  *:★Fav  q:Quit';
      } else if (_treeViewEnabled) {
        // In tree view without replies on selected item
        hints = hasUrl
            ? 'j/k:Navigate  e:ExpandAll  x:CollapseAll  h/←/⌫:Back  t:Tree  s:Sort  p:Preview  o:Open  c:Comment  *:★Fav  q:Quit'
            : 'j/k:Navigate  e:ExpandAll  x:CollapseAll  h/←/⌫:Back  t:Tree  s:Sort  o:Open  c:Comment  *:★Fav  q:Quit';
      } else if (hasReplies) {
        hints = hasUrl
            ? 'j/k:Navigate  l/→:Replies  h/←/⌫:Back  t:Tree  s:Sort  p:Preview  o:Open  c:Comment  *:★Fav  q:Quit'
            : 'j/k:Navigate  l/→:Replies  h/←/⌫:Back  t:Tree  s:Sort  o:Open  c:Comment  *:★Fav  q:Quit';
      } else if (canGoBack) {
        hints = hasUrl
            ? 'j/k:Navigate  h/←/⌫:Back  t:Tree  s:Sort  p:Preview  o:Open  c:Comment  *:★Fav  q:Quit'
            : 'j/k:Navigate  h/←/⌫:Back  t:Tree  s:Sort  o:Open  c:Comment  *:★Fav  q:Quit';
      } else {
        hints = hasUrl
            ? 'j/k:Navigate  h/←/⌫:Stories  t:Tree  s:Sort  p:Preview  o:Open  c:Comment  *:★Fav  q:Quit'
            : 'j/k:Navigate  h/←/⌫:Stories  t:Tree  s:Sort  o:Open  c:Comment  *:★Fav  q:Quit';
      }
    } else if (_currentView == AppView.search) {
      hints = 'Enter:Submit  Esc:Cancel  j/k:Navigate  o:Open  q:Quit';
    } else {
      hints =
          'j/k:Navigate  l/→:Detail  s:Sort  p:Preview  o:Open  *:★Fav  /:Search  r:Refresh  q:Quit';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        hints,
        style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
      ),
    );
  }

  Component _buildSortDialog() {
    String getSortLabel(CommentSortMode mode) {
      switch (mode) {
        case CommentSortMode.none:
          return 'None (default order)';
        case CommentSortMode.replies:
          return 'Replies (direct reply count)';
        case CommentSortMode.treeSize:
          return 'Tree size (total descendants)';
        case CommentSortMode.date:
          return 'Date (newest first)';
        case CommentSortMode.lastActivity:
          return 'Activity (most recent in tree)';
      }
    }

    return Center(
      child: Container(
        padding: EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.black,
          border: BoxBorder.all(
            style: BoxBorderStyle.rounded,
            color: Colors.yellow,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sort Comments By:',
              style: TextStyle(
                color: Colors.yellow,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 1),
            _buildSortOption('N', CommentSortMode.none, getSortLabel),
            _buildSortOption('R', CommentSortMode.replies, getSortLabel),
            _buildSortOption('Z', CommentSortMode.treeSize, getSortLabel),
            _buildSortOption('D', CommentSortMode.date, getSortLabel),
            _buildSortOption('A', CommentSortMode.lastActivity, getSortLabel),
            SizedBox(height: 1),
            Text(
              'j/k/↑/↓:Navigate  Enter:Select  ESC:Cancel',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ],
        ),
      ),
    );
  }

  Component _buildSortOption(
    String key,
    CommentSortMode mode,
    String Function(CommentSortMode) getLabel,
  ) {
    final isCurrentSort = mode == _commentSortMode;
    final isHighlighted = mode.index == _selectedSortOption;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 0),
      decoration: isHighlighted
          ? BoxDecoration(color: Colors.brightBlack)
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isHighlighted ? '▶ [' : '  [',
            style: TextStyle(
              color: isHighlighted ? Colors.yellow : Colors.grey,
              fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            key,
            style: TextStyle(
              color: isHighlighted ? Colors.brightCyan : Colors.cyan,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text('] ', style: TextStyle(color: Colors.grey)),
          Text(
            getLabel(mode),
            style: TextStyle(
              color: isCurrentSort
                  ? Colors.brightGreen
                  : (isHighlighted ? Colors.white : Color.defaultColor),
              fontWeight: isCurrentSort
                  ? FontWeight.bold
                  : (isHighlighted ? FontWeight.bold : FontWeight.normal),
            ),
          ),
          if (isCurrentSort)
            Text(' ✓', style: TextStyle(color: Colors.brightGreen)),
        ],
      ),
    );
  }

  Component _buildStorySortDialog() {
    String getSortLabel(StorySortMode mode) {
      switch (mode) {
        case StorySortMode.none:
          return 'None (feed order)';
        case StorySortMode.score:
          return 'Score/Points (highest first)';
        case StorySortMode.comments:
          return 'Comments (most discussed)';
        case StorySortMode.date:
          return 'Date (newest first)';
      }
    }

    return Center(
      child: Container(
        padding: EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.black,
          border: BoxBorder.all(
            style: BoxBorderStyle.rounded,
            color: Colors.yellow,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sort Stories By:',
              style: TextStyle(
                color: Colors.yellow,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 1),
            _buildStorySortOption('N', StorySortMode.none, getSortLabel),
            _buildStorySortOption('P', StorySortMode.score, getSortLabel),
            _buildStorySortOption('C', StorySortMode.comments, getSortLabel),
            _buildStorySortOption('D', StorySortMode.date, getSortLabel),
            SizedBox(height: 1),
            Text(
              'j/k/↑/↓:Navigate  Enter:Select  ESC:Cancel',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ],
        ),
      ),
    );
  }

  Component _buildStorySortOption(
    String key,
    StorySortMode mode,
    String Function(StorySortMode) getLabel,
  ) {
    final isCurrentSort = mode == _storySortMode;
    final isHighlighted = mode.index == _selectedStorySortOption;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 0),
      decoration: isHighlighted
          ? BoxDecoration(color: Colors.brightBlack)
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isHighlighted ? '▶ [' : '  [',
            style: TextStyle(
              color: isHighlighted ? Colors.yellow : Colors.grey,
              fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            key,
            style: TextStyle(
              color: isHighlighted ? Colors.brightCyan : Colors.cyan,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text('] ', style: TextStyle(color: Colors.grey)),
          Text(
            getLabel(mode),
            style: TextStyle(
              color: isCurrentSort
                  ? Colors.brightGreen
                  : (isHighlighted ? Colors.white : Color.defaultColor),
              fontWeight: isCurrentSort
                  ? FontWeight.bold
                  : (isHighlighted ? FontWeight.bold : FontWeight.normal),
            ),
          ),
          if (isCurrentSort)
            Text(' ✓', style: TextStyle(color: Colors.brightGreen)),
        ],
      ),
    );
  }
}
