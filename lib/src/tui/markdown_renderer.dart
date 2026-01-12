import 'package:nocterm/nocterm.dart';

/// Simple markdown renderer that converts markdown to styled nocterm components
class MarkdownRenderer {
  /// Parse a markdown line and return a styled Text component
  static Component renderLine(String line) {
    // Handle headers
    if (line.startsWith('#### ')) {
      return Text(
        line.substring(5),
        style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
      );
    }
    if (line.startsWith('### ')) {
      return Text(
        line.substring(4),
        style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
      );
    }
    if (line.startsWith('## ')) {
      return Text(
        line.substring(3),
        style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold),
      );
    }
    if (line.startsWith('# ')) {
      return Text(
        line.substring(2),
        style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold),
      );
    }
    
    // Handle code blocks
    if (line.trim().startsWith('```')) {
      return Text(line, style: TextStyle(color: Colors.grey));
    }
    
    // Handle list items
    if (line.trimLeft().startsWith('- ') || 
        line.trimLeft().startsWith('* ') ||
        line.trimLeft().startsWith('+ ')) {
      final indent = line.length - line.trimLeft().length;
      return Text(
        '${' ' * indent}• ${line.trimLeft().substring(2)}',
        style: TextStyle(color: Colors.white),
      );
    }
    
    // Handle numbered lists
    final numberedMatch = RegExp(r'^(\s*)(\d+)\.\s+(.+)$').firstMatch(line);
    if (numberedMatch != null) {
      final indent = numberedMatch.group(1)!;
      final number = numberedMatch.group(2)!;
      final content = numberedMatch.group(3)!;
      return Text('$indent$number. $content');
    }
    
    // Handle inline markdown (bold, italic, code, links)
    return _renderInline(line);
  }
  
  /// Render inline markdown elements
  static Component _renderInline(String line) {
    // Simple approach: detect if line has inline markdown
    // For complex inline parsing, we'd need to build a Row of Text widgets
    
    // For now, handle the most common cases with simple regex
    
    // If line has code blocks, highlight them
    if (line.contains('`')) {
      return _renderWithCode(line);
    }
    
    // If line has links, style them
    if (line.contains('[') && line.contains('](')) {
      return _renderWithLinks(line);
    }
    
    // If line has bold/italic, we'd need more complex parsing
    // For now, just return plain text
    return Text(line);
  }
  
  /// Render line with inline code blocks highlighted
  static Component _renderWithCode(String line) {
    final parts = <Component>[];
    final regex = RegExp(r'`([^`]+)`');
    var lastEnd = 0;
    
    for (final match in regex.allMatches(line)) {
      // Add text before code
      if (match.start > lastEnd) {
        parts.add(Text(line.substring(lastEnd, match.start)));
      }
      
      // Add code with styling
      parts.add(Text(
        match.group(1)!,
        style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
      ));
      
      lastEnd = match.end;
    }
    
    // Add remaining text
    if (lastEnd < line.length) {
      parts.add(Text(line.substring(lastEnd)));
    }
    
    return parts.isEmpty ? Text(line) : Row(children: parts);
  }
  
  /// Render line with links styled and shortened
  static Component _renderWithLinks(String line) {
    final parts = <Component>[];
    final regex = RegExp(r'\[([^\]]+)\]\(([^)]+)\)');
    var lastEnd = 0;
    
    for (final match in regex.allMatches(line)) {
      // Add text before link
      if (match.start > lastEnd) {
        parts.add(Text(line.substring(lastEnd, match.start)));
      }
      
      final linkText = match.group(1)!;
      final url = match.group(2)!;
      
      // Shorten URL for display
      final displayUrl = _shortenUrl(url);
      
      // Add link with styling
      parts.add(Text(
        linkText,
        style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
      ));
      parts.add(Text(' ('));
      parts.add(Text(
        displayUrl,
        style: TextStyle(color: Colors.brightBlue, fontWeight: FontWeight.dim),
      ));
      parts.add(Text(')'));
      
      lastEnd = match.end;
    }
    
    // Add remaining text
    if (lastEnd < line.length) {
      parts.add(Text(line.substring(lastEnd)));
    }
    
    return parts.isEmpty ? Text(line) : Row(children: parts);
  }
  
  /// Shorten URL for display
  static String _shortenUrl(String url) {
    // Remove protocol
    var short = url.replaceFirst(RegExp(r'^https?://'), '');
    
    // Remove www.
    short = short.replaceFirst('www.', '');
    
    // If too long, truncate with ellipsis
    if (short.length > 40) {
      short = '${short.substring(0, 37)}...';
    }
    
    return short;
  }
  
  /// Check if line contains an image reference
  static bool isImageLine(String line) {
    return line.trim().startsWith('![') && line.contains('](');
  }
  
  /// Extract image URL from markdown image syntax
  static String? extractImageUrl(String line) {
    final regex = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');
    final match = regex.firstMatch(line);
    if (match != null) {
      return match.group(2);
    }
    return null;
  }
}
