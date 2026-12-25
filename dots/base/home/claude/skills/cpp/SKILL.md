---
name: cpp
description: Layout rules for C++ classes, their .cpp files (section order, member order, matching function order) and test files. Use when writing, reviewing or reordering a C++ class or header, or when adding, naming or moving a C++ test.
---

# C++

## Class header

- One block per access level, in this order: `public`, `protected`, `private`.
  - Each label appears once per class.
- Inside each block, this order:
  1. Types and aliases
  2. Static constants and static functions
  3. Constructors, destructor, assignment
  4. Methods
  5. Fields
- Source: Google C++ style guide, Declaration Order: https://google.github.io/styleguide/cppguide.html#Declaration_Order

## .cpp file

- Function definitions follow the same order as the header declarations.

## Moving members

- Member functions can move freely: inline bodies see every member of the class.
- Data members keep their relative order: they are initialized in declaration order, not in the order of the initializer list.
  - Source: https://en.cppreference.com/w/cpp/language/constructor (Initialization order)

## Test files

- Tests live in `tests/`, which mirrors `src/`: same subfolders, same file name plus `_test`.
  ```
  src/audio/decoder.cpp
  tests/audio/decoder_test.cpp
  ```
- Name them `*_test.cpp`, not `tst_*` or `test_*`.
- Moving or renaming a source file moves its test in the same change.
