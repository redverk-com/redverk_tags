#!/bin/sh
# Runs inside the test image, with the plugin mounted in plugins/redverk_tags.
set -e
NAME=${DB_NAME:-redmine_test}
cd /usr/src/redmine
case "${DB:-sqlite}" in
  sqlite) config='adapter: sqlite3\n  database: db/test.sqlite3' ;;
  postgresql) config="adapter: postgresql\n  host: 127.0.0.1\n  database: $NAME\n  username: postgres\n  password: pw" ;;
  mysql) config="adapter: mysql2\n  host: 127.0.0.1\n  database: $NAME\n  username: root\n  password: pw\n  encoding: utf8mb4" ;;
esac
# Redmine's Gemfile picks the database gem from this file.
printf "test:\n  $config\n" > config/database.yml
bundle check >/dev/null 2>&1 || bundle install --quiet
rm -f db/test.sqlite3
bundle exec rake db:create db:migrate redmine:plugins:migrate >/dev/null
if [ -n "$TEST" ]; then
  exec bundle exec ruby -Itest "plugins/redverk_tags/$TEST" $TESTOPTS
fi
bundle exec rake redmine:plugins:test NAME=redverk_tags
# Uninstalling must work too.
bundle exec rake redmine:plugins:migrate NAME=redverk_tags VERSION=0 >/dev/null
echo "Uninstall migration: OK"
