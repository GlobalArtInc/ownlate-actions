#!/bin/sh
set -e

# GitHub Actions passes inputs as INPUT_<NAME_UPPERCASED> env vars.

# ------------------------------------------------------------------
# Auth: if api_key input is set, expose it as OWNLATE_API_KEY so that
# ownlate.yml can reference it via `api_token_env: OWNLATE_API_KEY`.
# ------------------------------------------------------------------
if [ -n "$INPUT_API_KEY" ]; then
  export OWNLATE_API_KEY="$INPUT_API_KEY"
fi

cd "${GITHUB_WORKSPACE:-.}"

COMMAND_OUTPUT=""

run_ownlate() {
  COMMAND_OUTPUT=$(ownlate "$@" 2>&1) || { echo "$COMMAND_OUTPUT"; exit 1; }
  echo "$COMMAND_OUTPUT"
}

# ------------------------------------------------------------------
# 1. upload_sources → ownlate push
# ------------------------------------------------------------------
if [ "$INPUT_UPLOAD_SOURCES" = "true" ]; then
  echo "::group::Uploading sources"
  run_ownlate push
  echo "::endgroup::"
fi

# ------------------------------------------------------------------
# 2. translate → ownlate translate
# ------------------------------------------------------------------
if [ "$INPUT_TRANSLATE" = "true" ]; then
  echo "::group::Pre-translating via Translation Memory"
  TRANSLATE_ARGS=""
  if [ -n "$INPUT_LANGUAGE" ]; then
    TRANSLATE_ARGS="$TRANSLATE_ARGS --lang $INPUT_LANGUAGE"
  fi
  if [ -n "$INPUT_TM_SCORE" ]; then
    TRANSLATE_ARGS="$TRANSLATE_ARGS --score $INPUT_TM_SCORE"
  fi
  # shellcheck disable=SC2086
  run_ownlate translate $TRANSLATE_ARGS
  echo "::endgroup::"
fi

# ------------------------------------------------------------------
# 3. download_translations → ownlate pull
# ------------------------------------------------------------------
if [ "$INPUT_DOWNLOAD_TRANSLATIONS" = "true" ]; then
  echo "::group::Downloading translations"
  PULL_ARGS=""
  if [ -n "$INPUT_LANGUAGE" ]; then
    PULL_ARGS="--lang $INPUT_LANGUAGE"
  fi
  # shellcheck disable=SC2086
  run_ownlate pull $PULL_ARGS
  echo "::endgroup::"

  # ------------------------------------------------------------------
  # 3a. push_translations → commit & push downloaded files
  # ------------------------------------------------------------------
  if [ "$INPUT_PUSH_TRANSLATIONS" = "true" ]; then
    echo "::group::Committing translations"

    git config user.name  "${INPUT_GITHUB_USER_NAME:-Ownlate Bot}"
    git config user.email "${INPUT_GITHUB_USER_EMAIL:-bot@ownlate.com}"

    git add -A
    if git diff --cached --quiet; then
      echo "No translation changes to commit."
    else
      git commit -m "${INPUT_COMMIT_MESSAGE:-New Ownlate translations}"
      git push
    fi

    echo "::endgroup::"
  fi
fi

# ------------------------------------------------------------------
# 4. check_status → ownlate status
# ------------------------------------------------------------------
if [ "$INPUT_CHECK_STATUS" = "true" ]; then
  echo "::group::Translation status"
  STATUS_ARGS=""
  if [ -n "$INPUT_MIN_PROGRESS" ]; then
    STATUS_ARGS="--min $INPUT_MIN_PROGRESS"
  fi
  # shellcheck disable=SC2086
  run_ownlate status $STATUS_ARGS
  echo "::endgroup::"
fi

# ------------------------------------------------------------------
# 5. arbitrary command
# ------------------------------------------------------------------
if [ -n "$INPUT_COMMAND" ]; then
  echo "::group::Running: ownlate $INPUT_COMMAND $INPUT_COMMAND_ARGS"
  # shellcheck disable=SC2086
  run_ownlate $INPUT_COMMAND $INPUT_COMMAND_ARGS
  echo "::endgroup::"
fi

# Expose last captured output as a step output
if [ -n "$GITHUB_OUTPUT" ]; then
  {
    echo "command_output<<EOF"
    echo "$COMMAND_OUTPUT"
    echo "EOF"
  } >> "$GITHUB_OUTPUT"
fi
