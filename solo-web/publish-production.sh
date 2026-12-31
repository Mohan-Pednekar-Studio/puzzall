#!/usr/bin/env bash
# One generated ref, no force, no credentials beyond scoped first-party token.
set -euo pipefail
site=$(realpath "$1"); proof=$(realpath "$2"); source_sha="$EXPECTED_SOURCE_SHA"
[[ "$source_sha" =~ ^[a-f0-9]{40}$ && "$(git rev-parse HEAD)" == "$source_sha" ]]
[[ "$GITHUB_REPOSITORY" == Mohan-Pednekar-Studio/puzzall && "$GITHUB_REPOSITORY_ID" == 1504612837 ]]
node solo-web/production-proof.mjs release "$site" "$proof"
branch=web-production; tmp=$(mktemp -d); worktree="$tmp/tree"
cleanup(){ git worktree remove --force "$worktree" >/dev/null 2>&1 || true; rm -rf "$tmp"; }; trap cleanup EXIT
rc=0;git ls-remote --exit-code origin "refs/heads/$branch" >"$tmp/ref" || rc=$?
if [[ "$rc" == 0 ]]; then
 git fetch --no-tags origin "refs/heads/$branch"; git worktree add --detach "$worktree" FETCH_HEAD
 [[ "$(git -C "$worktree" ls-tree --name-only HEAD)" == public ]] || { echo 'Unrecognized hosting branch root' >&2; exit 1; }
 previous=$(node solo-web/production-proof.mjs published "$worktree/public" | tail -1)
 [[ "$previous" =~ ^[a-f0-9]{40}$ ]]
 if [[ "$previous" == "$source_sha" ]]; then echo 'Already published exact source'; exit 0; fi
 git merge-base --is-ancestor "$previous" "$source_sha" || { echo 'Stale or diverged deployment source' >&2; exit 1; }
 git -C "$worktree" rm -r --ignore-unmatch -- .
elif [[ "$rc" == 2 ]]; then
 git worktree add --detach --no-checkout "$worktree" "$source_sha"; git -C "$worktree" switch --orphan puzzall-solo-production-bootstrap
else echo "Cannot determine generated branch: $rc" >&2; exit 1; fi
mkdir -p "$worktree/public"
cp -a "$site/_headers" "$site/index.html" "$site/landing.css" "$site/wordmark-dark.svg" "$site/mark-dark.svg" "$site/favicon.svg" "$site/web" "$site/ios" "$site/android" "$site/watch" "$site/play" "$site/release-receipt.json" "$worktree/public/"
node solo-web/production-proof.mjs published "$worktree/public" >/dev/null
git -C "$worktree" add --all
git -C "$worktree" -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' commit -m "Deploy checked Puzzall solo web $source_sha"
# Recheck actual protected main, exact green source and trusted trigger after build/test/packaging.
node solo-web/production-gate.mjs final
[[ "$(git ls-remote origin refs/heads/main | cut -f1)" == "$source_sha" ]] || { echo 'Main moved after proof; no stale deployment' >&2; exit 1; }
git -C "$worktree" push origin "HEAD:refs/heads/$branch"
