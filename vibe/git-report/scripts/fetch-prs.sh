#!/usr/bin/env bash
# Fetch GitHub PR + branch + tag data for the git-report skill.
#
# Usage: fetch-prs.sh <SINCE> <UNTIL>
#   SINCE / UNTIL : ISO dates (YYYY-MM-DD)
#
# Output sections (separated by `===NAME===` markers):
#   REPO_INFO         — repo web URL + default branch (used for links)
#   MERGED            — JSON array of PRs whose merged_at falls inside the window
#   OPEN              — JSON array of currently-open PRs
#   CHANGED_FILES     — per-merged-PR file lists (PR<TAB>number<TAB>file1,file2,...)
#   BRANCHES          — all branches with last-commit date + protected flag
#   PROTECTED_COMMITS — commits on main/master/develop/release in the window
#   LAST_PROD_TAG     — latest tag without -rc/-alpha/-beta/-pre/-snapshot/-dev
#
# Strictly read-only. Anonymity guard: every section maps objects to a fixed
# field set that excludes author/reviewer/assignee identities.

set -euo pipefail

SINCE="${1:?missing SINCE (YYYY-MM-DD)}"
UNTIL="${2:?missing UNTIL (YYYY-MM-DD)}"

command -v gh >/dev/null 2>&1 || { echo "❌ GitHub CLI not installed (https://cli.github.com)." >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "❌ jq not installed (required for JSON processing)." >&2; exit 1; }

# Resolve the GitHub repository from the local git remote (single call).
REPO_JSON=$(gh repo view --json url,nameWithOwner,defaultBranchRef 2>/dev/null) \
  || { echo "❌ Cannot resolve GitHub repository. Run from inside a gh-authenticated repo." >&2; exit 1; }
REPO_WEB_URL=$(printf '%s' "${REPO_JSON}" | jq -r '.url')
OWNER_REPO=$(printf '%s' "${REPO_JSON}" | jq -r '.nameWithOwner')
DEFAULT_BRANCH=$(printf '%s' "${REPO_JSON}" | jq -r '.defaultBranchRef.name // "main"')

# jq mapping: GitHub PR object → only the fields the report needs (identity-free).
# merge_commit_sha is the commit that lands on the base branch for merge, squash,
# and rebase merges; head_sha is the source-branch HEAD at merge time. Both are
# needed downstream for direct-push detection.
PR_MAP='map({number, title, state, draft, merged_at, created_at, updated_at,
  description: (.body // null),
  labels: [.labels[].name],
  target_branch: .base.ref,
  source_branch: .head.ref,
  head_sha: .head.sha,
  merge_commit_sha,
  web_url: .html_url})'

# 0) REPO_INFO — repo web URL + default branch (used for constructing links)
printf '===REPO_INFO===\n'
jq -n --arg web_url "${REPO_WEB_URL}" --arg default_branch "${DEFAULT_BRANCH}" \
  '{web_url: $web_url, default_branch: $default_branch}'

# 1) MERGED PRs actually merged in window.
# GitHub's list-PRs endpoint has no updated_after filter, so we page through
# closed PRs sorted by updated desc and apply the window client-side.
MERGED_JSON=$(gh api --paginate \
  "repos/${OWNER_REPO}/pulls?state=closed&sort=updated&direction=desc&per_page=100" \
  | jq -s --arg since "${SINCE}" --arg until "${UNTIL}" \
       "add | ${PR_MAP}
        | map(select(.merged_at != null and (.merged_at[:10] >= \$since) and (.merged_at[:10] <= \$until)))")
printf '\n===MERGED===\n%s\n' "${MERGED_JSON}"

# 2) OPEN PRs (any age)
printf '\n===OPEN===\n'
gh api --paginate \
  "repos/${OWNER_REPO}/pulls?state=open&sort=updated&direction=desc&per_page=100" \
  | jq -s "add | ${PR_MAP}"

# 3) CHANGED_FILES per merged PR (N+1 calls — accepted cost for hotspot/risk classification).
# Reuses MERGED_JSON above so the number set is exactly the same as section MERGED.
printf '\n===CHANGED_FILES===\n'
MERGED_NUMBERS=$(printf '%s' "${MERGED_JSON}" | jq -r '.[].number')
for number in ${MERGED_NUMBERS}; do
  files=$(gh api "repos/${OWNER_REPO}/pulls/${number}/files" 2>/dev/null \
            | jq -r '.[].filename' | paste -sd ',' - || true)
  printf 'PR\t%s\t%s\n' "${number}" "${files}"
done

# 4) BRANCHES with last-commit date + protected flag
printf '\n===BRANCHES===\n'
gh api --paginate "repos/${OWNER_REPO}/branches?per_page=100" \
  | jq -s --arg repo_url "${REPO_WEB_URL}" \
    'add | map({name, protected,
                last_commit_date: (.commit.commit.committer.date[:10] // null),
                web_url: ($repo_url + "/tree/" + .name)})'

# 5) PROTECTED_COMMITS — commits on main/master/develop/release in window
printf '\n===PROTECTED_COMMITS===\n'
for branch in main master develop release; do
  # Skip branches that don't exist (404 silently).
  if gh api "repos/${OWNER_REPO}/branches/${branch}" >/dev/null 2>&1; then
    gh api --paginate \
      "repos/${OWNER_REPO}/commits?sha=${branch}&since=${SINCE}T00:00:00Z&until=${UNTIL}T23:59:59Z&per_page=100" \
      | jq -s --arg br "${branch}" 'add | map({branch: $br, sha: .sha[:8],
          date: (.commit.committer.date[:10] // null),
          title: (.commit.message | split("\n")[0]),
          parent_count: ((.parents // []) | length),
          web_url: .html_url})'
  fi
done

# 6) LAST_PROD_TAG — most recent tag whose name excludes rc/alpha/beta/pre/snapshot/dev.
# GitHub's tag list carries no commit dates, so each candidate tag's commit date is
# resolved individually (bounded to the 30 newest non-prerelease tags).
printf '\n===LAST_PROD_TAG===\n'
TAGS=$(gh api --paginate "repos/${OWNER_REPO}/tags?per_page=100" \
  | jq -s 'add | map(select(.name | test("[-.](rc|alpha|beta|pre|snapshot|dev)"; "i") | not))')
printf '%s' "${TAGS}" | jq -r '.[:30][] | "\(.name)\t\(.commit.sha)"' \
  | while IFS=$'\t' read -r tag_name tag_sha; do
      [ -z "${tag_name}" ] && continue
      commit_date=$(gh api "repos/${OWNER_REPO}/commits/${tag_sha}" --jq '.commit.committer.date' 2>/dev/null || true)
      printf '%s\t%s\n' "${tag_name}" "${commit_date}"
    done \
  | jq -R -s --arg repo_url "${REPO_WEB_URL}" \
    'split("\n") | map(select(length > 0)) | map(split("\t"))
     | map({name: .[0], date: .[1]}) | map(select(.date != null and .date != ""))
     | sort_by(.date) | reverse | first
     | if . == null then {} else {name, date: .date[:10], web_url: ($repo_url + "/tree/" + .name)} end'
