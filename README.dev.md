# HNDart Development

**Quick Links:**
- 📋 **Feature Planning**: [`hndart.org`](hndart.org) - Org-mode roadmap with all TODOs
- 📖 **Development Guide**: [`DEVELOPMENT.md`](DEVELOPMENT.md) - Complete workflow and standards
- 🤖 **AI Assistant Guide**: [`.github/CLAUDE.md`](.github/CLAUDE.md) - Quick reference for Claude/Copilot

## For AI Assistants

**Read these files in order before any development work:**

1. **`.github/CLAUDE.md`** - Critical rules and quick commands
2. **`DEVELOPMENT.md`** - Full development workflow
3. **`hndart.org`** - Feature status and TODOs

## For Human Developers

### Quick Start

```bash
# Clone and setup
git clone <your-fork>
cd hndart
dart pub get

# Start development
git checkout dev/all-features
dart run bin/hndart.dart
```

### Branch Overview

- **`dev/all-features`** ← Work here (all features integrated)
- **`feature/*`** ← Read-only until PR preparation
- **`main`** ← Upstream original

### Next Features to Implement

See `hndart.org` section "TODO Future Improvements":

1. **Keyboard Shortcuts Help Screen** (`?` key) - High priority
2. **Local Filter for Current Feed** (Ctrl+F) - Medium priority

### Development Cycle

```bash
# 1. Work in dev branch
git checkout dev/all-features

# 2. Implement feature (check hndart.org first)
# ... code ...

# 3. Test
dart analyze lib/

# 4. Commit
git commit -m "feat: description"

# 5. Update docs (mark TODO as DONE in hndart.org)
git commit -m "docs: mark feature as done"
```

### Preparing PRs

Only when ready to submit to upstream:

```bash
# Update specific feature branch
git checkout feature/ui-improvements
git rebase main

# Test standalone
dart analyze lib/
# Manual testing

# Push and create PR
git push origin feature/ui-improvements
```

See `DEVELOPMENT.md` for complete PR workflow.

## Documentation Structure

| File | Purpose | Format | Audience |
|------|---------|--------|----------|
| `hndart.org` | Feature planning, TODOs, status | Org-mode | Human + AI |
| `DEVELOPMENT.md` | Complete dev guide, workflow | Markdown | Human + AI |
| `.github/CLAUDE.md` | Quick AI assistant rules | Markdown | AI assistants |
| `README.dev.md` | This file - overview | Markdown | Human + AI |
| `README.md` | User-facing documentation | Markdown | Users |

## Code Organization

```
lib/src/
├── api/          # HN API, Algolia search
├── models/       # Data models
├── services/     # Business logic
│   ├── article_extractor.dart
│   ├── favorites_service.dart
│   ├── freshrss_service.dart
│   ├── poll_service.dart
│   └── simple_nvim_preview.dart
└── tui/          # Terminal UI components
    ├── app.dart              # Main app state
    ├── story_list.dart
    ├── story_detail.dart
    ├── article_preview.dart
    ├── feed_selector.dart
    ├── search_view.dart
    └── markdown_renderer.dart
```

## Testing

```bash
# Analyze code
dart analyze lib/

# Run tests (when available)
dart test

# Manual test
dart run bin/hndart.dart
```

## External Dependencies

| Dependency | Status | Used For |
|------------|--------|----------|
| `nocterm` | Required | TUI framework |
| `http` | Required | API calls |
| `sqflite_common_ffi` | Required | Local favorites |
| `rdrview` | Optional | Article preview |
| `tmux` + `nvim` | Optional | Nvim preview |
| FreshRSS server | Optional | Favorites sync |

## Configuration

```bash
# FreshRSS (optional)
export FRESHRSS_URL=http://bugger:8080
export FRESHRSS_USER=jam
export FRESHRSS_PASS=mongoose
```

## Getting Help

1. Check `hndart.org` for feature documentation
2. Read `DEVELOPMENT.md` for workflow details
3. Look at existing code for patterns
4. Ask in issues/discussions

## Contributing

This is a fork with custom features. PRs will be submitted to upstream in this order:

1. `feature/ui-improvements` - UI fixes
2. `feature/story-text` - Story body display
3. `feature/tree-view-nav` - Navigation improvements
4. `feature/comment-sorting` - Comment sorting
5. `feature/story-sorting` - Story sorting
6. `feature/article-preview` - Article preview
7. `feature/polling-service` - Polling service
8. `feature/nvim-preview` - Nvim integration
9. `feature/freshrss-favorites` - Favorites sync

See `hndart.org` for complete PR strategy.
