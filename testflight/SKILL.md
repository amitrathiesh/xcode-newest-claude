---
name: testflight
description: Commit the current work and upload the app to TestFlight. "/testflight merge" also merges into the main branch and pushes. "/testflight test" signs the app but uploads nothing.
argument-hint: "[merge | test] [ios | macos | tvos | visionos]"
model: sonnet
effort: low
context: fork
disable-model-invocation: true
---
<!-- installed by xcode-newest-claude -->
Ship this project to TestFlight. Mode: "$ARGUMENTS"

- empty: commit, then upload the current branch. No merge, no push.
- "merge": commit, merge into the main branch, push, then upload.
- "test": only step 1 and step 4 with `--dry-run`. No commit, no merge, no upload.
- ios, macos, tvos or visionos, alone or with a mode: the platform to use; pass it as `--platform` in step 4.
- anything else: explain these modes and stop.

If a step fails, a merge conflicts, or something looks unsafe, stop and report it. Don't try to fix it, and never edit app code. Follow the user's own CLAUDE.md rules, above all for commit messages and branches, where they differ from this.

1. **Look.** Run `git status` and `git diff --stat`. If this isn't a git repo, stop and say so (in "test" mode, carry on).
2. **Commit.** Open full diffs only where you need them for the message. Commit the app's changes with a short message in the style of `git log -5`. Leave out secrets, build output and unrelated untracked files, and list what you left out. Don't add a co-author line. Nothing to commit is fine.
3. **Merge** ("merge" mode only). Use the repo's default branch, usually main. Switch to it, merge the working branch, and push it if there is a remote. Never force, rebase, or delete a branch.
4. **Upload.** If the project has its own `scripts/testflight.sh`, run that; pass a platform the way that script expects it. In "test" mode, use it only if the script itself supports `--dry-run`, because otherwise it would really upload. In every other case run `"${CLAUDE_SKILL_DIR}/testflight.sh"` from the project folder. It can take over 10 minutes, so run it in the background and wait for it. If it says there is more than one scheme or project, pick the one that is clearly the app and pass `--scheme` or `--project`; if it isn't clear, stop and list them.
5. **Report** in a few lines: the commit, the version, and whether the upload succeeded. On failure, give only the error lines and the log path.

Don't submit for review or add testers. If the diff adds or changes stored CloudKit fields, stop before step 4 and say that the Production schema may need deploying first.
