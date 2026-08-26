# GitHub PR API Reference

## Prerequisites

- `gh` CLI authenticated with repo scope
- Working directory inside the target repository

## Resolve PR and repo context

Determine owner and repo:
```bash
gh repo view --json owner,name -q '"\(.owner.login)/\(.name)"'
```

Determine PR number (if not provided):
```bash
gh pr view --json number -q .number
```

If a URL is provided, extract PR number from it. If a number is provided, use directly.

## Fetch unresolved review threads

```bash
gh api graphql -f query='
query($owner: String!, $repo: String!, $pr: Int!) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $pr) {
      title
      url
      headRefName
      reviewThreads(first: 100) {
        nodes {
          id
          isResolved
          isOutdated
          path
          line
          startLine
          comments(first: 20) {
            nodes {
              id
              author { login }
              body
              diffHunk
              path
              line
              originalLine
              startLine
              originalStartLine
            }
          }
        }
      }
    }
  }
}' -f owner=OWNER -f repo=REPO -F pr=NUMBER
```

Filter to threads where:
1. `isResolved` is `false`
2. `isOutdated` is `false`

## Reply to a thread

```bash
gh api graphql -f query='
mutation($threadId: ID!, $body: String!) {
  addPullRequestReviewThreadReply(input: {
    pullRequestReviewThreadId: $threadId
    body: $body
  }) {
    comment { id }
  }
}' -f threadId=THREAD_ID -f body=REPLY_BODY
```

## Resolve a thread

```bash
gh api graphql -f query='
mutation($threadId: ID!) {
  resolveReviewThread(input: {
    threadId: $threadId
  }) {
    thread { isResolved }
  }
}' -f threadId=THREAD_ID
```

## Check user type (bot detection fallback)

```bash
gh api users/USERNAME -q '.type'
```

Returns `"User"` for humans, `"Bot"` for GitHub App accounts.

## List repo collaborators (bot detection heuristic)

```bash
gh api repos/OWNER/REPO/collaborators -q '.[].login'
```

## List PR reviewers

```bash
gh api repos/OWNER/REPO/pulls/NUMBER/reviews -q '.[].user.login'
```
