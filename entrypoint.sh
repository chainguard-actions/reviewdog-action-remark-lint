#!/bin/bash
set -eu # Increase bash error strictness

if [[ -n "${GITHUB_WORKSPACE}" ]]; then
  cd "${GITHUB_WORKSPACE}/${INPUT_WORKDIR}" || exit
fi

export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"

export REVIEWDOG_VERSION=v0.21.3

echo "[action-remark-lint] Installing reviewdog..."
REVIEWDOG_INSTALLER="$(mktemp)"
wget -O "${REVIEWDOG_INSTALLER}" -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh
# Verify the downloaded installer is a non-empty shell script before running it
if [[ ! -s "${REVIEWDOG_INSTALLER}" ]] || ! head -n 1 "${REVIEWDOG_INSTALLER}" | grep -q '^#!'; then
  echo "[action-remark-lint] Downloaded reviewdog installer is invalid" >&2
  rm -f "${REVIEWDOG_INSTALLER}"
  exit 1
fi
sh "${REVIEWDOG_INSTALLER}" -b /tmp "${REVIEWDOG_VERSION}"
rm -f "${REVIEWDOG_INSTALLER}"

# Install remark and remark-lint if not yet present
if [[ "$(which remark)" == "" || "$(npm ls -g 2> /dev/null | grep remark-preset-lint-recommended)" == "" || "$(npm ls -g 2> /dev/null | grep remark-lint)" == "" ]]; then
  npm install -g remark-cli@10.0.0 remark-preset-lint-recommended@6.0.1 remark-lint@9.0.1
fi

echo "[action-remark-lint] Versions: $(remark --version), remark-lint: $(npm remark-lint --version)"

# Install plugins if package.sjon file is present
if [[ ${INPUT_INSTALL_DEPS} == "true" && -f "package.json" ]]; then
  echo "[action-remark-lint] Installing npm dependencies..."
  npm install

  # Add default if `INPUT_REMARK_ARGS` is not set and no `remarkConfig` is found
  if ! grep -q '"remarkConfig"' package.json; then
    INPUT_REMARK_ARGS=${INPUT_REMARK_ARGS:=--use=remark-preset-lint-recommended}
  fi
fi

# Add default value if `INPUT_REMARK_ARGS` is not set and no `.remarkrc*` config file is found
if ! compgen -G .remarkrc* > /dev/null; then
  INPUT_REMARK_ARGS=${INPUT_REMARK_ARGS:=--use=remark-preset-lint-recommended}
fi

# NOTE: ${VAR,,} Is bash 4.0 syntax to make strings lowercase.
exit_val="0"
echo "[action-remark-lint] Checking markdown code with the remark-lint linter and reviewdog..."
# Split list inputs exactly as upstream's unquoted expansion did (whitespace split + glob)
# shellcheck disable=SC2206
remark_args=(${INPUT_REMARK_ARGS})
# shellcheck disable=SC2206
reviewdog_flags=(${INPUT_REVIEWDOG_FLAGS})
remark . ${remark_args[@]+"${remark_args[@]}"} 2>&1 |
  sed 's/\x1b\[[0-9;]*m//g' | # Removes ansi codes see https://github.com/reviewdog/errorformat/issues/51
  /tmp/reviewdog -f=remark-lint \
    -name="${INPUT_TOOL_NAME}" \
    -reporter="${INPUT_REPORTER}" \
    -filter-mode="${INPUT_FILTER_MODE}" \
    -fail-level="${INPUT_FAIL_LEVEL}" \
    -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
    -level="${INPUT_LEVEL}" \
    -tee \
    ${reviewdog_flags[@]+"${reviewdog_flags[@]}"} || exit_val="$?"

echo "[action-remark-lint] Clean up reviewdog..."
rm /tmp/reviewdog

if [[ "${exit_val}" -ne '0' ]]; then
  exit 1
fi
