# Comments: only what the code cannot say

Code and configuration files carry almost no comments. Names carry the meaning; the reasons behind a
design go in the commit message, `README.md` or `docs/`.

A comment is allowed only for a fact a reader cannot deduce from the code and would otherwise undo
by "fixing" it: a workaround for a bug or quirk outside the repo, a limit of a tool, a non-obvious
side effect. One short line where possible, next to the line it explains.

Never in a comment:

- what the code already says, section headers, commented-out code, docstrings, usage text;
- anything that must be kept up to date when something else changes: counts, lists of names,
  references to other files, roles, sections, line numbers or versions.

Help text a user must see at run time is a real string in the code (a heredoc or a constant), never
printed by reading the file's own comments.
