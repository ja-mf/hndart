import 'dart:convert';
import 'dart:io';
import 'package:html/parser.dart' as html_parser;
import 'package:html2md/html2md.dart' as html2md;

import '../models/extracted_article.dart';

class ArticleExtractor {
  static const String _rdrviewPath = '~/gh/rdrview/rdrview';

  /// Extract article content from URL using rdrview
  Future<ExtractedArticle> extract(String url) async {
    try {
      // Expand ~ in path
      final home = Platform.environment['HOME'] ?? '';
      final rdrviewFullPath = _rdrviewPath.replaceFirst('~', home);

      // Check if rdrview exists
      if (!await File(rdrviewFullPath).exists()) {
        return ExtractedArticle.error(
          url,
          'rdrview not found at $rdrviewFullPath',
        );
      }

      // Call rdrview with -H flag to get HTML output
      final result = await Process.run(
        rdrviewFullPath,
        ['-H', '--disable-sandbox', url],
        runInShell: false,
      );

      if (result.exitCode != 0) {
        return ExtractedArticle.error(
          url,
          'rdrview failed: ${result.stderr}',
        );
      }

      final htmlContent = result.stdout as String;

      if (htmlContent.isEmpty) {
        return ExtractedArticle.error(
          url,
          'No content extracted from URL',
        );
      }

      // Parse HTML to extract title
      final document = html_parser.parse(htmlContent);
      final titleElement = document.querySelector('h1') ??
          document.querySelector('title') ??
          document.querySelector('h2');
      final title = titleElement?.text.trim() ?? 'Untitled Article';

      // Convert HTML to Markdown
      final markdown = html2md.convert(htmlContent);

      // Render with glow for styled output
      final rendered = await renderWithGlow(markdown);

      return ExtractedArticle(
        url: url,
        title: title,
        content: htmlContent,
        markdown: markdown,
        rendered: rendered,
        extractedAt: DateTime.now(),
      );
    } catch (e) {
      return ExtractedArticle.error(
        url,
        'Extraction failed: $e',
      );
    }
  }

  /// Render markdown with glow for styled output
  Future<String> renderWithGlow(String markdown, {int width = 80}) async {
    try {
      // Start glow process
      final process = await Process.start(
        'glow',
        ['-s', 'dark', '-w', width.toString()],
        runInShell: true,
      );

      // Write markdown to stdin
      process.stdin.write(markdown);
      await process.stdin.close();

      // Read output
      final output = await process.stdout.transform(utf8.decoder).join();
      final exitCode = await process.exitCode;

      if (exitCode == 0) {
        return output;
      }

      // Fallback to plain markdown if glow fails
      return markdown;
    } catch (e) {
      // Glow not available, return plain markdown
      return markdown;
    }
  }

  /// Check if rdrview is available
  Future<bool> isAvailable() async {
    try {
      final home = Platform.environment['HOME'] ?? '';
      final rdrviewFullPath = _rdrviewPath.replaceFirst('~', home);
      return await File(rdrviewFullPath).exists();
    } catch (e) {
      return false;
    }
  }
}
