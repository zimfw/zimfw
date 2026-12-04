setup() {
  load test_helper/setup_all
  setup_all
}

@test 'can print info' {
  run zsh "${PWD}"/zimfw.zsh info
  assert_success
  assert_line "ZIM_HOME:             ${ZIM_HOME}"
  assert_line "zimfw config:         ${HOME}/.zimrc"
  assert_line "zimfw script:         ${PWD}/zimfw.zsh"
  assert_line --regexp '^zimfw version:        [0-9]+\.[0-9]+\.[0-9]+(-dev)?( \(.+\))?$'
}

@test 'can print info with symlinks' {
  mkdir -p "${HOME}"/dotfiles/zim
  touch "${HOME}"/dotfiles/zimrc
  ln -s "${HOME}"/dotfiles/zim "${HOME}"/.zim
  ln -s "${HOME}"/dotfiles/zimrc "${HOME}"/.zimrc
  ln -s "${PWD}"/zimfw.zsh "${HOME}"/zimfw.zsh
  REAL_HOME="$(realpath "${HOME}")"
  run zsh "${HOME}"/zimfw.zsh info
  assert_success
  assert_line "ZIM_HOME:             ${HOME}/.zim -> ${REAL_HOME}/dotfiles/zim"
  assert_line "zimfw config:         ${HOME}/.zimrc -> ${REAL_HOME}/dotfiles/zimrc"
  assert_line "zimfw script:         ${HOME}/zimfw.zsh -> ${PWD}/zimfw.zsh"
}

@test 'can turn script path to absolute path' {
  cat >"${HOME}"/.zimrc <<EOF
zmodule test --use mkdir --on-pull '>test.sh <<<"print test"'
EOF
  cat >"${HOME}"/expected_init.zsh <<EOF
# FILE AUTOMATICALLY GENERATED FROM ${HOME}/.zimrc
# EDIT THE SOURCE FILE AND THEN RUN zimfw build. DO NOT DIRECTLY EDIT THIS FILE!

if [[ -e \${ZIM_CONFIG_FILE:-\${ZDOTDIR:-\${HOME}}/.zimrc} ]] zimfw() { source "${PWD}/zimfw.zsh" "\${@}" }
source "\${HOME}/.zim/modules/test/test.sh"
EOF

  run zsh zimfw.zsh init
  assert_success
  assert_output ') modules/test: Created'
  assert_files_equal "${ZIM_HOME}"/init.zsh "${HOME}"/expected_init.zsh

  run zsh zimfw.zsh info
  assert_success
  assert_line "zimfw script:         ${PWD}/zimfw.zsh"

  run zsh -ic 'zimfw info'
  assert_success
  assert_line "zimfw script:         ${PWD}/zimfw.zsh"
}

@test 'can check-version without vendor' {
  create_repo github.com/zimfw/zimfw.git
  git -C "${FIXTURES_DIR}"/github.com/zimfw/zimfw.git tag v1.0.0
  (cd "${BATS_TEST_DIRNAME}"/.. && ZIMFW_VENDOR='' erb src/zimfw.zsh.erb >"${HOME}"/zimfw.zsh)

  run zsh "${HOME}"/zimfw.zsh version
  assert_success
  assert_output --regexp '^[0-9]+\.[0-9]+\.[0-9]+(-dev)?$'

  run zsh "${HOME}"/zimfw.zsh info
  assert_success
  assert_line --regexp '^zimfw version:        [0-9]+\.[0-9]+\.[0-9]+(-dev)?$'

  run zsh "${HOME}"/zimfw.zsh check-version
  assert_success
  assert_output ''
  assert_file_exists "${ZIM_HOME}"/.latest_version
  assert_equal "$(<"${ZIM_HOME}"/.latest_version)" 1.0.0
}

@test 'can be built with vendor' {
  (cd "${BATS_TEST_DIRNAME}"/.. && ZIMFW_VENDOR=Test erb src/zimfw.zsh.erb >"${HOME}"/zimfw.zsh)

  run zsh "${HOME}"/zimfw.zsh info
  assert_success
  assert_line --regexp '^zimfw version:        [0-9]+\.[0-9]+\.[0-9]+(-dev)? \(Test\)$'

  run zsh "${HOME}"/zimfw.zsh check-version
  assert_failure
  assert_output 'zimfw: check-version is disabled. Use your package manager to upgrade zimfw.'

  run zsh "${HOME}"/zimfw.zsh upgrade
  assert_failure
  assert_output 'zimfw: upgrade is disabled. Use your package manager to upgrade zimfw.'
}

@test 'can compile without aliases from the calling shell' {
  cat >"${HOME}"/.zimrc <<EOF
zmodule test --use mkdir --on-pull '>init.zsh <<<"print -r -- F; file.txt 2>/dev/null || print -r -- T"'
EOF
  run zsh zimfw.zsh init -q
  assert_success

  run zsh zimfw.zsh clean-compiled -q
  assert_success

  run zsh -fc "alias -g F='| tr F X'; alias -s txt='print -r --'; source '${PWD}'/zimfw.zsh compile -q; alias -L; alias -sL"
  assert_success
  assert_line "alias -g F='| tr F X'"
  assert_line "alias -s txt='print -r --'"
  assert_file_exists "${ZIM_HOME}"/modules/test/init.zsh.zwc

  run zsh -ic 'exit'
  assert_success
  assert_output 'F
T'
}
