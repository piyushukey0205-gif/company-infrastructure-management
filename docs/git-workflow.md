# Git Workflow and Merge Conflict Documentation

## Branching strategy
- `main` holds stable, deployable code.
- Feature work is done on branches named `feature/<short-name>`.
- Feature branches reach `main` through GitHub Pull Requests (merge commit).
- Commit messages use the format `type: short description`
  (`feat`, `fix`, `docs`, `build`, `chore`, `merge`).

## Branches and Pull Requests in this project
1. `feature/about-page-details` -> Pull Request #1 into `main` (merged first)
2. `feature/about-page-update`  -> Pull Request #2 into `main` (merged second, after the conflict was resolved)

## Merge conflict: what happened
- File: `app.py`, function `about()`, the second line of the page message.
- Both feature branches were created from the same `main` commit and both
  changed that same line:
  - `feature/about-page-update` added the university name to the sentence.
  - `feature/about-page-details` described the project as a company web application.
- Pull Request #1 (`feature/about-page-details`) was merged into `main` first.
- Pull Request #2 (`feature/about-page-update`) then could not be merged
  automatically because it changed the same line.

## How the conflict was found
On branch `feature/about-page-update`, the command `git merge main` stopped with:

    CONFLICT (content): Merge conflict in app.py
    Automatic merge failed; fix conflicts and then commit the result.

`git status` listed `app.py` as "both modified". Git marked the file:

    <<<<<<< HEAD
    (version from feature/about-page-update)
    =======
    (version from main)
    >>>>>>> main

## How it was resolved
1. Edited `app.py` so that the conflicting lines became one valid version.
2. Removed the three marker lines (`<<<<<<<`, `=======`, `>>>>>>>`).
3. `git add app.py`, then `git commit` created the merge commit
   "merge main into feature/about-page-update and resolve app.py conflict".
4. `git push` updated the branch; Pull Request #2 became mergeable and was merged on GitHub.

The final `app.py` was verified afterwards: no conflict markers remain and the
Python syntax check passes.

## Lesson learned
Pull `main` often, keep branches short-lived, and never commit a file that
still contains conflict markers.
