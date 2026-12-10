#!/usr/bin/env bats

load test_helper

FOO="${NODENV_ROOT}/plugins/nodenv-foo"

# nodenv and a plugin, both git repos with an update available
create_outdated_repos() {
  for repo in "$NODENV_ROOT" "$FOO"; do
    create_git_repo "$repo"
    publish_update "$repo"
  done
}

@test "--noop prints the git commands without running them" {
  create_outdated_repos

  run nodenv-update --noop

  assert_success
  assert_equal "${#lines[@]}" 4
  assert_line --index 0 "Updating nodenv"
  assert_line --index 1 " |  git pull --no-rebase --ff"
  assert_line --index 2 "Updating nodenv-foo"
  assert_line --index 3 " |  git pull --no-rebase --ff"
  refute_updated "$NODENV_ROOT"
  refute_updated "$FOO"
}

@test "--verbose updates and prints indented git output" {
  create_outdated_repos

  run nodenv-update --verbose

  assert_success
  assert_line --index 0 "Updating nodenv"
  assert_line "Updating nodenv-foo"
  # stderr, from fetch
  assert_line " |  From $(remote_for "$NODENV_ROOT" | sed 's/\.git$//')"
  assert_line " |  From $(remote_for "$FOO" | sed 's/\.git$//')"
  # stdout, from merge
  assert_line " |  Fast-forward"
  # everything but the headings is indented
  refute_line --regexp '^[^ U]'
  assert_updated "$NODENV_ROOT"
  assert_updated "$FOO"
}

@test "--quiet updates without printing anything" {
  create_outdated_repos

  run nodenv-update --quiet

  assert_success
  refute_output
  assert_updated "$NODENV_ROOT"
  assert_updated "$FOO"
}

@test "--noop overrides --quiet" {
  create_outdated_repos

  run nodenv-update --noop --quiet

  assert_success
  assert_line --index 0 "Both --noop and --quiet given; ignoring --quiet"
  assert_line " |  git pull --no-rebase --ff"
  refute_updated "$NODENV_ROOT"
  refute_updated "$FOO"
}

# nodenv_root is git nodenv repo

# nodenv_root is not nodenv repo (homebrew)

# node-build repo

# remote named origin

# remote named non-origin

# repo on master

# repo on a branch without upstream

# repo with local commits
