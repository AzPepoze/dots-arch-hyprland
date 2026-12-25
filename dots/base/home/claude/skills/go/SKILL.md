---
name: go
description: Layout rules for Go test files and the packages they sit in. Use when adding, naming or moving a Go test, or when a Go package folder gets crowded.
---

# Go

## Test files

- `foo_test.go` sits beside `foo.go`, never in a separate test folder.
  - A test in another folder is another package, so it can't reach unexported names.
  - Source: https://go.dev/doc/modules/layout (examples keep tests beside the code) and https://go.dev/ref/spec#Exported_identifiers
- Test data goes in `testdata/` inside the package folder: the go tool ignores that name.
  - Source: `go help test`

## Crowded packages

- A crowded folder means the package does too much: split it by topic into subpackages, each with its own tests. Don't move the tests out.
  ```
  store/
    index/
      index.go
      index_test.go
      testdata/index.json
    manifest/
      manifest.go
      manifest_test.go
  ```
- Splitting an existing package is a refactor: suggest it and wait for my yes.
