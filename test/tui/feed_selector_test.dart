import 'package:nocterm/nocterm.dart';
import 'package:test/test.dart';

import 'package:hndart/src/api/hn_client.dart';
import 'package:hndart/src/tui/feed_selector.dart';

void main() {
  test('FeedSelector displays all feed tabs', () async {
    await testNocterm('displays all feed tabs', (tester) async {
      await tester.pumpComponent(
        FeedSelector(currentFeed: FeedType.top, onFeedSelected: (_) {}),
      );

      expect(tester.terminalState, containsText('[1:Top]'));
      expect(tester.terminalState, containsText('[2:New]'));
      expect(tester.terminalState, containsText('[3:Best]'));
      expect(tester.terminalState, containsText('[4:Ask]'));
      expect(tester.terminalState, containsText('[5:Show]'));
    }, size: Size(80, 3));
  });

  test('FeedSelector highlights active feed with yellow color', () async {
    await testNocterm('highlights active feed', (tester) async {
      await tester.pumpComponent(
        FeedSelector(currentFeed: FeedType.top, onFeedSelected: (_) {}),
      );

      expect(
        tester.terminalState,
        hasStyledText('[1:Top]', TextStyle(color: Colors.yellow)),
      );
    }, size: Size(80, 3));
  });

  test('FeedSelector highlights Best feed when selected', () async {
    await testNocterm('highlights Best feed', (tester) async {
      await tester.pumpComponent(
        FeedSelector(currentFeed: FeedType.best, onFeedSelected: (_) {}),
      );

      expect(
        tester.terminalState,
        hasStyledText('[3:Best]', TextStyle(color: Colors.yellow)),
      );
    }, size: Size(80, 3));
  });

  test('FeedSelector shows Search indicator when search is active', () async {
    await testNocterm('shows Search indicator', (tester) async {
      await tester.pumpComponent(
        FeedSelector(
          currentFeed: FeedType.top,
          onFeedSelected: (_) {},
          isSearchActive: true,
        ),
      );

      expect(tester.terminalState, containsText('[Search]'));
      expect(
        tester.terminalState,
        hasStyledText('[Search]', TextStyle(color: Colors.cyan)),
      );
    }, size: Size(80, 3));
  });

  test('FeedSelector dims inactive feeds', () async {
    await testNocterm('dims inactive feeds', (tester) async {
      await tester.pumpComponent(
        FeedSelector(currentFeed: FeedType.top, onFeedSelected: (_) {}),
      );

      expect(
        tester.terminalState,
        hasStyledText('[2:New]', TextStyle(color: Colors.grey)),
      );
    }, size: Size(80, 3));
  });
}
