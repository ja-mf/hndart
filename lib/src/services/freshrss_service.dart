import 'dart:convert';
import 'package:http/http.dart' as http;

class FreshRSSService {
  final String baseUrl;
  final String username;
  final String password;
  String? _authToken;

  FreshRSSService({
    required this.baseUrl,
    required this.username,
    required this.password,
  });

  /// Authenticate and get auth token
  Future<void> authenticate() async {
    final url = Uri.parse('$baseUrl/api/greader.php/accounts/ClientLogin');
    
    final response = await http.post(
      url,
      body: {
        'Email': username,
        'Passwd': password,
      },
    );

    if (response.statusCode == 200) {
      // Parse response: "SID=...\nLSID=...\nAuth=..."
      final lines = response.body.split('\n');
      for (final line in lines) {
        if (line.startsWith('Auth=')) {
          _authToken = line.substring(5);
          break;
        }
      }
    } else {
      throw Exception('Failed to authenticate: ${response.statusCode}');
    }
  }

  /// Fetch starred items
  Future<List<HNFavorite>> fetchStarredItems({int count = 100}) async {
    if (_authToken == null) {
      await authenticate();
    }

    final url = Uri.parse(
      '$baseUrl/api/greader.php/reader/api/0/stream/contents/user/-/state/com.google/starred?n=$count',
    );

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'GoogleLogin auth=$_authToken',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body) as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>;
      
      final favorites = <HNFavorite>[];
      
      for (final item in items) {
        final favorite = _parseItem(item as Map<String, dynamic>);
        if (favorite != null) {
          favorites.add(favorite);
        }
      }
      
      return favorites;
    } else {
      throw Exception('Failed to fetch starred items: ${response.statusCode}');
    }
  }

  /// Parse a FreshRSS item and extract HN story ID if it's a HN link
  HNFavorite? _parseItem(Map<String, dynamic> item) {
    // Check if this is from Hacker News feed
    final origin = item['origin'] as Map<String, dynamic>?;
    final isHN = origin?['htmlUrl'] == 'https://news.ycombinator.com/';
    
    if (!isHN) return null;

    final title = item['title'] as String? ?? '';
    final summary = item['summary'] as Map<String, dynamic>?;
    final content = summary?['content'] as String? ?? '';
    final author = item['author'] as String? ?? '';
    final published = item['published'] as int? ?? 0;
    
    // Extract HN story ID from comments URL
    final hnUrlRegex = RegExp(r'https://news\.ycombinator\.com/item\?id=(\d+)');
    final match = hnUrlRegex.firstMatch(content);
    
    if (match == null) return null;
    
    final storyId = int.parse(match.group(1)!);
    
    // Extract article URL
    String? articleUrl;
    final articleUrlRegex = RegExp(r'Article URL: <a href="([^"]+)">');
    final articleMatch = articleUrlRegex.firstMatch(content);
    if (articleMatch != null) {
      articleUrl = articleMatch.group(1);
    }
    
    // Extract points and comments count
    int points = 0;
    int commentCount = 0;
    
    final pointsRegex = RegExp(r'Points: (\d+)');
    final pointsMatch = pointsRegex.firstMatch(content);
    if (pointsMatch != null) {
      points = int.parse(pointsMatch.group(1)!);
    }
    
    final commentsRegex = RegExp(r'# Comments: (\d+)');
    final commentsMatch = commentsRegex.firstMatch(content);
    if (commentsMatch != null) {
      commentCount = int.parse(commentsMatch.group(1)!);
    }
    
    return HNFavorite(
      storyId: storyId,
      title: title,
      url: articleUrl,
      author: author,
      points: points,
      commentCount: commentCount,
      timestamp: published,
    );
  }
}

class HNFavorite {
  final int storyId;
  final String title;
  final String? url;
  final String author;
  final int points;
  final int commentCount;
  final int timestamp;

  HNFavorite({
    required this.storyId,
    required this.title,
    this.url,
    required this.author,
    required this.points,
    required this.commentCount,
    required this.timestamp,
  });
}
