import 'package:nocterm/nocterm.dart';

import '../models/extracted_article.dart';

class ArticlePreview extends StatelessComponent {
  final ExtractedArticle? article;
  final bool isLoading;
  final ScrollController? scrollController;
  final bool showHeader; // Whether to show title and URL

  const ArticlePreview({
    this.article,
    required this.isLoading,
    this.scrollController,
    this.showHeader = true,
  });

  @override
  Component build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Extracting article...',
              style: TextStyle(color: Colors.cyan),
            ),
            SizedBox(height: 1),
            Text(
              'Using rdrview + html2md',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.dim),
            ),
          ],
        ),
      );
    }

    if (article == null) {
      return Center(
        child: Text(
          'No article to preview',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    if (!article!.success) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Failed to extract article',
              style: TextStyle(color: Colors.red),
            ),
            SizedBox(height: 1),
            Text(
              article!.error ?? 'Unknown error',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.dim,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) _buildHeader(),
        Expanded(child: _buildContent()),
      ],
    );
  }

  Component _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            article!.title,
            style: TextStyle(
              color: Colors.yellow,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            article!.url,
            style: TextStyle(
              color: Colors.cyan,
              fontWeight: FontWeight.dim,
            ),
          ),
        ],
      ),
    );
  }

  Component _buildContent() {
    // Display markdown content (glow rendering disabled due to ANSI parsing complexity)
    // Plain markdown is clean and readable in terminal
    final lines = article!.markdown.split('\n');

    return ListView.builder(
      controller: scrollController,
      itemCount: lines.length,
      itemBuilder: (context, index) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Text(lines[index]),
        );
      },
    );
  }
}
