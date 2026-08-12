#!/usr/bin/env bats

# test_blog_recent_content.sh - CLI guard coverage for recent content helper.

setup() {
    export TEST_ROOT
    TEST_ROOT="$(mktemp -d)"
    export CONTENT_DIR="$TEST_ROOT/content"
    mkdir -p "$CONTENT_DIR/posts"
    cat > "$CONTENT_DIR/posts/example.md" <<'EOF'
---
title: Example
date: 2026-05-19
---
EOF
}

teardown() {
    rm -rf "$TEST_ROOT"
}

@test "blog recent content help does not require BLOG_CONTENT_DIR" {
    run bash "$BATS_TEST_DIRNAME/../scripts/blog_recent_content.sh" --help

    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: blog_recent_content.sh [limit]"* ]]
    [[ "$output" != *"Traceback"* ]]
}

@test "blog recent content rejects non-numeric limit without Python traceback" {
    run env \
        BLOG_CONTENT_DIR="$CONTENT_DIR" \
        bash "$BATS_TEST_DIRNAME/../scripts/blog_recent_content.sh" nope

    [ "$status" -eq 2 ]
    [[ "$output" == *"Limit must be a positive integer: nope"* ]]
    [[ "$output" != *"Traceback"* ]]
}

@test "blog recent content rejects zero limit" {
    run env \
        BLOG_CONTENT_DIR="$CONTENT_DIR" \
        bash "$BATS_TEST_DIRNAME/../scripts/blog_recent_content.sh" 0

    [ "$status" -eq 2 ]
    [[ "$output" == *"Limit must be a positive integer: 0"* ]]
}
