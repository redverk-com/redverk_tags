# The official Redmine image with test gems. Used by test.sh and in CI.
ARG REDMINE_VERSION=7.0
FROM docker.io/library/redmine:${REDMINE_VERSION}
USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends build-essential libsqlite3-dev libpq-dev default-libmysqlclient-dev libyaml-dev pkg-config git \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /usr/src/redmine
RUN printf 'test:\n  adapter: sqlite3\n  database: db/test.sqlite3\n' > config/database.yml \
 && bundle config unset without \
 && bundle config set --local without 'development' \
 && bundle install --jobs 4
ENV RAILS_ENV=test
