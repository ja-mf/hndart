import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

import 'package:hndart/src/models/story.dart';
import 'package:hndart/src/tui/story_list.dart';

void main() {
  // Helper to create test stories
  Story createStory({
    int id = 1,
    String title = 'Test Story',
    String author = 'testuser',
    int score = 100,
    int commentCount = 50,
    int time = 0,
  }) {
    return Story(
      id: id,
      title: title,
      author: author,
      score: score,
      time: time == 0 ? DateTime.now().millisecondsSinceEpoch ~/ 1000 : time,
      commentCount: commentCount,
    );
  }

  test('StoryList shows loading message when isLoading is true', () async {
    await testNocterm('shows loading message', (tester) async {
      await tester.pumpComponent(
        StoryList(stories: [], selectedIndex: 0, isLoading: true),
      );

      expect(tester.terminalState, containsText('Loading stories...'));
    }, size: Size(80, 10));
  });

  test('StoryList shows empty message when no stories', () async {
    await testNocterm('shows empty message', (tester) async {
      await tester.pumpComponent(
        StoryList(stories: [], selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('No stories found'));
    }, size: Size(80, 10));
  });

  test('StoryList displays story title', () async {
    await testNocterm('displays story title', (tester) async {
      final stories = [createStory(title: 'Dart is awesome')];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('Dart is awesome'));
    }, size: Size(80, 10));
  });

  test('StoryList displays story score', () async {
    await testNocterm('displays story score', (tester) async {
      final stories = [createStory(score: 256)];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('256'));
    }, size: Size(80, 10));
  });

  test('StoryList displays comment count with c suffix', () async {
    await testNocterm('displays comment count', (tester) async {
      final stories = [createStory(commentCount: 42)];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('42c'));
    }, size: Size(80, 10));
  });

  test('StoryList displays story number prefix', () async {
    await testNocterm('displays story numbers', (tester) async {
      final stories = [
        createStory(id: 1, title: 'First Story'),
        createStory(id: 2, title: 'Second Story'),
      ];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('1.'));
      expect(tester.terminalState, containsText('2.'));
    }, size: Size(80, 10));
  });

  test('StoryList highlights selected story', () async {
    await testNocterm('highlights selected story', (tester) async {
      final stories = [
        createStory(id: 1, title: 'First Story'),
        createStory(id: 2, title: 'Second Story'),
      ];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 1, isLoading: false),
      );

      expect(
        tester.terminalState,
        hasStyledText('Second Story', TextStyle(color: Colors.white)),
      );
    }, size: Size(80, 10));
  });

  test('StoryList displays multiple stories', () async {
    await testNocterm('displays multiple stories', (tester) async {
      final stories = [
        createStory(id: 1, title: 'Story One', score: 100),
        createStory(id: 2, title: 'Story Two', score: 200),
        createStory(id: 3, title: 'Story Three', score: 300),
      ];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('Story One'));
      expect(tester.terminalState, containsText('Story Two'));
      expect(tester.terminalState, containsText('Story Three'));
    }, size: Size(80, 15));
  });

  test('StoryList displays relative time for recent stories', () async {
    await testNocterm('displays relative time', (tester) async {
      final twoHoursAgo =
          DateTime.now().subtract(Duration(hours: 2)).millisecondsSinceEpoch ~/
          1000;
      final stories = [createStory(time: twoHoursAgo)];

      await tester.pumpComponent(
        StoryList(stories: stories, selectedIndex: 0, isLoading: false),
      );

      expect(tester.terminalState, containsText('2h'));
    }, size: Size(80, 10));
  });
}
