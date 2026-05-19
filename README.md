# Blog Factory

Blog Factory is the extracted blog publishing and content-workflow product from `dotfiles`.

The old dotfiles commands remain available through compatibility wrappers:

- `blog`
- `blog.sh`
- `blog-recent`
- `blog_recent_content.sh`

## Setup

Place this repo at:

```bash
~/Projects/blog-factory
```

Or point dotfiles at another checkout:

```bash
export BLOG_FACTORY_HOME="$HOME/Projects/blog-factory"
```

Set `BLOG_DIR` to the Hugo/blog repository you want to manage:

```bash
export BLOG_DIR="$HOME/Projects/my-blog"
```

Optional path overrides:

```bash
export BLOG_CONTENT_DIR="$BLOG_DIR/content"
export BLOG_ARCHETYPES_DIR="$BLOG_DIR/archetypes"
export BLOG_STANDARDS_FILE="$BLOG_DIR/GUIDE-WRITING-STANDARDS.md"
export BLOG_CONTRIBUTING_FILE="$BLOG_DIR/CONTRIBUTING.md"
```

## Commands

```bash
scripts/blog.sh status
scripts/blog.sh stubs
scripts/blog.sh recent
scripts/blog.sh ideas list
scripts/blog.sh generate "Title" -p guide
scripts/blog.sh refine path/to/file.md
scripts/blog.sh publish
scripts/blog_recent_content.sh 10
```

## Dependencies

Required:

- Bash
- Python 3
- Git

Optional:

- Hugo, for `blog publish`
- AI dispatcher utilities from dotfiles, for generation/refinement commands

The repo includes the shell libraries needed by the blog workflow. AI-powered commands can also use the parent dotfiles checkout when `DOTFILES_DIR` is set.

## Tests

```bash
bats tests/test_blog_lifecycle.sh tests/test_blog_status.sh tests/test_blog_stubs.sh
```

## Dotfiles Compatibility

The dotfiles repo keeps wrappers only. If this checkout is absent, wrapper commands print a short setup message and exit without a Python stack trace.
