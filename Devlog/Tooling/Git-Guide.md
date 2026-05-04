# Git Workflow Guide - Solo Developer Best Practices

Complete guide for managing Git repositories as a solo developer, covering branches, commits, pushes, and testing workflows.

---

## Branch Structure

### Recommended Branch Organization:
```
main (production - always stable)
  ├── feature/inventory
  ├── feature/ice-slide
  └── bugfix/login-error
```

### Branch Types:
- **`main`** - Production code (always stable)
- **`feature/*`** - New features (e.g., `feature/inventory`, `feature/ice-slide`)
- **`bugfix/*`** - Production bug fixes (e.g., `bugfix/inventory-crash`)
- **No separate test branch** - Test on feature branches instead

---

## Daily Workflow

### Morning: Start Work
```bash
# 1. Update main
git checkout main
git pull origin main

# 2. Create or switch to feature branch
git checkout -b feature/inventory
# or if exists:
git checkout feature/inventory
git pull origin feature/inventory  # If worked on another computer
```

### During Work: Commit Often
```bash
# Make progress
git add .
git commit -m "Add inventory UI components"

# More progress
git add .
git commit -m "Add inventory data structure"

# Push for backup
git push origin feature/inventory
```

### End of Day: Push
```bash
# Push all your work
git push origin feature/inventory
```

---

## Commit Best Practices

### Commit Often:
- ✅ Small, logical units
- ✅ Meaningful messages
- ✅ Working code only
- ✅ Commit at logical stopping points

### Good Commit Messages:
```bash
git commit -m "Add inventory UI with grid layout"
git commit -m "Fix inventory crash when opening"
git commit -m "Add ice slide movement physics"
```

### Bad Commit Messages:
```bash
git commit -m "fix"        # Too vague
git commit -m "update"      # Not descriptive
git commit -m "asdf"        # Meaningless
```

---

## Push Best Practices

### Push Regularly:
- ✅ After each work session
- ✅ Before switching branches
- ✅ At end of day (backup)
- ✅ When feature is complete

### Why Push:
- Backup your work
- Access from other computers
- Safety net if computer breaks

---

## Feature Branch Workflow

### Complete Workflow:

#### Start Feature:
```bash
git checkout main
git pull origin main
git checkout -b feature/inventory
```

#### Work on Feature:
```bash
# Make changes
git add .
git commit -m "Descriptive message"
git push origin feature/inventory  # Backup
```

#### Test with Latest Main:
```bash
# Get latest main
git checkout main
git pull origin main

# Merge main INTO feature (for testing)
git checkout feature/inventory
git merge main  # Main stays unchanged!

# Test on feature branch
# Fix conflicts if any
```

#### Finish Feature:
```bash
# Final push
git push origin feature/inventory

# Merge to main
git checkout main
git pull origin main
git merge feature/inventory
git push origin main

# Clean up (optional)
git branch -d feature/inventory
git push origin --delete feature/inventory
```

---

## Bugfix Branch Workflow

### When Bug is Found:
```bash
# 1. Create bugfix from main
git checkout main
git pull origin main
git checkout -b bugfix/inventory-crash

# 2. Fix bug
git add .
git commit -m "Fix inventory crash when opening"
git push origin bugfix/inventory-crash

# 3. Merge to main
git checkout main
git merge bugfix/inventory-crash
git push origin main

# 4. Clean up
git branch -d bugfix/inventory-crash
git push origin --delete bugfix/inventory-crash
```

---

## Testing Workflow

### How to Test Before Merging:

#### Step 1: Merge Main into Feature
```bash
git checkout main
git pull origin main
git checkout feature/inventory
git merge main  # Merge main INTO feature (main stays clean)
```

#### Step 2: Test on Feature Branch
- Feature branch now has: your work + main's changes
- Test everything works together
- Main is still unchanged

#### Step 3: If Tests Pass, Merge Feature to Main
```bash
git checkout main
git merge feature/inventory
git push origin main
```

#### Step 4: If Tests Fail, Fix on Feature Branch
```bash
# Fix issues on feature branch
git add .
git commit -m "Fix conflicts with main"
# Test again
```

---

## Important Concepts

### Merge Direction:
- **Merge main → feature** (for testing) - Main stays clean
- **Merge feature → main** (when ready) - Main gets your feature

### Feature Isolation:
- Work on features separately (development isolation)
- Merge main regularly to test integration
- Fix conflicts early on your branch

### Pull Before Push:
- Always pull main before starting work
- Always pull before pushing
- Prevents conflicts and errors

---

## Quick Reference Commands

### Daily Commands:
```bash
# Start work
git checkout main
git pull origin main
git checkout feature/inventory

# Work
git add .
git commit -m "Message"
git push origin feature/inventory

# Test
git checkout main
git pull origin main
git checkout feature/inventory
git merge main
# Test, then merge to main if good
```

### View History:
```bash
git log --graph --all --decorate --oneline
```

### Check Status:
```bash
git status
git branch
```

---

## Common Scenarios

### Scenario 1: Starting New Feature
```bash
git checkout main
git pull origin main
git checkout -b feature/inventory
# ... work ...
git add .
git commit -m "Add inventory"
git push origin feature/inventory
```

### Scenario 2: Testing Feature with Latest Main
```bash
git checkout main
git pull origin main
git checkout feature/inventory
git merge main  # Get latest main into feature
# Test on feature branch
```

### Scenario 3: Finishing Feature
```bash
git push origin feature/inventory
git checkout main
git pull origin main
git merge feature/inventory
git push origin main
```

### Scenario 4: Bug Fix
```bash
git checkout main
git pull origin main
git checkout -b bugfix/inventory-crash
# ... fix ...
git add .
git commit -m "Fix bug"
git push origin bugfix/inventory-crash
git checkout main
git merge bugfix/inventory-crash
git push origin main
```

---

## Understanding Git Output

### Reading `git log`:
```
* commit abc123... (HEAD -> main, origin/main)
```

**Translation:**
- `HEAD` = You are here (current commit)
- `-> main` = On your local main branch
- `origin/main` = Also on GitHub's main branch
- **Meaning:** Local and remote are in sync ✅

### Branch States:
- `(HEAD -> main)` - On local main, not pushed yet
- `(HEAD -> main, origin/main)` - Synced with GitHub
- `(HEAD -> feature/inventory)` - On feature branch
- `(origin/main)` - On GitHub, not your current branch

---

## Restoring a folder or file from the latest commit (`HEAD`)

Use this when you **deleted** tracked files by mistake, or want to **discard local edits** and match Git’s last saved version for specific paths.

### What `HEAD` means here

- **`HEAD`** is the commit your **current branch** points to — almost always the **latest commit on that branch**.
- It is the **source** you read from; it is **not** “traveling the whole repo back in time” unless you only restore those paths.

### Command

```bash
git checkout HEAD -- Devlog/Feature/
```

- **`-- Devlog/Feature/`** (or any file path) — **only** those paths are updated. The rest of the repo is left as-is.
- Git **replaces** the working copy of those paths with the **tree at `HEAD`** (brings back deleted tracked files, overwrites modified ones).

**Modern equivalent** (same idea):

```bash
git restore --source=HEAD -- Devlog/Feature/
```

### What this does *not* do

- It does **not** create a new commit or move the branch pointer. **`HEAD` in history is unchanged.**
- To **save** the restored state in Git, you still run `git add` and `git commit` if you want a new snapshot.

### Uncommitted work and “savepoints”

- **Uncommitted** edits only exist in your working tree (and maybe editor local history). They are **not** a Git savepoint until you **commit** (or **stash**).
- If you run `git checkout HEAD -- <path>` on paths you edited, **uncommitted changes in those paths are overwritten** and Git does not keep a copy.
- If you need to keep current edits first: **`git stash`**, or **commit** on a branch, then restore.

### Stash before restore?

- **Stash (or commit)** if you have **uncommitted changes you care about** under the paths you are about to restore.
- **Skip** if you are fine losing those uncommitted changes, or you have none there.

---

## Troubleshooting

### Error: "Updates were rejected"
**Problem:** Your local branch is behind remote
**Solution:**
```bash
git pull origin main  # Get latest
# Resolve conflicts if any
git push origin main
```

### Error: "Merge conflict"
**Problem:** Conflicting changes
**Solution:**
```bash
# Edit conflicted files
# Remove conflict markers: <<<<<<< ======= >>>>>>>
git add .
git commit -m "Resolve conflicts"
```

### Diverged Branches:
**Problem:** Local and remote have different commits
**Solution:**
```bash
git pull origin main  # Merge remote into local
# Resolve conflicts
git push origin main
```

---

## Golden Rules

1. ✅ **Pull main before starting work**
2. ✅ **Commit often with meaningful messages**
3. ✅ **Push regularly for backup**
4. ✅ **Merge main into feature to test**
5. ✅ **Merge feature to main when ready**
6. ✅ **Keep main stable**
7. ✅ **Test before merging to main**
8. ✅ **Fix conflicts on feature branch, not main**

---

## Summary Checklist

### Starting New Feature:
- [ ] Pull latest main
- [ ] Create feature branch
- [ ] Start working

### During Development:
- [ ] Commit often (small units)
- [ ] Meaningful commit messages
- [ ] Push regularly (backup)

### Testing:
- [ ] Merge main into feature
- [ ] Test on feature branch
- [ ] Fix conflicts if any

### Finishing:
- [ ] Push feature branch
- [ ] Merge feature to main
- [ ] Push main
- [ ] Delete feature branch (optional)

### Bug Fixes:
- [ ] Create bugfix from main
- [ ] Fix bug
- [ ] Merge to main
- [ ] Delete bugfix branch

---

## Key Takeaways

- **Branch Strategy:** Main = production, Feature branches = new work, Bugfix branches = fixes
- **Workflow:** Pull main → Create feature → Work → Commit → Push → Test → Merge to main
- **Best Practices:** Commit often, push regularly, test before merging, keep main stable
- **Isolation:** Work separately, but merge main regularly to test integration
- **Safety:** Always pull before push, fix conflicts early, test before merging

This workflow keeps your development simple, safe, and maintainable for solo development.
