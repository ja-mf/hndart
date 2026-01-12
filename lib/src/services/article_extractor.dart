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

      // Note: Glow rendering disabled because nocterm doesn't parse ANSI codes
      // Plain markdown is clean and readable in terminal

      return ExtractedArticle(
        url: url,
        title: title,
        content: htmlContent,
        markdown: markdown,
        rendered: markdown, // Use markdown directly instead of glow output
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
      // Try common glow installation paths
      final glowPaths = [
        '/opt/homebrew/bin/glow',
        '/usr/local/bin/glow',
      ];

      String? glowPath;
      for (final path in glowPaths) {
        if (await File(path).exists()) {
          glowPath = path;
          break;
        }
      }

      // If not found in common paths, try PATH
      if (glowPath == null) {
        try {
          final result = await Process.run('which', ['glow']);
          if (result.exitCode == 0) {
            glowPath = (result.stdout as String).trim();
          }
        } catch (_) {
          // which failed, glow not available
          return markdown;
        }
      }

      if (glowPath == null || glowPath.isEmpty) {
        return markdown;
      }

      // Start glow process with ANSI color output
      final process = await Process.start(
        glowPath,
        ['-s', 'dark', '-w', width.toString()],
        runInShell: false,
      );

      // Write markdown to stdin
      process.stdin.write(markdown);
      await process.stdin.close();

      // Read output
      final output = await process.stdout.transform(utf8.decoder).join();
      final exitCode = await process.exitCode;

      if (exitCode == 0 && output.isNotEmpty) {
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
