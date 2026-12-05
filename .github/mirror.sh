#!/bin/bash
# Mirror every branch and tag of $UPSTREAM into $TARGET. Only changed refs are
# fetched and pushed. With $MAINLINE set, its master becomes branch 'mainline'.
# The branch 'armbian-mirror' (this workflow) is never touched.
# Usage: UPSTREAM=... TARGET=... [MAINLINE=...] mirror.sh
set -euo pipefail
# sort and comm must agree on the order.
export LC_ALL=C
: "${UPSTREAM:?}" "${TARGET:?}"
MAINLINE="${MAINLINE:-}"
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"

refs() { git ls-remote "$1" 'refs/heads/*' 'refs/tags/*' | grep -v '\^{}$' || true; }

# Compare the ref lists first: most runs find no change and stop here.
refs "$UPSTREAM" > want
if [ -n "$MAINLINE" ]; then
	git ls-remote "$MAINLINE" refs/heads/master | sed 's|refs/heads/master$|refs/heads/mainline|' >> want
fi
if [ ! -s want ]; then
	echo "::error::no refs from $UPSTREAM"
	exit 1
fi
refs "$TARGET" | grep -v 'refs/heads/armbian-mirror$' > have || true
sort -o want want
sort -o have have
comm -23 want have | cut -f2 > update
comm -13 <(cut -f2 want | sort) <(cut -f2 have | sort) > delete
echo "update: $(wc -l < update) refs, delete: $(wc -l < delete) refs" | tee -a "$summary"
# A short answer from upstream must not empty the mirror.
if [ "$(wc -l < delete)" -gt 20 ]; then
	echo "::error::upstream lacks $(wc -l < delete) refs of the mirror; refusing to delete them"
	head -20 delete
	exit 1
fi
if [ ! -s update ] && [ ! -s delete ]; then
	echo "In sync." | tee -a "$summary"
	exit 0
fi

# Objects: start from the mirror (fast, same host), then fetch upstream.
git init --quiet --bare m.git
cd m.git
[ ! -s ../have ] || git fetch --quiet "$TARGET" '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
git fetch --quiet --force --tags "$UPSTREAM" '+refs/heads/*:refs/heads/*'
[ -z "$MAINLINE" ] || git fetch --quiet --force "$MAINLINE" '+refs/heads/master:refs/heads/mainline'

# GitHub refuses a single multi-GB push. An empty mirror gets the history of
# each branch in commit chunks first; later pushes are small deltas.
if [ ! -s ../have ]; then
	grep '^refs/heads/' ../update | while read -r ref; do
		mapfile -t C < <(git rev-list --reverse --first-parent "$ref")
		for ((i = 5000; i < ${#C[@]}; i += 5000)); do
			echo "  $ref: $i/${#C[@]}"
			git push --quiet --force "$TARGET" "${C[$i]}:$ref"
		done
	done
fi

# The changed refs, 200 per push: GitHub limits the refs of one push.
push_batches() {
	local -a list spec
	mapfile -t list < "$1"
	for ((i = 0; i < ${#list[@]}; i += 200)); do
		spec=()
		for r in "${list[@]:i:200}"; do spec+=("$2$r"); done
		git push --quiet --force "$TARGET" "${spec[@]}"
	done
}
# Branches first: then the tags on them add no objects.
grep '^refs/heads/' ../update | sed 's|.*|&:&|' > ../update-heads || true
grep '^refs/tags/' ../update | sed 's|.*|&:&|' > ../update-tags || true
push_batches ../update-heads ""
push_batches ../update-tags ""
push_batches ../delete ":"
echo "Pushed." | tee -a "$summary"
