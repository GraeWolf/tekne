#!/bin/bash
# Build every package under packages/ into a .deb. Runs inside the build
# container (scripts/build-in-container.sh), which has debhelper and dpkg-dev.
#   build-packages.sh SOURCE_DIR OUTPUT_DIR VERSION
# VERSION (from scripts/build.sh, DEC-032) replaces the version in each
# package's newest changelog entry, so every build's packages upgrade the last.
set -euo pipefail

USAGE="usage: $0 SOURCE_DIR OUTPUT_DIR VERSION"
SRC="${1:?${USAGE}}"
DEST="${2:?${USAGE}}"
VERSION="${3:?${USAGE}}"
dpkg --validate-version "${VERSION}" || { echo "error: invalid package version ${VERSION}" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

mkdir -p "${DEST}"
for dir in "${SRC}"/*/; do
	[ -f "${dir}/debian/control" ] || continue
	name="$(basename "${dir}")"
	echo "==> Building package ${name}"
	cp -a "${dir}" "${TMP}/${name}"
	# tekne-branding renders the artwork in the repository's branding/
	# directory, which is licensed separately (CC-BY-SA-4.0, DEC-019).
	if [ "${name}" = tekne-branding ]; then
		cp -a "${SRC}/../branding" "${TMP}/${name}/branding"
	fi
	# Pinned upstream releases: Nerd Fonts' symbols fonts in tekne-config
	# (DEC-043) and neovim in tekne-neovim (DEC-050). Each vendor/NAME.pin names
	# a tarball (URL) and its SHA256; it's refused unless the checksum matches,
	# then unpacked into vendor/NAME/, less STRIP leading directories.
	for pin in "${dir}"/vendor/*.pin; do
		[ -f "${pin}" ] || continue
		vendor="$(basename "${pin}" .pin)"
		url="$(sed -n 's/^URL=//p' "${pin}")"
		sha="$(sed -n 's/^SHA256=//p' "${pin}")"
		strip="$(sed -n 's/^STRIP=//p' "${pin}")"
		[ -n "${url}" ] && [ -n "${sha}" ] || { echo "error: ${pin} needs URL and SHA256" >&2; exit 1; }
		curl -fsSL --retry 3 -o "${TMP}/${vendor}.download" "${url}"
		echo "${sha}  ${TMP}/${vendor}.download" | sha256sum -c --quiet \
			|| { echo "error: ${url} doesn't match vendor/${vendor}.pin" >&2; exit 1; }
		mkdir -p "${TMP}/${name}/vendor/${vendor}"
		tar -xf "${TMP}/${vendor}.download" -C "${TMP}/${name}/vendor/${vendor}" \
			--no-same-owner --strip-components="${strip:-0}"
		rm "${TMP}/${vendor}.download"
	done
	sed -i "1s/^\(${name}\) ([^)]*)/\1 (${VERSION})/" "${TMP}/${name}/debian/changelog"
	grep -q "^${name} (${VERSION})" "${TMP}/${name}/debian/changelog" \
		|| { echo "error: couldn't set ${name}'s version" >&2; exit 1; }
	# --no-check-builddeps: the check always demands build-essential (a C
	# toolchain), which no Tekne package uses: they're architecture-independent,
	# apart from tekne-neovim, which repackages upstream's binary (DEC-050).
	# debhelper, their only real build dependency, is in the container.
	(cd "${TMP}/${name}" && dpkg-buildpackage --build=binary --no-sign --no-check-builddeps)
done

cp "${TMP}"/*.deb "${DEST}/"
ls -1 "${DEST}"/*.deb
