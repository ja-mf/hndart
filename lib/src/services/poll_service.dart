import 'dart:async';
import '../api/hn_client.dart';
import '../models/story.dart';
import '../models/comment.dart';

/// Service to poll for new/updated posts and comments
class PollService {
  final HnClient _client;
  Timer? _pollTimer;
  
  // Track seen story IDs and their comment counts
  final Map<int, int> _seenStoryCommentCounts = {};
  
  // Track seen comment IDs with their timestamps
  final Map<int, int> _seenCommentTimes = {};
  
  // IDs of new or updated items since last poll
  final Set<int> _newStoryIds = {};
  final Set<int> _updatedStoryIds = {};
  final Set<int> _newCommentIds = {};
  
  PollService(this._client);
  
  /// Start polling every 5 minutes
  void startPolling(Function() onUpdate) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(minutes: 5), (_) async {
      await poll();
      onUpdate(); // Notify app to refresh UI
    });
  }
  
  /// Manually trigger a poll (for refresh shortcut)
  Future<void> manualPoll(Function() onUpdate) async {
    await poll();
    onUpdate();
  }
  
  /// Stop polling
  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }
  
  /// Perform a poll to check for new/updated content
  Future<void> poll() async {
    try {
      // Fetch current feed stories (top stories for now)
      final ids = await _client.fetchTopStoryIds();
      final stories = await _client.fetchStories(ids.take(75).toList());
      
      // Update tracking with new data
      updateWithStories(stories);
    } catch (e) {
      // Silently fail - polling is background operation
    }
  }
  
  /// Mark stories as seen
  void markStoriesAsSeen(List<Story> stories) {
    for (final story in stories) {
      _seenStoryCommentCounts[story.id] = story.commentCount;
      // Remove from new/updated sets once seen
      _newStoryIds.remove(story.id);
      _updatedStoryIds.remove(story.id);
    }
  }
  
  /// Mark comments as seen
  void markCommentsAsSeen(List<Comment> comments) {
    void markRecursive(Comment comment) {
      _seenCommentTimes[comment.id] = comment.time;
      _newCommentIds.remove(comment.id);
      for (final reply in comment.replies) {
        markRecursive(reply);
      }
    }
    
    for (final comment in comments) {
      markRecursive(comment);
    }
  }
  
  /// Check if a story is new (not seen before)
  bool isStoryNew(int storyId) {
    return _newStoryIds.contains(storyId);
  }
  
  /// Check if a story has been updated (new comments)
  bool isStoryUpdated(int storyId) {
    return _updatedStoryIds.contains(storyId);
  }
  
  /// Check if a comment is new
  bool isCommentNew(int commentId) {
    return _newCommentIds.contains(commentId);
  }
  
  /// Update polling data with new stories
  void updateWithStories(List<Story> stories) {
    for (final story in stories) {
      final previousCount = _seenStoryCommentCounts[story.id];
      
      if (previousCount == null) {
        // New story we haven't seen
        _newStoryIds.add(story.id);
      } else if (story.commentCount > previousCount) {
        // Story has new comments
        _updatedStoryIds.add(story.id);
        _seenStoryCommentCounts[story.id] = story.commentCount;
      }
    }
  }
  
  /// Update polling data with new comments
  void updateWithComments(List<Comment> comments) {
    void checkRecursive(Comment comment) {
      final previousTime = _seenCommentTimes[comment.id];
      
      if (previousTime == null) {
        // New comment we haven't seen
        _newCommentIds.add(comment.id);
      }
      
      for (final reply in comment.replies) {
        checkRecursive(reply);
      }
    }
    
    for (final comment in comments) {
      checkRecursive(comment);
    }
  }
  
  void dispose() {
    stopPolling();
  }
}
