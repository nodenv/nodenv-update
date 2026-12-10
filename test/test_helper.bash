# shellcheck shell=bash

load ../node_modules/bats-support/load
load ../node_modules/bats-assert/load
load ../node_modules/bats-mock/stub

unset NODENV_VERSION
unset NODENV_DIR

# guard against executing this block twice due to bats internals
if [ "$NODENV_ROOT" != "${BATS_TMPDIR}/nodenv" ]; then
  export NODENV_ROOT="${BATS_TMPDIR}/nodenv"

  PATH=/usr/bin:/bin:/usr/sbin:/sbin
  PATH="${NODENV_ROOT}/bin:$PATH"
  PATH="${BATS_TEST_DIRNAME}/../bin:$PATH"
  export PATH
fi

setup() {
  mkdir -p "${NODENV_ROOT}/bin" "${NODENV_ROOT}/plugins/nodenv-foo"

  # nodenv-update locates nodenv with `which`, so it must be executable
  touch "${NODENV_ROOT}/bin/nodenv"
  chmod +x "${NODENV_ROOT}/bin/nodenv"
}

teardown() {
  rm -rf "$NODENV_ROOT"
}

# isolate from the user's git config (signing, hooks, pull.rebase, etc)
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export LC_ALL=C

remote_for() {
  echo "${BATS_TEST_TMPDIR}/remotes/$(basename "$1").git"
}

# Turns an existing directory into a git repo that tracks a local remote
# create_git_repo dir [branch]
create_git_repo() {
  local dir="$1" branch="${2:-main}" remote
  remote="$(remote_for "$dir")"

  git init -q --bare -b "$branch" "$remote"
  git init -q -b "$branch" "$dir"
  git -C "$dir" add .
  git -C "$dir" commit -q --allow-empty -m "initial commit"
  git -C "$dir" remote add origin "$remote"
  git -C "$dir" push -q -u origin "$branch"
}

# Adds a commit to the repo's remote, leaving the repo itself behind
publish_update() {
  local clone
  clone="$(mktemp -d "${BATS_TEST_TMPDIR}/clone.XXXXXX")"

  git clone -q "$(remote_for "$1")" "$clone"
  touch "$clone/new-file"
  git -C "$clone" add new-file
  git -C "$clone" commit -q -m "update"
  git -C "$clone" push -q origin HEAD
}

# Makes a repo look like a clone of one of nodenv's own github repos
use_github_url() {
  local url
  url="https://github.com/nodenv/$(basename "$1").git"
  git -C "$1" remote set-url origin "$url"
  git -C "$1" config "url.$(remote_for "$1").insteadOf" "$url"
}

assert_updated() {
  assert [ -e "$1/new-file" ]
}

refute_updated() {
  refute [ -e "$1/new-file" ]
}
