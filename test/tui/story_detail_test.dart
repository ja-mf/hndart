import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

import 'package:hndart/src/models/comment.dart';
import 'package:hndart/src/models/story.dart';
import 'package:hndart/src/tui/app.dart';
import 'package:hndart/src/tui/story_detail.dart';

void main() {
  // Helper to create test story
  Story createStory({
    int id = 1,
    String title = 'Test Story Title',
    String? url = 'https://example.com',
    String author = 'testauthor',
    int score = 100,
    int commentCount = 50,
  }) {
    return Story(
      id: id,
      title: title,
      url: url,
      author: author,
      score: score,
      time: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      commentCount: commentCount,
    );
  }

  // Helper to create test comment
  Comment createComment({
    int id = 1,
    String author = 'commenter',
    String text = 'This is a test comment',
    List<Comment> replies = const [],
  }) {
    return Comment(
      id: id,
      author: author,
      text: text,
      time: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      replies: replies,
    );
  }

  // Story header tests
  test('StoryDetail displays story title', () async {
    await testNocterm('displays story title', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(title: 'Amazing Dart Framework'),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('Amazing Dart Framework'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays story score with points label', () async {
    await testNocterm('displays score', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(score: 256),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('256 points'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays story author', () async {
    await testNocterm('displays author', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(author: 'johndoe'),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('johndoe'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays comment count', () async {
    await testNocterm('displays comment count', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(commentCount: 42),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('42 comments'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays story URL when present', () async {
    await testNocterm('displays URL', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(url: 'https://dart.dev'),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('https://dart.dev'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays divider line', () async {
    await testNocterm('displays divider', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('─'));
    }, size: Size(80, 20));
  });

  // Comments section tests
  test('StoryDetail shows loading message when loading comments', () async {
    await testNocterm('shows loading comments', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: true,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('Loading comments...'));
    }, size: Size(80, 20));
  });

  test('StoryDetail shows no comments message when empty', () async {
    await testNocterm('shows no comments', (tester) async {
      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('No comments yet'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays comment author', () async {
    await testNocterm('displays comment author', (tester) async {
      final comments = [createComment(author: 'alice')];

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: comments,
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('alice'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays comment text', () async {
    await testNocterm('displays comment text', (tester) async {
      final comments = [createComment(text: 'This is my insightful comment')];

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: comments,
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(
        tester.terminalState,
        containsText('This is my insightful comment'),
      );
    }, size: Size(80, 20));
  });

  test('StoryDetail displays reply count when comment has replies', () async {
    await testNocterm('displays reply count', (tester) async {
      final replies = [
        createComment(id: 2, text: 'Reply 1'),
        createComment(id: 3, text: 'Reply 2'),
      ];
      final comments = [createComment(id: 1, replies: replies)];

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: comments,
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('[2 replies]'));
    }, size: Size(80, 20));
  });

  test('StoryDetail displays singular reply for one reply', () async {
    await testNocterm('displays singular reply', (tester) async {
      final replies = [createComment(id: 2, text: 'Single reply')];
      final comments = [createComment(id: 1, replies: replies)];

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: comments,
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('[1 reply]'));
    }, size: Size(80, 20));
  });

  test('StoryDetail highlights selected comment', () async {
    await testNocterm('highlights selected comment', (tester) async {
      final comments = [
        createComment(id: 1, author: 'first'),
        createComment(id: 2, author: 'second'),
      ];

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: comments,
          selectedCommentIndex: 1,
          isLoadingComments: false,
          depth: 0,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(
        tester.terminalState,
        hasStyledText('second', TextStyle(color: Colors.brightGreen)),
      );
    }, size: Size(80, 20));
  });

  // Nested comments tests
  test(
    'StoryDetail shows parent comment context when drilling into replies',
    () async {
      await testNocterm('shows parent context', (tester) async {
        final parentComment = createComment(
          author: 'parentuser',
          text: 'This is the parent comment text',
        );

        await tester.pumpComponent(
          StoryDetail(
            story: createStory(),
            comments: [],
            selectedCommentIndex: 0,
            isLoadingComments: false,
            depth: 1,
            parentComment: parentComment,
            sortMode: CommentSortMode.none,
          ),
        );

        expect(tester.terminalState, containsText('Replying to'));
        expect(tester.terminalState, containsText('parentuser'));
      }, size: Size(80, 20));
    },
  );

  test('StoryDetail shows no replies message at depth > 0', () async {
    await testNocterm('shows no replies', (tester) async {
      final parentComment = createComment();

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 1,
          parentComment: parentComment,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('No replies'));
    }, size: Size(80, 20));
  });

  test('StoryDetail shows depth indicator', () async {
    await testNocterm('shows depth indicator', (tester) async {
      final parentComment = createComment();

      await tester.pumpComponent(
        StoryDetail(
          story: createStory(),
          comments: [],
          selectedCommentIndex: 0,
          isLoadingComments: false,
          depth: 2,
          parentComment: parentComment,
          sortMode: CommentSortMode.none,
        ),
      );

      expect(tester.terminalState, containsText('depth 2'));
    }, size: Size(80, 20));
  });
}
