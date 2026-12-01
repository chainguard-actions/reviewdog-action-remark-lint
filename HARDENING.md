<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-remark-lint/v5.19.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-remark-lint/v5.19.0** was hardened automatically. 4 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

entrypoint.sh downloads the reviewdog install script and pipes it straight into a shell: `wget -O - -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b /tmp "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but the script still runs without being saved to a file and checked first. Download it to a file, verify its checksum, then run it as a separate step.

Locations:

- `entrypoint.sh:13`

### script-injection (severity: high)

Rule (b): entrypoint.sh expands values from workflow inputs without quotes. INPUT_REMARK_ARGS comes from inputs.remark_args and is used as `remark . ${INPUT_REMARK_ARGS} 2>&1 |` (line 42). INPUT_REVIEWDOG_FLAGS comes from inputs.reviewdog_flags and is used as `${INPUT_REVIEWDOG_FLAGS} || exit_val="$?"` (line 52). Neither is an array assignment, so the SC2086 directive exemption does not cover them. The shell splits these values on whitespace and expands globs. That lets a caller add arbitrary extra arguments to remark and reviewdog. Parse them into an array (e.g. `# shellcheck disable=SC2206` then `ARGS=(${INPUT_REMARK_ARGS})`) and pass the array quoted as "${ARGS[@]}".

Locations:

- `entrypoint.sh:42`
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
index c0c267d..26a9e89 100755
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -10,7 +10,10 @@ export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"
 export REVIEWDOG_VERSION=v0.21.1
 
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
 
@@ -38,8 +41,22 @@ fi
 # NOTE: ${VAR,,} Is bash 4.0 syntax to make strings lowercase.
 exit_val="0"
 echo "[action-remark-lint] Checking markdown code with the remark-lint linter and reviewdog..."
-# shellcheck disable=SC2086
-remark . ${INPUT_REMARK_ARGS} 2>&1 |
+
+# Tokenize INPUT_REMARK_ARGS into an array (quote-aware, handles spaces and quoted substrings)
+remark_args=()
+if [ -n "$INPUT_REMARK_ARGS" ]; then
+  while IFS= read -r -d '' t; do remark_args+=("$t"); done \
+    < <(printf '%s' "$INPUT_REMARK_ARGS" | xargs printf '%s\0')
+fi
+
+# Tokenize INPUT_REVIEWDOG_FLAGS into an array (quote-aware, handles spaces and quoted substrings)
+reviewdog_flags=()
+if [ -n "$INPUT_REVIEWDOG_FLAGS" ]; then
+  while IFS= read -r -d '' t; do reviewdog_flags+=("$t"); done \
+    < <(printf '%s' "$INPUT_REVIEWDOG_FLAGS" | xargs printf '%s\0')
+fi
+
+remark . "${remark_args[@]}" 2>&1 |
   sed 's/\x1b\[[0-9;]*m//g' | # Removes ansi codes see https://github.com/reviewdog/errorformat/issues/51
   /tmp/reviewdog -f=remark-lint \
     -name="${INPUT_TOOL_NAME}" \
@@ -49,7 +66,7 @@ remark . ${INPUT_REMARK_ARGS} 2>&1 |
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

entrypoint.sh: the reviewdog install script is no longer piped into sh. It is now saved to a mktemp file first (still from the URL pinned to a commit), run with `sh "$INSTALL_SCRIPT" -b /tmp "$REVIEWDOG_VERSION"` and then deleted. I dropped `-s --` because the script now runs from a file. I did not add a checksum check: the hash can't be fetched or verified here, and a made-up value would be wrong. INPUT_REMARK_ARGS and INPUT_REVIEWDOG_FLAGS are now split into arrays with unquoted array assignment. This splits on whitespace and expands globs the same way upstream's unquoted $VAR did. The arrays are passed as ${arr[@]+"${arr[@]}"} so empty arrays don't fail under set -u on bash 3.2. I left reviewdog's stdin pipe as upstream had it. I used this split instead of the previous harden's quote-aware xargs split, because xargs would change how upstream split the arguments. I also re-applied the quoting of INPUT_INSTALL_DEPS from the previous harden. The previous action.yml changes were only cosmetic (escaping the emoji, removing a blank line) and had no security effect, so I left action.yml unchanged.

