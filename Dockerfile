FROM ruby:4.0.10-alpine3.24@sha256:da0116fbea65c7c2f0c9d1c2d4e1e6932df1e9282683d9c4d7123f29323a2c67
# FROM ruby:3.3.10-alpine3.22@sha256:33c684437f1d651cc9200b9e9554a815f020f5bb63593fadbd49d50acd29f0e3
# 3.3 upgrade to 4.0.4 caused languages-start-points service and exercises-start-points
# to be OOM-killed in aws-prod. Alleviated by increasing their mem_limit to 128mb and 
# mem_reservation to 96mb in both deployment/terraform/variables.tf files.
# 3.4.x introduced a GC regression (bugs.ruby-lang.org/issues/21214) in which VmRSS grows ~37%
# higher than 3.3.x for the same workload because transient-object heaps expand in lockstep
# with long-lived-object heaps. The fix was not backported to 3.4.x and landed in 4.0.0
# but as I say above, with 4.0.4 we were still hitting the OOM killer.
LABEL maintainer=jon@jaggersoft.com

# Install util-linux to use `script` to allow ECS exec logging
# Install tar to tar-pipe test coverage out of /tmp tmpfs
RUN apk --update --upgrade --no-cache add \
    bash \
    tini \
    procps \
    util-linux \
    tar

RUN apk upgrade

WORKDIR /app
COPY Gemfile .

RUN apk add --update --upgrade --virtual build-dependencies build-base \
  && bundle config set force_ruby_platform true \
  && bundle install \
  && gem clean \
  && apk del build-dependencies build-base \
  && rm -vrf /usr/lib/ruby/gems/*/cache/* \
             /usr/local/bundle/cache/* \
             /var/cache/apk/* \
             /tmp/* \
             /var/tmp/*

# Ruby 4.0.10 ships json 2.18.3 as a default gem (CVE-2026-33210, fixed in 2.19.2).
# Bundler installs the latest json gem, so the default copy is never loaded,
# but SBOM scanners still report it. Deleting its files leaves only the bundled gem.
# Remove this step once a Ruby release ships json >= 2.19.2 as its default.
RUN rm -vrf /usr/local/lib/ruby/gems/*/specifications/default/json-*.gemspec \
            /usr/local/lib/ruby/gems/*/gems/json-* \
            /usr/local/lib/ruby/*/json.rb \
            /usr/local/lib/ruby/*/json \
            /usr/local/lib/ruby/*/*-linux-musl/json \
  && ruby -rjson -e 'puts "json #{JSON::VERSION}"'

ARG COMMIT_SHA
ENV SHA=${COMMIT_SHA}
