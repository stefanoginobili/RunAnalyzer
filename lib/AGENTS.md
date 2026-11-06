# Contextual Rules for Source Code (`lib/`) — Clean Code & Flutter Guidelines

These guidelines are mandatory for the **Developer** when writing Dart/Flutter code and serve as the reference checklist for the **Tech Lead** during Code Review:

1. **Meaningful, Intention-Revealing Names**: Variables, functions, classes, widgets, and files must clearly communicate their purpose without requiring superfluous explanatory comments. Follow official Effective Dart naming conventions (`UpperCamelCase` for types, `lowerCamelCase` for members, `snake_case.dart` for files).
2. **Small Functions, Focused Widgets & Single Responsibility (SRP)**:
   - Every function, method, or class must have a single responsibility and maintain low indentation and cyclomatic complexity.
   - Break large UI trees into small, reusable, `const`-constructible Flutter widgets where possible.
3. **SOLID, DRY, and Pragmatic KISS/YAGNI**:
   - Avoid duplicated logic (**DRY** — *Don't Repeat Yourself*).
   - Favor simple, direct, and readable solutions (**KISS** — *Keep It Simple, Stupid*) and avoid speculative bloat (**YAGNI**).
   - **Strategic Foresight**: Invest a small, targeted extra effort (clean boundaries, extensible interfaces/models) where specified by the Tech Lead so future iterations remain frictionless.
4. **Explicit Error Handling**: Never silently ignore exceptions or errors (especially when parsing corrupted `.fit` or `.zip` files); use typed results or clear, contextualized error messages.
5. **Testability, Regression Safety & Counter-Testing**:
   - Strictly separate `.fit`/`.zip` binary parsing and biomechanical/physiological domain calculations (pure Dart, zero Flutter UI dependencies) from state management and Flutter Web UI/chart widgets.
   - Tests in `test/` are written to guarantee that **any future regression immediately turns at least one test red**.
   - Include **counter-tests** (negative assertions, boundary/mutation checks, malformed input tests) to prevent false-positive green tests.
6. **Zero Dead Code & Zero Analyzer Warnings**: Do not leave commented-out code, unused imports, or orphan `TODO` comments without a reference to a backlog task. `dart analyze` (run inside Docker) must report zero issues.
