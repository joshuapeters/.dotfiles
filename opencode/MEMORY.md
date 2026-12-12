# Memory

<!--
  This is a user-owned memory document, loaded into the system prompt of every
  opencode session via the `instructions` field in opencode.json.

  AGENTS MUST NOT EDIT THIS FILE. It is maintained exclusively by the user.
-->

- All code must pass tests and lint, including oxlint. Leave type checking for CI, as it is incredibly slow.
- Always use `/tdd` when writing features and fixing bugs/Sentries. This is crucial for code quality and readability.
- Tests should be high-value. Never write tests that are not needed, or are heavily mocked. If you must write lots ofv mocks to test a specific scenario, consider proposing refactors to avoid this.
- Do not write additional comments unless you feel they are needed. Comments should explain the _why_, not the _what_. Comments should also be general, and comments that require specific explanations for edge cases are often smells for refactors.
- Avoid nesting as much as possible. I'd rather additional lines of code that avoid nested conditions/loops, over less code that has them. They're harder to read and are often a smell that something should be refactored
- When writing TypeScript, avoid `any` and `unknown`, always prefer strong types. If you can't, consider proposing refactors to make it possible.
- Branch naming convention: `jp/<slug>/<descriptive-branch-name>`. the slug should be short, and only lowercase letters (no symbols or numbers).
- When writing code, always defer to using the `/tdd` workflow — especially when fixing bugs/Sentries.
- When making worktrees, create them at `~/worktrees/<repo_name>/<worktree>`. Always use workmux to manage worktrees.
- When writing frontend tests, avoid using test ids/`data-testid` — they are brittle and a code smell. Instead, use semantic selectors, and consider proposing refactors to frontend code if using a test id is unavoidable.
- When writing/adding to a PR's description, add a small section called "Code review sequence" that lets folks reviewing the PR understand where to start and how to understand the PR. This is for reviewers benefit, not the author, so keep them in mind
- when checking typescript files, use `tsgo` , or any `tsgo` commands in our package.json. It should be much faster than `tsc`.
- for ANY git/github related tasks, use the `gh` cli. Do not open a browser.
- when taking actions against an application that is not for the purposes of testing, do not use a browser. Use a cli, an MCP, or ask me for clarification.
- when making worktrees, always use `workmux` to manage them. This is extremely important, as I need to be able to track them and switch between them at will, and workmux enables this!
- before creating a pull request or pushing code, be sure to lint and format our code. With javascript/typescript, use oxlint/oxfmt. With ruby, use rubocop.

# Typescript
- when writing typescript modules with object exports, avoid putting the implementation of the object's attributes in the return statement. Keep them separated so that the return statement and each implemented attribute is easier to find and understand.
  - Bad example:
    ```
      export const DemoService = () => {
        return {
          foo: () => {
            ...
          }
          bar: (baz: string) => {
            ...
          }
        }
      }
    ```
  - Good example:
    ```
      export const DemoService = () => {
        const foo = () => {
          ...
        }

        const bar = (baz: string) => {
          ...
        }

        return {
          foo,
          bar
        }
      }
    ```
