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
