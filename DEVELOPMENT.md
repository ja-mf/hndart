# HNDart Development Guide

> **For AI Assistants (Claude, Copilot, etc.)**: This document describes the development workflow, branch organization, and coding standards for this project. Always consult this file before making changes.

## Quick Reference

- **Main Development Branch**: `dev/all-features`
- **Feature Branches**: See `hndart.org` for complete list
- **Documentation**: `hndart.org` (org-mode format)
- **Daily Work**: Always use `dev/all-features` unless preparing a specific PR

## Branch Organization

### Current Structure

```
main (upstream original)
 └─ dev/all-features (YOUR DAILY DRIVER - use this for all development)
     ├─ All 9 features merged
     ├─ Fully tested and working
     └─ Rebase on main periodically
```

### Feature Branches (for PR submission only)

```
Layer 1: Foundation
├─ feature/ui-improvements (base: main)
├─ feature/story-text (base: feature/ui-improvements)
└─ feature/tree-view-nav (base: feature/story-text)

Layer 2: Dependent Features
├─ feature/comment-sorting (base: feature/tree-view-nav)
└─ feature/story-sorting (base: feature/comment-sorting)

Layer 3: Independent Features
├─ feature/article-preview (base: feature/story-sorting)
└─ feature/polling-service (base: feature/article-preview)

Layer 4: Advanced Features
├─ feature/nvim-preview (base: feature/polling-service)
└─ feature/freshrss-favorites (base: feature/polling-service)
```

**Important**: Feature branches are **read-only** until preparing PRs. All development happens in `dev/all-features`.

## Development Workflow

### Starting Work

```bash
# Always start here
git checkout dev/all-features

# Ensure you're up to date
git pull origin dev/all-features

# Start coding!
```

### Making Changes

1. **Always work in `dev/all-features`**
2. Make small, focused commits
3. Test frequently with `dart analyze lib/`
4. Run manual tests in terminal

### Committing Code

```bash
# Stage your changes
git add <files>

# Write a descriptive commit message
git commit -m "feat: add keyboard shortcuts help screen

Implements '?' key to show overlay with all shortcuts.
Grouped by context (list view, detail view, preview mode).
Closes #TODO-1 from hndart.org"
```

### Commit Message Format

Use conventional commits:

- `feat:` - New feature
- `fix:` - Bug fix
- `refactor:` - Code restructuring
- `docs:` - Documentation changes
- `test:` - Adding/fixing tests
- `chore:` - Maintenance tasks

## Preparing Features for PR

**Only do this when ready to submit to upstream!**

```bash
# 1. Update the specific feature branch
git checkout feature/ui-improvements
git rebase main  # Ensure it's based on latest main

# 2. Review commits
git log --oneline main..HEAD

# 3. Clean up if needed
git rebase -i main  # Squash, reword, reorder commits

# 4. Test the feature branch standalone
dart analyze lib/
dart test
# Manual testing

# 5. Push to your fork
git push origin feature/ui-improvements

# 6. Create PR on GitHub

# 7. Go back to development branch
git checkout dev/all-features
```

## Code Organization

### File Structure

```
lib/
├── src/
│   ├── api/           # HN API client, Algolia search
│   ├── models/        # Data models (Story, Comment, etc.)
│   ├── services/      # Business logic services
│   │   ├── article_extractor.dart
│   │   ├── favorites_service.dart
│   │   ├── freshrss_service.dart
│   │   ├── poll_service.dart
│   │   └── simple_nvim_preview.dart
│   └── tui/           # Terminal UI components
│       ├── app.dart              # Main application state
│       ├── story_list.dart       # Story list view
│       ├── story_detail.dart     # Comment thread view
│       ├── article_preview.dart  # Article preview view
│       ├── feed_selector.dart    # Top bar feed tabs
│       ├── search_view.dart      # Algolia search
│       └── markdown_renderer.dart
├── hndart.dart        # Library exports
└── main.dart          # Entry point (in bin/)
```

### Adding New Features

When implementing features from `hndart.org`:

1. **Work in `dev/all-features`**
2. Create necessary files in appropriate directories:
   - Services → `lib/src/services/`
   - Models → `lib/src/models/`
   - UI Components → `lib/src/tui/`
3. Follow existing patterns in codebase
4. Update `hndart.org` to mark progress
5. Test thoroughly before committing

### Example: Adding Keyboard Shortcuts Help

```bash
# 1. Start in dev branch
git checkout dev/all-features

# 2. Create new component
touch lib/src/tui/shortcuts_help.dart

# 3. Implement the feature
# ... code in shortcuts_help.dart ...
# ... integrate in app.dart ...

# 4. Test
dart analyze lib/
# Manual test in terminal

# 5. Commit
git add lib/src/tui/shortcuts_help.dart lib/src/tui/app.dart
git commit -m "feat: add keyboard shortcuts help screen

Press '?' to show overlay with all keyboard shortcuts.
Shortcuts grouped by context (list/detail/preview views).
Implements TODO #1 from hndart.org"

# 6. Update documentation
# Edit hndart.org to mark TODO as DONE
git add hndart.org
git commit -m "docs: mark shortcuts help as done in hndart.org"
```

## Code Style

### General Principles

- **Minimal comments** - Code should be self-documenting
- **Descriptive names** - `selectedStoryIndex` not `idx`
- **Small functions** - Single responsibility
- **Follow existing patterns** - Match the codebase style

### Dart Specifics

```dart
// Good - descriptive, follows existing style
Future<void> _toggleFavorite(Story story) async {
  final isStarred = _favoritesService.isStoryStarred(story.id);
  
  if (isStarred) {
    await _favoritesService.unstarStory(story.id);
    setState(() {});
  } else {
    await _favoritesService.starStory(
      storyId: story.id,
      title: story.title,
      url: story.url,
    );
    setState(() {});
  }
}

// Bad - unclear, poor naming
Future<void> tf(Story s) async {
  var x = _fs.isStar(s.id);
  if (x) {
    await _fs.unstar(s.id); setState(() {});
  } else {
    await _fs.star(s.id, s.title, s.url); setState(() {});
  }
}
```

### UI Components

- Use `StatefulComponent` for stateful widgets (nocterm framework)
- Use `StatelessComponent` for static widgets
- Keep components focused - one responsibility
- Pass dependencies explicitly via constructor

### Services

- Pure business logic, no UI code
- Async operations use `Future<T>`
- Services are singletons or dependency-injected
- Handle errors gracefully, return `bool` for success/failure

## Testing

### Before Every Commit

```bash
# 1. Analyze code
dart analyze lib/

# 2. Run tests (if any exist)
dart test

# 3. Manual testing
dart run bin/hndart.dart
# Test the feature you changed
# Test related features that might be affected
```

### Testing Checklist for Major Features

- [ ] Compiles without errors
- [ ] All keyboard shortcuts work
- [ ] UI renders correctly
- [ ] No visual glitches
- [ ] Services handle errors gracefully
- [ ] External dependencies work (or fail gracefully if missing)
- [ ] Works with different terminal sizes
- [ ] Memory usage reasonable (no leaks)

## External Dependencies

| Dependency | Status | Feature | Fallback |
|------------|--------|---------|----------|
| `nocterm` | Required | TUI framework | None |
| `http` | Required | API calls | None |
| `sqflite_common_ffi` | Required | Local favorites DB | None |
| `rdrview` | Optional | Article preview | Shows error message |
| `tmux` | Optional | Nvim preview | Feature disabled |
| `nvim` | Optional | Nvim preview | Feature disabled |
| FreshRSS server | Optional | Favorites sync | Local-only mode |

## Configuration

### Environment Variables

```bash
# FreshRSS (optional - defaults to jam's setup)
export FRESHRSS_URL=http://bugger:8080
export FRESHRSS_USER=jam
export FRESHRSS_PASS=mongoose
```

### Data Files

- `~/.hndart/favorites.db` - Local favorites SQLite database
- Future: `~/.hndart/config.toml` - User configuration

## Current TODOs

See `hndart.org` section "TODO Future Improvements" for the complete list.

**High Priority:**
1. Keyboard shortcuts help screen (`?` key)
2. Local filter for current feed (Ctrl+F)

## Common Tasks

### Updating from Upstream

```bash
# Get latest from original repo
git checkout main
git pull upstream main

# Update dev branch
git checkout dev/all-features
git rebase main

# If conflicts, resolve and continue
git rebase --continue
```

### Adding a New Service

1. Create file in `lib/src/services/my_service.dart`
2. Follow existing service patterns
3. Add to `lib/hndart.dart` exports if needed
4. Initialize in `app.dart` `initState()`
5. Dispose in `app.dart` `dispose()`
6. Test thoroughly

### Adding a New UI Component

1. Create file in `lib/src/tui/my_component.dart`
2. Use `StatelessComponent` or `StatefulComponent`
3. Import in parent component
4. Integrate into component tree
5. Test rendering and interactions

## Git Best Practices

### DO

- ✅ Work in `dev/all-features` for all development
- ✅ Write descriptive commit messages
- ✅ Make small, focused commits
- ✅ Test before committing
- ✅ Update `hndart.org` when completing TODOs
- ✅ Keep commits clean (no debugging artifacts)

### DON'T

- ❌ Commit directly to feature branches (except when preparing PRs)
- ❌ Commit to `main` directly
- ❌ Push sensitive data (API keys, passwords)
- ❌ Commit commented-out code
- ❌ Make huge commits with unrelated changes
- ❌ Force push to shared branches

## Questions?

- Check `hndart.org` for feature documentation
- Look at existing code for patterns
- Ask the human developer for clarification

## For AI Assistants

When asked to implement a feature:

1. **Check `hndart.org`** first - is it already planned/documented?
2. **Use `dev/all-features` branch** - never commit to feature branches directly
3. **Follow existing patterns** - examine similar features in the codebase
4. **Test your changes** - always run `dart analyze lib/` before committing
5. **Update documentation** - mark TODOs as DONE in `hndart.org`
6. **Ask before big changes** - if restructuring significantly, confirm with developer

### Example Interaction

**Human**: "Add a keyboard shortcuts help screen"

**AI Should**:
1. Check `hndart.org` - yes, it's TODO #1
2. Ensure on `dev/all-features` branch
3. Create `lib/src/tui/shortcuts_help.dart`
4. Integrate into `lib/src/tui/app.dart`
5. Test with `dart analyze lib/`
6. Commit with message: `feat: add keyboard shortcuts help screen`
7. Update `hndart.org` to mark TODO as DONE
8. Commit docs: `docs: mark shortcuts help as done in hndart.org`

**AI Should NOT**:
- Create a new feature branch
- Work in `main` or a feature branch
- Skip testing
- Ignore the existing code patterns
