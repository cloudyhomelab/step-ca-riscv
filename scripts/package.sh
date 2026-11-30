#!/usr/bin/env bash
# Usage: package.sh <package> <revision>
# Writes the tarball, .deb, build info and test results to dist/<package>/.
# Needs nfpm on PATH and NFPM_MAINTAINER in the environment.

source "$(dirname "$0")/lib.sh"
load_package "$1"
revision=$2
: "${NFPM_MAINTAINER:?}"

ver=${VERSION#v}
arch=$(go env GOARCH)
dist=$ROOT/dist/$PKG
rm -rf "$dist"
mkdir -p "$dist"

epoch=$(git -C "$SRC" log -1 --format=%ct)
name=$(field .archive.name)
stage=$WORK/stage
rm -rf "$stage"
if [[ $(field .archive.wrap) == true ]]; then
  top=${name}_$ver
else
  top=.
fi
mkdir -p "$stage/$top/$(dirname "$(field .archive.binary)")"
install -m 0755 "$WORK/$(field .binary)" "$stage/$top/$(field .archive.binary)"
cp "$SRC/README.md" "$SRC/LICENSE" "$stage/$top/"
if [[ -f $SRC/NOTICE ]]; then
  cp "$SRC/NOTICE" "$stage/$top/"
fi
while read -r extra; do
  cp -r "$SRC/$extra" "$stage/$top/"
done < <(field '.archive.extra[]')

tar -C "$stage" --sort=name --mtime="@$epoch" --owner=0 --group=0 --numeric-owner -cf - "$top" \
  | gzip -9n > "$dist/${name}_linux_${ver}_${arch}.tar.gz"

(
  cd "$WORK" || exit
  NFPM_ARCH=$arch NFPM_VERSION=$ver NFPM_RELEASE=$revision SOURCE_DATE_EPOCH=$epoch \
    nfpm package --config "$ROOT/nfpm/$PKG.yaml" --packager deb --target "$dist/"
)

cp "$WORK/build-info.txt" "$dist/${PKG}_${ver}-${revision}_${arch}_build-info.txt"
if [[ -f $WORK/test.json ]]; then
  gzip -9n < "$WORK/test.json" > "$dist/${PKG}_${ver}-${revision}_${arch}_test-results.json.gz"
fi

ls -l "$dist"
