#!/usr/bin/env bats

load test_helper

@test "reloads nodenv after updating" {
  NODENV_SHELL=bash run nodenv-sh-update

  assert_success
  assert_line --index 0 "if command nodenv update ; then"
  # shellcheck disable=SC2016
  assert_line '  eval "$(nodenv init -)";'
}

@test "--verbose still reloads nodenv" {
  NODENV_SHELL=bash run nodenv-sh-update --verbose

  assert_success
  assert_line --index 0 "if command nodenv update --verbose; then"
  # shellcheck disable=SC2016
  assert_line '  eval "$(nodenv init -)";'
}

@test "-v still reloads nodenv" {
  NODENV_SHELL=fish run nodenv-sh-update -v

  assert_success
  assert_line --index 0 "if command nodenv update -v"
  assert_line "  source (nodenv init -|psub)"
}

@test "passes unknown arguments through without reloading" {
  NODENV_SHELL=bash run nodenv-sh-update --complete

  assert_success
  assert_output "command nodenv update --complete"
}
