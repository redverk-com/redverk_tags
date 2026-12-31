#!/bin/sh
# test/docker/test.sh [REDMINE_VERSION] [TEST_FILE]
#   test/docker/test.sh 7.0
#   test/docker/test.sh 6.1 test/unit/redverk_tag_test.rb
# DB=postgresql or DB=mysql uses a database on 127.0.0.1 (see .github/workflows/test.yml).
set -e
VERSION=${1:-7.0}
IMAGE="redverk-tags-test:$VERSION"
DIR=$(cd "$(dirname "$0")/../.." && pwd)
ENGINE=$(command -v podman || command -v docker)
$ENGINE image inspect "$IMAGE" >/dev/null 2>&1 ||
  $ENGINE build --build-arg REDMINE_VERSION="$VERSION" -t "$IMAGE" "$DIR/test/docker"
exec $ENGINE run --rm --network host -e DB="${DB:-sqlite}" -e DB_NAME="$DB_NAME" -e TEST="$2" -e TESTOPTS="$TESTOPTS" \
  -v "$DIR:/usr/src/redmine/plugins/redverk_tags:ro,z" "$IMAGE" sh plugins/redverk_tags/test/docker/run-tests.sh
