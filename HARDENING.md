<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-remark-lint/v5.21.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-remark-lint/v5.21.0** was hardened automatically. 4 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

entrypoint.sh pipes remote content straight into a shell: `wget -O - -q https://raw.githubusercontent.com/reviewdog/reviewdog/<sha>/install.sh | sh -s -- -b /tmp "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but install.sh then downloads release binaries, and the script is run without being saved to a file and checked first. Download it to a file, verify it, then run it.

Locations:

- `entrypoint.sh:13`

### script-injection (severity: high)

Rule (b): unquoted expansion of workflow-controlled input. `remark . ${INPUT_REMARK_ARGS} 2>&1 |` (from inputs.remark_args) is expanded unquoted. The '# shellcheck disable=SC2086' exemption only covers array assignments (NAME=($VAR)), not command arguments.

Locations:

- `entrypoint.sh:42`

### script-injection (severity: high)

Rule (b): unquoted expansion of workflow-controlled input. `${INPUT_REVIEWDOG_FLAGS} || exit_val="$?"` (from inputs.reviewdog_flags) is passed to reviewdog unquoted.

Locations:

- `entrypoint.sh:52`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed entrypoint.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/entrypoint.sh b/entrypoint.sh
index 70e7bb8..0c28d75 100755
--- a/entrypoint.sh
+++ b/entrypoint.sh
@@ -10,7 +10,16 @@ export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"
 export REVIEWDOG_VERSION=v0.21.3
 
 echo "[action-remark-lint] Installing reviewdog..."
-wget -O - -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b /tmp "${REVIEWDOG_VERSION}"
+REVIEWDOG_INSTALLER="$(mktemp)"
+wget -O "${REVIEWDOG_INSTALLER}" -q https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh
+# Verify the downloaded installer is a non-empty shell script before running it
+if [[ ! -s "${REVIEWDOG_INSTALLER}" ]] || ! head -n 1 "${REVIEWDOG_INSTALLER}" | grep -q '^#!'; then
+  echo "[action-remark-lint] Downloaded reviewdog installer is invalid" >&2
+  rm -f "${REVIEWDOG_INSTALLER}"
+  exit 1
+fi
+sh "${REVIEWDOG_INSTALLER}" -b /tmp "${REVIEWDOG_VERSION}"
+rm -f "${REVIEWDOG_INSTALLER}"
 
 # Install remark and remark-lint if not yet present
 if [[ "$(which remark)" == "" || "$(npm ls -g 2> /dev/null | grep remark-preset-lint-recommended)" == "" || "$(npm ls -g 2> /dev/null | grep remark-lint)" == "" ]]; then

```

Locations:

- `entrypoint.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, script-injection, prior-fix

**Notes:**

I fixed all three findings in entrypoint.sh.

1. Unsafe shell (the same fix the previous harden made): the reviewdog install.sh, still pinned to the same commit, is now saved to a temp file with mktemp. The script exits if that file is empty or its first line isn't a '#!' line. Otherwise it runs it as `sh "$file" -b /tmp "$REVIEWDOG_VERSION"`, dropping the `-s --`, then deletes the file.

2. Script injection: remark_args and reviewdog_flags are now put into bash arrays with an unquoted assignment (`remark_args=(${INPUT_REMARK_ARGS})`). This splits on whitespace and expands globs exactly as upstream's unquoted use did. The arrays are passed on as `${arr[@]+"${arr[@]}"}`, so an empty input adds no argument and doesn't trip `set -u` on older bash. I didn't use xargs: reviewdog reads its input from the pipe, and xargs would treat quotes in the input differently from upstream.

action.yml needed no changes: every input already reaches the script through env:. I haven't run the action to test these changes.

