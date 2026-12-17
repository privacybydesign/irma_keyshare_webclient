FROM node:26-alpine AS build
WORKDIR /app
# Node no longer bundles corepack (dropped in Node 25), so run the yarn
# release committed under .yarn/releases directly. Keep this path in sync with
# yarnPath in .yarnrc.yml and the packageManager field in package.json.
ENV YARN=.yarn/releases/yarn-4.15.0.cjs

# Install deps in a separate layer keyed on manifest + lockfile + yarn
# release, so Docker only re-runs `yarn install` when one of those actually
# changes. A source-only edit reuses the cached install layer.
COPY package.json yarn.lock .yarnrc.yml ./
COPY .yarn ./.yarn
RUN node $YARN install --immutable

COPY . /app
RUN node $YARN build

# Pinned by manifest-list digest so an upstream re-tag of :latest can't flip
# the Anchore scan between green and red without a source change. Bump the
# tag + digest together when a CVE patch warrants it.
FROM joseluisq/static-web-server:2.44.3@sha256:ccf2d666ffe5f8ef2ec96bc40f07757605998c04b78f7d8fdb98a584dd4f5717
COPY --from=build /app/build /public
# Attach baseline HTTP security headers (CSP, X-Frame-Options,
# X-Content-Type-Options, Referrer-Policy) to every response. static-web-server
# only applies the [advanced.headers] rules when SERVER_CONFIG_FILE points at
# the config file, so both the COPY and the env var are required.
COPY sws-config.toml /etc/sws/config.toml
ENV SERVER_CONFIG_FILE=/etc/sws/config.toml
