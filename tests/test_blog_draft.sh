#!/usr/bin/env bats

# Provider-free draft title checks. Only temporary synthetic archetypes are used.

setup() {
    export TEST_ROOT
    TEST_ROOT="$(mktemp -d)"
    export BLOG_DIR="$TEST_ROOT/site with \"quotes\""
    export DRAFTS_DIR="$TEST_ROOT/drafts with \"quotes\""
    mkdir -p "$BLOG_DIR/archetypes"
    printf '%s\n' '---' 'title: "Placeholder"' 'draft: true' '---' > "$BLOG_DIR/archetypes/blog.md"
}

teardown() {
    rm -rf "$TEST_ROOT"
}

@test "draft title and path are passed to Python as data" {
    local title='A "quoted" draft \ title
Second line: café'

    run bash -c 'source "$1"; source "$2"; draft_from_archetype blog sample --title "$3"' _ \
        "$BATS_TEST_DIRNAME/../scripts/lib/blog_common.sh" \
        "$BATS_TEST_DIRNAME/../scripts/lib/blog_gen.sh" "$title"

    [ "$status" -eq 0 ]
    [[ "$output" == *"Created draft at"* ]]
    [[ "$output" != *"SyntaxError"* ]]

    run python3 -c 'import json,sys; from pathlib import Path; lines=Path(sys.argv[1]).read_text().splitlines(); title=next(line.split(":",1)[1].strip() for line in lines if line.startswith("title:")); assert json.loads(title)==sys.argv[2]; assert "draft: true" in lines' \
        "$DRAFTS_DIR/blog/sample.md" "$title"
    [ "$status" -eq 0 ]
}

@test "draft title rewrite failure is reported without successful creation" {
    mkdir -p "$TEST_ROOT/bin"
    cat > "$TEST_ROOT/bin/python3" <<'SH'
#!/bin/sh
echo 'Synthetic title rewrite failure' >&2
exit 41
SH
    chmod +x "$TEST_ROOT/bin/python3"

    run env PATH="$TEST_ROOT/bin:$PATH" bash -c 'source "$1"; source "$2"; draft_from_archetype blog sample --title "Test title"' _ \
        "$BATS_TEST_DIRNAME/../scripts/lib/blog_common.sh" \
        "$BATS_TEST_DIRNAME/../scripts/lib/blog_gen.sh"

    [ "$status" -eq 1 ]
    [[ "$output" == *"Synthetic title rewrite failure"* ]]
    [[ "$output" == *"Unable to set draft title"* ]]
    [[ "$output" != *"Created draft at"* ]]
    cmp "$BLOG_DIR/archetypes/blog.md" "$DRAFTS_DIR/blog/sample.md"
}
