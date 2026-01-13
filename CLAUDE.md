# Instructions for Claude (and other AI assistants)

## CRITICAL: Read This First

1. **Always work in `dev/all-features` branch** - This is the main development branch
2. **Never commit to feature branches** - They are read-only until PR preparation
3. **Check `hndart.org` before implementing** - See if feature is already planned
4. **Read `DEVELOPMENT.md`** - Contains full development workflow and standards

## Quick Commands

### Before Starting Any Work
```bash
git checkout dev/all-features
git status  # Ensure clean working tree
```

### After Making Changes
```bash
dart analyze lib/  # Must pass with no issues
git add <files>
git commit -m "type: description"  # Use conventional commits
```

### When Feature is Complete
Update `hndart.org` to mark TODO as DONE.

## Branch Rules

- ✅ **DO**: Commit to `dev/all-features`
- ❌ **DON'T**: Commit to `main` or `feature/*` branches
- ❌ **DON'T**: Create new branches without permission

## File Organization

- Services: `lib/src/services/`
- Models: `lib/src/models/`
- UI Components: `lib/src/tui/`
- Documentation: `hndart.org` (org-mode), `DEVELOPMENT.md` (markdown)

## Testing Requirements

Every commit must:
1. Pass `dart analyze lib/` with no issues
2. Be manually tested if UI-related
3. Not break existing functionality

## Code Style

- Follow existing patterns in codebase
- Minimal comments (code should be self-documenting)
- Descriptive variable names
- Small, focused functions

## Typical Workflow Example

```bash
# 1. Ensure on correct branch
git checkout dev/all-features

# 2. Create/modify files
touch lib/src/tui/new_component.dart
# ... implement feature ...

# 3. Test
dart analyze lib/

# 4. Commit
git add lib/src/tui/new_component.dart lib/src/tui/app.dart
git commit -m "feat: add new component for X

Implements feature Y from hndart.org TODO list.
Integrates with existing Z component."

# 5. Update docs
# Edit hndart.org to mark TODO as DONE
git add hndart.org
git commit -m "docs: mark feature X as done"
```

## When in Doubt

1. Check `DEVELOPMENT.md` for detailed guidelines
2. Check `hndart.org` for feature plans and status
3. Look at existing code for patterns
4. Ask the human developer

## Common Mistakes to Avoid

- ❌ Creating feature branches for new work
- ❌ Committing to wrong branch
- ❌ Not testing before committing
- ❌ Making huge commits with many unrelated changes
- ❌ Ignoring existing code patterns
- ❌ Adding dependencies without discussion

## Documentation Updates

When completing a TODO:
1. Edit `hndart.org`
2. Change `TODO` to `DONE`
3. Add `CLOSED: [date]` timestamp
4. Commit with `docs:` prefix

## Remember

**The goal is clean, tested, well-organized code that follows the existing patterns and branch structure.**
