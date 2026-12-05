#!/bin/bash
# Compare each pinned GitHub release (packages/*/vendor/*.pin: neovim, DEC-050,
# and Nerd Fonts, DEC-043) with upstream. Run weekly by
# .github/workflows/upstream-check.yml; it never changes a pin, the build
# never runs it, and updating stays a reviewed commit (docs/building.md).
#
#   check-upstream-pins.sh                print what it finds
#   check-upstream-pins.sh --open-issues  also open a GitHub issue for each
#                                         finding without an open issue yet
#
# A finding is a newer latest release upstream, or a pinned asset whose
# GitHub digest no longer matches the pin's SHA256 (a replaced asset). Needs
# gh with GH_TOKEN; --open-issues also needs GH_REPO and issues: write.
# Exits 1 if anything was found, 2 if upstream couldn't be asked.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OPEN_ISSUES=no
[ "${1:-}" = --open-issues ] && OPEN_ISSUES=yes
found=0
failed=0

report() {	# report TITLE BODY
	echo "FOUND: $1"
	found=1
	[ "${OPEN_ISSUES}" = yes ] || return 0
	if gh issue list --state open --limit 200 --json title --jq '.[].title' | grep -qxF "$1"; then
		echo "  (an open issue already says so)"
	else
		gh issue create --title "$1" --body "$2" >/dev/null
		echo "  opened an issue"
	fi
}

for pin in "${REPO}"/packages/*/vendor/*.pin; do
	[ -f "${pin}" ] || continue
	rel="${pin#"${REPO}/"}"
	url="$(sed -n 's/^URL=//p' "${pin}")"
	sha="$(sed -n 's/^SHA256=//p' "${pin}")"
	# https://github.com/OWNER/NAME/releases/download/TAG/ASSET
	if ! [[ "${url}" =~ ^https://github\.com/([^/]+/[^/]+)/releases/download/([^/]+)/([^/]+)$ ]]; then
		echo "skip ${rel}: not a GitHub release asset"
		continue
	fi
	gh_repo="${BASH_REMATCH[1]}" tag="${BASH_REMATCH[2]}" asset="${BASH_REMATCH[3]}"

	if ! latest="$(gh api "repos/${gh_repo}/releases/latest" --jq .tag_name)"; then
		echo "error: couldn't ask ${gh_repo} for its latest release" >&2
		failed=1
		continue
	fi
	if [ "${latest}" = "${tag}" ]; then
		echo "ok ${rel}: ${tag} is ${gh_repo}'s latest release"
	else
		report "Upstream: ${gh_repo} ${latest} is out (${rel} pins ${tag})" \
"\`${rel}\` pins ${gh_repo} ${tag}; upstream's latest release is ${latest}: https://github.com/${gh_repo}/releases/tag/${latest}

Found by \`scripts/check-upstream-pins.sh\` (.github/workflows/upstream-check.yml). To update, follow \"Pinned inputs\" in docs/building.md: check the new asset's SHA-256 against GitHub's digest and that the release's tag is signed, then change the pin in one commit with CHANGELOG.md, through CI. A security fix in neovim gets a Tekne point release (DEC-050)."
	fi

	if ! digest="$(gh api "repos/${gh_repo}/releases/tags/${tag}" --jq ".assets[] | select(.name == \"${asset}\") | .digest // \"\"")"; then
		echo "error: couldn't read ${gh_repo} ${tag}'s assets" >&2
		failed=1
		continue
	fi
	if [ -z "${digest}" ]; then
		echo "note ${rel}: GitHub shows no digest for ${asset}"
	elif [ "${digest}" = "sha256:${sha}" ]; then
		echo "ok ${rel}: GitHub's digest for ${asset} matches the pin"
	else
		report "Upstream: ${gh_repo} ${tag}'s ${asset} no longer matches ${rel}" \
"GitHub's digest for ${asset} in ${gh_repo} ${tag} is \`${digest}\`, but \`${rel}\` pins \`sha256:${sha}\`. The asset was replaced after it was pinned. Builds refuse it, so nothing is installed from it; find out why before changing the pin.

Found by \`scripts/check-upstream-pins.sh\` (.github/workflows/upstream-check.yml)."
	fi
done

[ "${failed}" = 0 ] || exit 2
[ "${found}" = 0 ] || exit 1
