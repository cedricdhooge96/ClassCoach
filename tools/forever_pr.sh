#!/bin/sh
# Brings ClassCoach/Data/Spells.lua up to date with Forever, as ONE pull request that
# carries the change. .github/workflows/forever-data.yml runs it every day.
#
#   tools/forever_pr.sh main      needs gh (GH_TOKEN, GH_REPO), lua5.1, and a checkout of that
#                                 branch with its whole history
#
#   the table is right            says nothing; closes our pull request if the site took its change back
#   Forever changed               opens the pull request, or refreshes the open one
#   we told this already          says nothing, also after a person closed it: that means "no"
#   pull requests not allowed     the same in one issue ("Allow GitHub Actions to create and approve
#                                 pull requests" is a setting of the repository)
#   the site cannot be read       fails, exit 2
#
# Try it on another branch: change a value in Data/Spells.lua there, push it, and run the
# workflow on that branch. The pull request then goes to that branch, not to main.
# Tests, without GitHub: python3 tools/test_forever.py
set -eu
cd "$(dirname "$0")/.."
BASE=$1
BRANCH=forever-data
[ "$BASE" = main ] || BRANCH="forever-data-$BASE"
TABLE=ClassCoach/Data/Spells.lua
MARK="<!-- $BRANCH -->"
export GIT_AUTHOR_NAME="github-actions[bot]" GIT_AUTHOR_EMAIL="41898282+github-actions[bot]@users.noreply.github.com"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
api() { path=$1; shift; gh api "repos/{owner}/{repo}/$path" "$@"; }

# Our open pull request or issue. For GitHub a pull request is an issue too, so one question
# finds both. The author counts: anybody can write the mark in an issue of a public repository.
# Not piped: a question GitHub does not answer must stop the run, or it opens a second one.
ours=$(api "issues?state=open&per_page=100" --paginate \
  --jq ".[] | select(.user.login == \"github-actions[bot]\" and ((.body // \"\") | contains(\"$MARK\"))) | .number")
item=$(echo "$ours" | head -1)

git checkout -q -B "$BRANCH"
if [ -n "$item" ] && git rev-parse -q --verify "origin/$BRANCH" >/dev/null; then
  # a person may have repaired a profile on the branch: keep that, on top of today's base
  git merge -q -X ours --no-edit "origin/$BRANCH"
  git checkout -q "$BASE" -- "$TABLE"
fi
python3 tools/forever_spells.py --write --news "$TMP/news"

if [ ! -e "$TMP/news" ]; then
  if [ -n "$item" ]; then
    api "issues/$item/comments" -f body="Data/Spells.lua on $BASE is what Forever's spellbooks say again: nothing left to do." >/dev/null
    api "issues/$item" -X PATCH -f state=closed >/dev/null
    git push -q origin --delete "$BRANCH" || true   # merged and deleted already
  fi
  exit 0
fi
if git diff --quiet "origin/$BRANCH" -- "$TABLE" 2>/dev/null; then
  echo "Nothing new since the last time this was reported."
  exit 0
fi

title=$(head -1 "$TMP/news")
{   # cut everywhere: GitHub refuses a text above 65,536 characters, and the biggest patch matters most
  sed 1d "$TMP/news" | head -c 30000
  printf '\n### Before you merge\n\n'
  if tests/run.sh >"$TMP/tests" 2>&1; then
    echo "- All tests pass with the new table."
  else
    printf -- '- **Tests fail** with the new table:\n\n```\n'
    grep -vE ' 0 failed$|\(known faults' "$TMP/tests" | cut -c1-300 | head -40
    printf '```\n\n'
  fi
  if tests/compare.sh "$BASE" >"$TMP/shown" 2>&1; then
    echo "- The coach shows the same as before."
  else
    printf -- '- The coach shows something else than before (`tests/compare.sh`):\n\n<details><summary>What differs</summary>\n\n```\n'
    grep -v '^same ' "$TMP/shown" | cut -c1-300 | head -60
    printf '```\n\n</details>\n\n'
  fi
  echo "- All right? Merge [$BRANCH](https://github.com/$GH_REPO/compare/$BASE...$BRANCH?expand=1): players get it with the next release. Closing this without a merge means no: it comes back only when Forever changes again."
  printf '\n%s\n' "$MARK"
} >"$TMP/body"

git commit -q -m "Data/Spells.lua: $title" -- "$TABLE"
git push -q --force-with-lease origin "$BRANCH"   # force: the branch may be left over from a change that is merged
if [ -z "$item" ]; then
  item=$(api pulls -f title="$title" -f head="$BRANCH" -f base="$BASE" -F body=@"$TMP/body" --jq .number) ||
    item=$(api issues -f title="$title" -F body=@"$TMP/body" --jq .number) ||
    { git push -q origin --delete "$BRANCH"; exit 1; }   # else tomorrow's run would think it was told
fi
api "issues/$item" -X PATCH -f title="$title" -F body=@"$TMP/body" -f "assignees[]=$GITHUB_REPOSITORY_OWNER" >/dev/null
echo "$title: https://github.com/$GH_REPO/issues/$item"
