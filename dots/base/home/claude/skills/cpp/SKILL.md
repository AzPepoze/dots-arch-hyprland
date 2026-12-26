---
name: cpp
description: Rules for C++ enums, constants and where they live, and layout rules for classes, their .cpp files (section order, member order, matching function order) and test files. Use when writing, reviewing or speccing C++ code, when adding a constant or a fixed set of values, or when adding, naming or moving a C++ test.
---

# C++

## Constants

- Used by one file: `constexpr` at the top of that file.
- Used by several files: a `constants/` folder in their area, one file per topic. Used by several areas: the `constants/` folder of the shared area.
  ```
  src/server/constants/limits.h
  src/protocol/constants/debug_words.h
  ```
- No raw number or text with a meaning inside a function: name it.

## Enums

- **A fixed set of values is an `enum class`**, never loose constants, raw numbers or raw text. Values are PascalCase: `ProgramState::Crashed`.
  - Source: https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#renum-set and `#renum-class`
- **One enum per idea:** two enums that say the same thing become one.
- **Text of an enum:** one table next to the enum, used in both directions (`toText`, `parse...`). No second copy of a word anywhere.
- **`switch` over an enum has no `default`:** then `-Wall` reports a value that was forgotten. With a `default` it stays silent.
  - After the switch: `std::unreachable()`, or a real fallback when the value comes from outside (file, network, shared memory).
  - Run on clang and gcc: `-Wswitch` warns without `default`, not with it.
- **Values fixed by a file format, protocol or OS:** give the underlying type and each number. Otherwise leave both out.
  - Example: `enum class PageProtection : uint32_t { NoAccess = 0x01, ReadOnly = 0x02 };`
  - Source: `#renum-underlying` and `#renum-value` on the same page
- **Flags that are combined:** an `enum class` with its own `|` and `&` operators, not plain integers.
  - Source: `#renum-oper` on the same page
- **Values from outside** are checked before they are used as an enum.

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
