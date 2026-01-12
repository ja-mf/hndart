import 'dart:io';

/// Simple service to open markdown previews in nvim via tmux split
class SimpleNvimPreview {
  String? _nvimPaneId;
  String? _currentTempFile;

  /// Check if we're running inside tmux
  Future<bool> isInTmux() async {
    final tmuxVar = Platform.environment['TMUX'];
    return tmuxVar != null && tmuxVar.isNotEmpty;
  }

  /// Find existing nvim pane ID if it exists
  Future<String?> _findNvimPane() async {
    try {
      final result = await Process.run('tmux', [
        'list-panes',
        '-F',
        '#{pane_id}:#{pane_current_command}',
      ]);

      if (result.exitCode == 0) {
        final lines = (result.stdout as String).split('\n');
        for (final line in lines) {
          if (line.contains(':nvim') || line.contains(':vim')) {
            final paneId = line.split(':')[0];
            return paneId;
          }
        }
      }
    } catch (e) {
      // Silently fail
    }
    return null;
  }

  /// Open or update nvim with markdown content
  Future<void> openInNvim(String title, String content) async {
    if (!await isInTmux()) {
      return; // Not in tmux, do nothing
    }

    // Create temp file
    final tempDir = Directory.systemTemp.createTempSync('hndart_preview_');
    final tempFile = File('${tempDir.path}/preview.md');
    
    // Write markdown content
    final markdown = '# $title\n\n$content';
    await tempFile.writeAsString(markdown);

    // Clean up old temp file if exists
    if (_currentTempFile != null) {
      try {
        final oldFile = File(_currentTempFile!);
        if (await oldFile.exists()) {
          await oldFile.delete();
        }
      } catch (e) {
        // Ignore cleanup errors
      }
    }
    _currentTempFile = tempFile.path;

    // Check if nvim pane already exists
    final existingPane = await _findNvimPane();

    if (existingPane != null) {
      // Reuse existing nvim pane - send :edit command
      _nvimPaneId = existingPane;
      await _sendKeysToNvim(':edit ${tempFile.path}\n');
    } else {
      // Create new vertical split with nvim
      final result = await Process.run('tmux', [
        'split-window',
        '-h',
        '-P',
        '-F',
        '#{pane_id}',
        'nvim',
        tempFile.path,
      ]);

      if (result.exitCode == 0) {
        _nvimPaneId = (result.stdout as String).trim();
      }
    }
  }

  /// Send keys to nvim pane
  Future<void> _sendKeysToNvim(String keys) async {
    if (_nvimPaneId == null) return;

    await Process.run('tmux', [
      'send-keys',
      '-t',
      _nvimPaneId!,
      keys,
    ]);
  }

  /// Clean up temp files
  void dispose() {
    if (_currentTempFile != null) {
      try {
        final file = File(_currentTempFile!);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (e) {
        // Ignore cleanup errors
      }
    }
  }
}
