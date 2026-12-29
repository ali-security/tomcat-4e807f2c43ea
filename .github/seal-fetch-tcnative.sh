#!/usr/bin/env bash
# Seal Security: fetch the tomcat-native source release that
# build.properties.default pins, so the JNI OpenSSL test variants can run.
# archive.apache.org (the only host still serving old tomcat-native releases)
# resets connections from GitHub-hosted runners, so when the release tarball
# cannot be fetched and checksum-verified, build the same release from its
# apache/tomcat-native git tag: the tag has no generated configure, so run the
# project's own native/buildconf against the apr build files libapr1-dev ships.
# Usage: seal-fetch-tcnative.sh <version> <sha512 of release tarball> <dest dir>
# Leaves the source tree (with native/configure) at <dest dir>.
# Requires libapr1-dev to be installed already.
set -euo pipefail
v="$1"
sha512="$2"
dest="$3"
cd "$RUNNER_TEMP"
if curl -fsSL --retry 2 --retry-delay 10 --retry-all-errors --connect-timeout 30 --max-time 300 \
     -o tcnative.tar.gz "https://archive.apache.org/dist/tomcat/tomcat-connectors/native/$v/source/tomcat-native-$v-src.tar.gz" \
   && echo "$sha512  tcnative.tar.gz" | sha512sum -c -; then
  echo "Using the tomcat-native $v release tarball from archive.apache.org"
  tar xzf tcnative.tar.gz
  mv "tomcat-native-$v-src" "$dest"
else
  echo "archive.apache.org unavailable: building tomcat-native $v from the apache/tomcat-native git tag $v"
  sudo apt-get install -y --no-install-recommends autoconf automake libtool autotools-dev
  curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors --connect-timeout 30 \
    -o tcnative-tag.tar.gz "https://github.com/apache/tomcat-native/archive/refs/tags/$v.tar.gz"
  tar xzf tcnative-tag.tar.gz
  mv "tomcat-native-$v" "$dest"
  mkdir -p aprsrc/build
  cp /usr/share/apr-1.0/build/* aprsrc/build/
  cp /usr/share/misc/config.guess /usr/share/misc/config.sub aprsrc/build/
  (cd "$dest/native" && sh buildconf --with-apr="$RUNNER_TEMP/aprsrc")
fi
grep -m1 -E 'TCN_(MAJOR|MINOR|PATCH)_VERSION' "$dest/native/include/tcn_version.h" || true
