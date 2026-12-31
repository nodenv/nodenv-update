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
  assert_line --index 1 " |  git pull --no-rebase --ff --no-autostash"
  assert_line --index 2 "Updating nodenv-foo"
  assert_line --index 3 " |  git pull --no-rebase --ff --no-autostash"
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
  assert_line " |  git pull --no-rebase --ff --no-autostash"
  refute_updated "$NODENV_ROOT"
  refute_updated "$FOO"
}

@test "updates nodenv and plugins that are git repos" {
  create_outdated_repos

  run nodenv-update

  assert_success
  assert_line --index 0 "Updating nodenv"
  assert_line "Updating nodenv-foo"
  # git's stdout is muted
  refute_line --partial "Fast-forward"
  refute_line --partial "To switch to it"
  assert_updated "$NODENV_ROOT"
  assert_updated "$FOO"
}

@test "skips nodenv when it isn't in a git repo" {
  create_git_repo "$FOO"
  publish_update "$FOO"

  run nodenv-update

  assert_success
  assert_line --index 0 "Skipping nodenv; not an nodenv git repo"
  assert_line --index 1 "Updating nodenv-foo"
  assert_updated "$FOO"
}

@test "skips nodenv when it's in an unrelated git repo, such as homebrew" {
  local homebrew="${BATS_TEST_TMPDIR}/homebrew"
  mkdir -p "$homebrew/bin"
  mv "$NODENV_ROOT/bin/nodenv" "$homebrew/bin/nodenv"
  create_git_repo "$homebrew"
  publish_update "$homebrew"
  create_git_repo "$FOO"
  publish_update "$FOO"

  PATH="$homebrew/bin:$PATH" run nodenv-update

  assert_success
  assert_line --index 0 "Skipping nodenv; not an nodenv git repo"
  assert_line --index 1 "Updating nodenv-foo"
  refute_updated "$homebrew"
  assert_updated "$FOO"
}

@test "updates node-build" {
  local node_build="${NODENV_ROOT}/plugins/node-build"
  mkdir -p "$node_build"
  create_git_repo "$node_build"
  publish_update "$node_build"

  run nodenv-update

  assert_success
  assert_line "Updating node-build"
  assert_updated "$node_build"
}

@test "updates from a remote that isn't named origin" {
  create_outdated_repos
  git -C "$FOO" remote rename origin upstream

  run nodenv-update

  assert_success
  assert_updated "$FOO"
}

@test "updates a repo whose branch is master" {
  create_git_repo "$FOO" master
  publish_update "$FOO"

  run nodenv-update

  assert_success
  assert_updated "$FOO"
  # its remote doesn't have main
  refute_line --partial "To switch to it"
}

@test "reports a branch without an upstream and continues" {
  local branched="${NODENV_ROOT}/plugins/nodenv-a-branch"
  mkdir -p "$branched"
  create_git_repo "$branched"
  publish_update "$branched"
  git -C "$branched" switch -q --no-track -c feature
  create_outdated_repos

  run nodenv-update

  assert_failure 1
  assert_line "Updating nodenv-a-branch"
  assert_line " |  There is no tracking information for the current branch."
  refute_updated "$branched"
  # sorts after the failed plugin
  assert_updated "$FOO"
}

@test "--quiet reports a failed update and continues" {
  local branched="${NODENV_ROOT}/plugins/nodenv-a-branch"
  mkdir -p "$branched"
  create_git_repo "$branched"
  publish_update "$branched"
  git -C "$branched" switch -q --no-track -c feature
  create_outdated_repos

  run nodenv-update --quiet

  assert_failure 1
  assert_line --index 0 "Failed to update nodenv-a-branch"
  assert_line " |  There is no tracking information for the current branch."
  refute_line --partial "Updating"
  refute_updated "$branched"
  # sorts after the failed plugin
  assert_updated "$FOO"
}

@test "merges updates into a branch with local commits" {
  create_outdated_repos
  touch "$FOO/local-file"
  git -C "$FOO" add local-file
  git -C "$FOO" commit -q -m "local commit"

  run nodenv-update

  assert_success
  assert_updated "$FOO"
  assert [ -e "$FOO/local-file" ]
  # a merge commit, not a rebase
  run git -C "$FOO" rev-parse --verify --quiet "HEAD^2"
  assert_success
}

@test "suggests switching to main if the remote has it" {
  create_git_repo "$FOO" master
  git -C "$(remote_for "$FOO")" branch main master
  publish_update "$FOO"

  run nodenv-update

  assert_success
  assert_updated "$FOO"
  assert_line "To switch to it, run:"
  assert_line --partial "/plugins/nodenv-foo\" checkout --track origin/main"
}

@test "suggests commands that switch nodenv's own repos to main" {
  for repo in "$NODENV_ROOT" "$FOO"; do
    create_git_repo "$repo" master
    git -C "$(remote_for "$repo")" branch main master
    # only fetches master, like clones made by older versions of nodenv-installer
    git -C "$repo" remote set-branches origin master
    use_github_url "$repo"
  done

  run nodenv-update
  assert_success
  assert_line "To switch to it, run:"

  eval "$(grep '^  git -C' <<<"$output")"
  assert_equal "$(git -C "$NODENV_ROOT" rev-parse --abbrev-ref '@{upstream}')" origin/main
  assert_equal "$(git -C "$FOO" rev-parse --abbrev-ref '@{upstream}')" origin/main

  run nodenv-update
  assert_success
  refute_line --partial "To switch to it"
}

@test "suggests a plain checkout when a local main already exists" {
  create_git_repo "$FOO" master
  git -C "$(remote_for "$FOO")" branch main master
  git -C "$FOO" fetch -q origin
  git -C "$FOO" branch -q main origin/main
  publish_update "$FOO"

  run nodenv-update
  assert_success
  assert_line --partial "/plugins/nodenv-foo\" checkout main"

  eval "$(grep '^  git -C' <<<"$output")"
  assert_equal "$(git -C "$FOO" rev-parse --abbrev-ref HEAD)" main
}

@test "only suggests switching each repo once" {
  create_git_repo "$NODENV_ROOT" master
  use_github_url "$NODENV_ROOT"

  # nodenv-foo isn't a repo, so git finds nodenv's
  run nodenv-update

  assert_success
  assert_equal "$(grep -c 'checkout --track origin/main' <<<"$output")" 1
}

@test "--quiet doesn't suggest switching to main" {
  for repo in "$NODENV_ROOT" "$FOO"; do
    create_git_repo "$repo" master
    use_github_url "$repo"
  done

  run nodenv-update --quiet

  assert_success
  refute_output
}

@test "skips a plugin that isn't a git repo, even inside nodenv's repo" {
  local plain="${NODENV_ROOT}/plugins/nodenv-plain"
  mkdir -p "$plain"
  create_outdated_repos

  run nodenv-update --verbose

  assert_success
  assert_line "Skipping nodenv-plain; not an nodenv git repo"
  refute_line "Updating nodenv-plain"
  assert_equal "$(grep -c '^Updating' <<<"$output")" 2
  assert_updated "$NODENV_ROOT"
  assert_updated "$FOO"
}

@test "doesn't stash local changes, even if git is configured to" {
  local clone="${BATS_TEST_TMPDIR}/clone"
  echo "original" >"$FOO/file"
  create_outdated_repos
  # change the same tracked file upstream and locally
  git clone -q "$(remote_for "$FOO")" "$clone"
  echo "upstream change" >"$clone/file"
  git -C "$clone" commit -q -am "change file"
  git -C "$clone" push -q origin HEAD
  echo "local change" >"$FOO/file"
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=merge.autoStash GIT_CONFIG_VALUE_0=true

  run nodenv-update

  assert_failure 1
  assert_line --partial "Your local changes to the following files would be overwritten by merge"
  assert_equal "$(cat "$FOO/file")" "local change"
  assert_equal "$(git -C "$FOO" stash list)" ""
  # other repos are still updated
  assert_updated "$NODENV_ROOT"
}

@test "skips plugins entries that aren't directories" {
  touch "${NODENV_ROOT}/plugins/a-file"
  ln -s "${NODENV_ROOT}/nonexistent" "${NODENV_ROOT}/plugins/a-broken-link"
  create_outdated_repos

  run nodenv-update

  assert_success
  refute_line --partial "a-file"
  refute_line --partial "a-broken-link"
  # sorts after the skipped entries
  assert_updated "$FOO"
}
