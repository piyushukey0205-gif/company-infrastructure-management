# Git Workflow and Merge Conflict Documentation

## Branching strategy
- `main` holds stable, deployable code.
- Every change is made on a feature branch named `feature/<short-name>`.
- Changes reach `main` only through a GitHub Pull Request (merge commit).
- Commit messages use the format `type: short description`
  (`feat`, `fix`, `docs`, `build`, `chore`, `merge`).

## Branches and Pull Requests in this project
1. `feature/about-page-update` -> Pull Request into `main`
2. `feature/about-page-details` -> Pull Request into `main`

## Merge conflict: what happened
- File: `app.py`, function `about()`, the second line of the page message.
- Both feature branches were created from the same `main` commit and both
  changed that same line:
  - `feature/about-page-update` mentioned the university.
  - `feature/about-page-details` described a company web application.
- Pull Request 1 was merged into `main` first.
- Pull Request 2 then showed "This branch has conflicts that must be resolved".

## How the conflict was found
Command: `git merge main` (while on `feature/about-page-details`)

    CONFLICT (content): Merge conflict in app.py
    Automatic merge failed; fix conflicts and then commit the result.

`git status` listed `app.py` as "both modified". Git marked the file:

    <<<<<<< HEAD
    (version from feature/about-page-details)
    =======
    (version from main)
    >>>>>>> main

## How it was resolved
1. Read both versions and kept the useful parts of each.
2. Replaced the whole marked block with one final line.
3. Checked that no markers remained (`grep -nE '^(<<<<<<<|=======|>>>>>>>)' app.py`).
4. Checked the Python syntax (`python3 -c "import ast; ast.parse(open('app.py').read())"`).
5. `git add app.py`, `git commit` (merge commit), `git push`.
6. The Pull Request became mergeable and was merged on GitHub.

## Lesson learned
Pull `main` often, keep branches short-lived, and never commit a file that
still contains conflict markers.
