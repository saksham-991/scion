#!/bin/bash
# Sync the Safari bring-up docs and all local source changes into the fork.
# Usage: scripts/sync-fork.sh ["commit message"]
# The living log and quest checkpoint are copied into docs/ so the repo
# always carries the current state of the bring-up.
set -e
REPO=/home/UKE/safaribringup/safari-quest/scion
WORK=/home/UKE/safaribringup
MSG="${1:-Sync Safari bring-up work}"

cd "$REPO"
mkdir -p docs
[ -f "$WORK/safaribringup.md" ] && cp "$WORK/safaribringup.md" docs/safari-bringup.md
[ -f "$WORK/safari-quest/CHECKPOINT.md" ] && cp "$WORK/safari-quest/CHECKPOINT.md" docs/safari-quest-checkpoint.md

git add -A
if git diff --cached --quiet; then
    echo "sync: nothing to commit"
else
    git commit -m "$MSG" --quiet
    echo "sync: committed $(git diff-tree --no-commit-id --name-only -r HEAD | wc -l) files"
fi
git push origin safari-bringup --quiet && echo "sync: pushed to origin/safari-bringup"
