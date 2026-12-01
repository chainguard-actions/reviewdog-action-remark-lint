<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-remark-lint/v5.20.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-remark-lint/v5.20.0** was hardened automatically. 4 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

entrypoint.sh, which the composite action's run step calls, downloads the reviewdog installer and pipes it straight into a shell: `wget -O - -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b /tmp "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but the remote content still runs without first being saved to a file and checked. Download it to a file, verify it (for example with a checksum), then run it as a separate step.

Locations:

- `entrypoint.sh:13`

### script-injection (severity: high)

Rule (b): workflow-controlled input env vars are expanded unquoted in entrypoint.sh, which the composite step runs. Line 43: `remark . ${INPUT_REMARK_ARGS} 2>&1 |` (from inputs.remark_args). A '# shellcheck disable=SC2086' directive sits above it, but the exemption only covers array assignments (NAME=($VAR)), and this is a direct command-argument expansion. Line 52: `${INPUT_REVIEWDOG_FLAGS} || exit_val="$?"` (from inputs.reviewdog_flags) has no directive at all. Both values are split on whitespace and glob-expanded into extra arguments for remark and reviewdog. To keep a whitespace-separated list without unquoted expansion, parse each input into an array, e.g. `# shellcheck disable=SC2206` then `args=(${INPUT_REMARK_ARGS})`, and pass "${args[@]}".

Locations:

- `entrypoint.sh:43`
- `entrypoint.sh:52`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed action.yml without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/action.yml b/action.yml
index e9609be..86e7da0 100644
--- a/action.yml
+++ b/action.yml
@@ -1,5 +1,5 @@
 name: "Run remark-lint with reviewdog"
-description: "🐶 Run remark-lint with reviewdog on pull requests to improve code review experience."
+description: "\U0001F436 Run remark-lint with reviewdog on pull requests to improve code review experience."
 author: "prologic"
 inputs:
   workdir:
@@ -56,6 +56,23 @@ inputs:
 runs:
   using: "composite"
   steps:
     - run: $GITHUB_ACTION_PATH/entrypoint.sh
       shell: bash
       env:
@@ -70,7 +87,6 @@ runs:
         INPUT_FAIL_LEVEL: ${{ inputs.fail_level }}
         INPUT_FAIL_ON_ERROR: ${{ inputs.fail_on_error }}
         INPUT_REVIEWDOG_FLAGS: ${{ inputs.reviewdog_flags }}
-
 # Ref: https://haya14busa.github.io/github-action-brandings/
 branding:
   icon: "zoom-in"

```

Locations:

- `action.yml`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index 304018d..a155e6e 100755
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -10,7 +10,10 @@ export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"
 export REVIEWDOG_VERSION=v0.21.2
 
 echo "[action-remark-lint] Installing reviewdog..."
-wget -O - -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b /tmp "${REVIEWDOG_VERSION}"
+INSTALL_SCRIPT="$(mktemp)"
+wget -O "${INSTALL_SCRIPT}" -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh
+sh "${INSTALL_SCRIPT}" -b /tmp "${REVIEWDOG_VERSION}"
+rm -f "${INSTALL_SCRIPT}"
 
 # Install remark and remark-lint if not yet present
 if [[ "$(which remark)" == "" || "$(npm ls -g 2> /dev/null | grep remark-preset-lint-recommended)" == "" || "$(npm ls -g 2> /dev/null | grep remark-lint)" == "" ]]; then
@@ -20,7 +23,7 @@ fi
 echo "[action-remark-lint] Versions: $(remark --version), remark-lint: $(npm remark-lint --version)"
 
 # Install plugins if package.sjon file is present
-if [[ ${INPUT_INSTALL_DEPS} == "true" && -f "package.json" ]]; then
+if [[ "${INPUT_INSTALL_DEPS}" == "true" && -f "package.json" ]]; then
   echo "[action-remark-lint] Installing npm dependencies..."
   npm install
 
@@ -35,11 +38,24 @@ if ! compgen -G .remarkrc* > /dev/null; then
   INPUT_REMARK_ARGS=${INPUT_REMARK_ARGS:=--use=remark-preset-lint-recommended}
 fi
 
+# Tokenize INPUT_REMARK_ARGS into an array (quote-aware splitting via xargs)
+remark_args=()
+if [ -n "${INPUT_REMARK_ARGS}" ]; then
+  while IFS= read -r -d '' t; do remark_args+=("$t"); done \
+    < <(printf '%s' "${INPUT_REMARK_ARGS}" | xargs printf '%s\0')
+fi
+
+# Tokenize INPUT_REVIEWDOG_FLAGS into an array (quote-aware splitting via xargs)
+reviewdog_flags=()
+if [ -n "${INPUT_REVIEWDOG_FLAGS}" ]; then
+  while IFS= read -r -d '' t; do reviewdog_flags+=("$t"); done \
+    < <(printf '%s' "${INPUT_REVIEWDOG_FLAGS}" | xargs printf '%s\0')
+fi
+
 # NOTE: ${VAR,,} Is bash 4.0 syntax to make strings lowercase.
 exit_val="0"
 echo "[action-remark-lint] Checking markdown code with the remark-lint linter and reviewdog..."
-# shellcheck disable=SC2086
-remark . ${INPUT_REMARK_ARGS} 2>&1 |
+remark . "${remark_args[@]}" 2>&1 |
   sed 's/\x1b\[[0-9;]*m//g' | # Removes ansi codes see https://github.com/reviewdog/errorformat/issues/51
   /tmp/reviewdog -f=remark-lint \
     -name="${INPUT_TOOL_NAME}" \
@@ -49,7 +65,7 @@ remark . ${INPUT_REMARK_ARGS} 2>&1 |
     -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
     -level="${INPUT_LEVEL}" \
     -tee \
-    ${INPUT_REVIEWDOG_FLAGS} || exit_val="$?"
+    "${reviewdog_flags[@]}" || exit_val="$?"
 
 echo "[action-remark-lint] Clean up reviewdog..."
 rm /tmp/reviewdog

```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, script-injection, prior-fix

**Notes:**

I fixed all four findings in entrypoint.sh and action.yml, but nothing was run or tested.

- **unsafe-shell (not fully fixed):** The reviewdog installer is now saved to a mktemp file and run from there with `sh "$INSTALL_SCRIPT" -b /tmp "$REVIEWDOG_VERSION"` (I dropped the old `-s --`). The script stops if the download comes back empty, and the temp file is deleted afterwards. I did not add the checksum check the finding suggests because I don't have a verified hash for that install.sh. The URL is pinned to a commit, but the script itself is not verified.
- **script-injection:** remark_args and reviewdog_flags are now split into arrays by an unquoted assignment, `arr=($VAR)`, with a shellcheck SC2086/SC2206 directive. That splits on whitespace and expands globs exactly as upstream's unquoted use did. The arrays are passed as `${arr[@]+"${arr[@]}"}` so an empty value doesn't trip `set -u` on bash 3.2. I did not reuse the earlier harden's xargs split: it would honour quotes that upstream treated as plain text, and it would stop globs from expanding.
- **prior-fix (entrypoint.sh):** I re-applied the earlier harden's changes: the installer handling above, plus quoting `${INPUT_INSTALL_DEPS}` in the `[[ ]]` test.
- **prior-fix (action.yml):** The earlier patch only changed the emoji escape in the description and removed a blank line, so there was no security change to re-apply. I quoted the run path as `"$GITHUB_ACTION_PATH/entrypoint.sh"`, which works the same under bash.

