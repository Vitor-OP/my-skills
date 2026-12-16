#!/usr/bin/env bash
# Fetch GitLab MR + branch + tag data for the git-report skill.
#
# Usage: fetch-mrs.sh <SINCE> <UNTIL>
#   SINCE / UNTIL : ISO dates (YYYY-MM-DD)
#
# Output sections (separated by `===NAME===` markers):
#   MERGED            — JSON array of MRs whose merged_at falls inside the window
#   OPEN              — JSON array of currently-open MRs
#   CHANGED_FILES     — per-merged-MR file lists (MR<TAB>iid<TAB>file1,file2,...)
#   BRANCHES          — all branches with last-commit date + protected flag
#   PROTECTED_COMMITS — commits on main/master/develop/release in the window
#   LAST_PROD_TAG     — latest tag without -rc/-alpha/-beta/-pre/-snapshot/-dev
#
# Strictly read-only. Anonymity guard: all identity fields are stripped via jq.

set -euo pipefail

SINCE="${1:?missing SINCE (YYYY-MM-DD)}"
UNTIL="${2:?missing UNTIL (YYYY-MM-DD)}"

command -v glab >/dev/null 2>&1 || { echo "❌ glab CLI not installed (https://gitlab.com/gitlab-org/cli)." >&2; exit 1; }
command -v jq   >/dev/null 2>&1 || { echo "❌ jq not installed (required for JSON processing)." >&2; exit 1; }

# Resolve the GitLab project info from the local git remote (single call, multiple fields).
REPO_JSON=$(glab repo view --output json 2>/dev/null)
PROJECT_RAW=$(printf '%s' "${REPO_JSON}" | jq -r '.path_with_namespace // empty')
[ -z "${PROJECT_RAW}" ] && { echo "❌ Cannot resolve GitLab project. Run from inside a glab-authenticated repo." >&2; exit 1; }
PROJECT=$(printf '%s' "${PROJECT_RAW}" | jq -sRr @uri)
REPO_WEB_URL=$(printf '%s' "${REPO_JSON}" | jq -r '.web_url // empty')
DEFAULT_BRANCH=$(printf '%s' "${REPO_JSON}" | jq -r '.default_branch // "main"')

# jq filter: walk the response and strip every identity-bearing field at every depth.
STRIP='walk(if type == "object" then del(.author, .assignees, .assignee, .reviewers, .merged_by, .merge_user, .closed_by, .approved_by, .committer, .committer_name, .committer_email, .author_name, .author_email, .user, .username, .public_email, .avatar_url) else . end)'

# 0) REPO_INFO — repo web URL + default branch (used for constructing links)
printf '===REPO_INFO===\n'
jq -n --arg web_url "${REPO_WEB_URL}" --arg default_branch "${DEFAULT_BRANCH}" \
  '{web_url: $web_url, default_branch: $default_branch}'

# 1) MERGED MRs actually merged in window.
# We only filter on `updated_after=SINCE` server-side. The upper bound `updated_before=UNTIL`
# would silently drop MRs merged inside the window whose `updated_at` was later bumped past
# UNTIL by a post-merge comment, CI reaction, or label change (since updated_at >= merged_at,
# such MRs always satisfy updated_after=SINCE). The client-side `merged_at <= UNTIL` filter
# below handles the upper bound correctly.
MERGED_JSON=$(glab api --paginate \
  "projects/${PROJECT}/merge_requests?state=merged&updated_after=${SINCE}&per_page=100&order_by=updated_at&sort=desc" \
  | jq --arg since "${SINCE}" --arg until "${UNTIL}" \
       "${STRIP} | map(select(.merged_at != null and (.merged_at[:10] >= \$since) and (.merged_at[:10] <= \$until)))")
printf '\n===MERGED===\n%s\n' "${MERGED_JSON}"

# 2) OPEN MRs (any age)
printf '\n===OPEN===\n'
glab api --paginate \
  "projects/${PROJECT}/merge_requests?state=opened&per_page=100&order_by=updated_at&sort=desc" \
  | jq "${STRIP}"

# 3) CHANGED_FILES per merged MR (N+1 calls — accepted cost for hotspot/risk classification).
# Reuses MERGED_JSON above so the iid set is exactly the same as section MERGED.
printf '\n===CHANGED_FILES===\n'
MERGED_IIDS=$(printf '%s' "${MERGED_JSON}" | jq -r '.[].iid')
for iid in ${MERGED_IIDS}; do
  files=$(glab api "projects/${PROJECT}/merge_requests/${iid}/changes" 2>/dev/null \
            | jq -r '.changes[]?.new_path // empty' | paste -sd ',' - || true)
  printf 'MR\t%s\t%s\n' "${iid}" "${files}"
done

# 4) BRANCHES with last-commit date + protected flag
printf '\n===BRANCHES===\n'
glab api --paginate "projects/${PROJECT}/repository/branches?per_page=100" \
  | jq "${STRIP} | map({name, protected, last_commit_date: (.commit.committed_date[:10] // null), web_url})"

# 5) PROTECTED_COMMITS — commits on main/master/develop/release in window
printf '\n===PROTECTED_COMMITS===\n'
for branch in main master develop release; do
  # Skip branches that don't exist (404 silently).
  if glab api "projects/${PROJECT}/repository/branches/${branch}" >/dev/null 2>&1; then
    glab api --paginate \
      "projects/${PROJECT}/repository/commits?ref_name=${branch}&since=${SINCE}T00:00:00Z&until=${UNTIL}T23:59:59Z&per_page=100" \
      | jq --arg br "${branch}" "${STRIP} | map({branch: \$br, sha: .short_id, date: (.created_at[:10] // null), title, parent_count: ((.parent_ids // []) | length), web_url})"
  fi
done

# 6) LAST_PROD_TAG — most recent tag whose name excludes rc/alpha/beta/pre/snapshot/dev
printf '\n===LAST_PROD_TAG===\n'
glab api --paginate "projects/${PROJECT}/repository/tags?per_page=100&order_by=updated&sort=desc" \
  | jq --arg repo_url "${REPO_WEB_URL}" '[.[] | select(.name | test("[-.](rc|alpha|beta|pre|snapshot|dev)"; "i") | not)]
        | sort_by(.commit.committed_date) | reverse | first
        | if . == null then {} else {name, date: (.commit.committed_date[:10]), web_url: ($repo_url + "/-/tags/" + .name)} end'
