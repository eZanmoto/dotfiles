# Conventions

These rules apply to every project. They're a summary of
<https://github.com/eZanmoto/conventions>, which has the full rules. Before
working on something that they cover, use the matching skill from the
`conventions` plugin: `git`, `projects`, `style`, `rust` or `vue`. If the plugin
isn't installed, then read the matching document in `docs/` of that repository.

If a project has its own rules, then those come first.

## Code style

The main reference for code style is the [Trustap Code
Style](https://trustap.atlassian.net/wiki/spaces/ENGINEERING/pages/427950081/Trustap+Code+Style).

- Stay consistent with the codebase that's being changed, even where it doesn't
  follow these rules.
- Use underscores instead of hyphens in names of all kinds, including files,
  directories, repositories, branches, URLs, error codes and fields. Only use
  hyphens where something outside the project requires them.
- Include the unit in a name when the type doesn't show it, e.g.
  `timeout_seconds`.
- Write comments as full sentences, on their own line, using line comments.
- If a list of parameters, arguments or fields is split over several lines, then
  put each item on its own line.
- Don't leave debugging code in finished code.
- In shell code, quote substitutions and use the long form of arguments. Don't
  start scripts with a shebang line.
- Don't run `rustfmt` or `cargo fmt`.

## Git

- Always work on a branch and open a PR. Never commit to `main` or `master`.
- Name branches `feat_`, `fix_` or `refactor_`, followed by `snake_case`. Each
  branch has one intent. `refactor_` covers everything that isn't a feature or a
  fix, including documentation, tests and upgrades.
- Write the first line of a commit as an instruction, with a capital letter and
  no full stop, in at most 50 characters. Don't use a prefix like `feat:`.
- Only add a description when the reason isn't clear from the diff. Explain what
  and why, not how.
- End commits with the `Co-Authored-By` line, but without a link to the session.
- Make each commit one logical change, with all checks passing.
- Keep PRs small, and don't mix features and refactorings. A PR that depends on
  another PR targets its branch.
- Describe PRs in a short paragraph on what and why, without headings.
- Merge using merge commits. Don't squash or rebase. Resolve conflicts by
  merging the main branch into the branch.

## Projects

- Run the project's checks using `just check`.
- Pin all dependencies to an exact version.
- Define one image in each Dockerfile.
- Don't migrate an existing project to these rules as part of other work. Say
  what's missing instead, so that a TODO can be created.
