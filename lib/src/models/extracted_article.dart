class ExtractedArticle {
  final String url;
  final String title;
  final String content; // HTML content from rdrview
  final String markdown; // Converted markdown
  final DateTime extractedAt;
  final bool success;
  final String? error;

  ExtractedArticle({
    required this.url,
    required this.title,
    required this.content,
    required this.markdown,
    required this.extractedAt,
    this.success = true,
    this.error,
  });

  factory ExtractedArticle.error(String url, String error) {
    return ExtractedArticle(
      url: url,
      title: 'Error',
      content: '',
      markdown: '',
      extractedAt: DateTime.now(),
      success: false,
      error: error,
    );
  }
}
