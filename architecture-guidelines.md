# Swift and SwiftUI Architecture Guidelines

This document captures architecture guidance for developing a macOS or iOS application using Swift and SwiftUI.

## System Overview
- Build the app as a set of clear layers instead of a single monolith.
- Keep platform UI concerns separate from domain and data concerns.
- Treat the codebase as modular from the start so features can evolve independently.

## High-Level Code Organization
- `BackgroundControllers/`: Background and asynchronous orchestration.
- `Initializers/`: Initialization and startup wiring.
- `Models/`: Domain-facing model layer access and composition.
- `UserActions/`: User-triggered action handlers and workflows.
- `Validators/`: Validation logic and rule enforcement.
- `Views/`: SwiftUI views and presentation surface.
- `ViewHelpers/`: UI support helpers used by views.

## Architectural Patterns
- Use layered architecture with explicit boundaries between UI, domain, and infrastructure.
- Prefer unidirectional data flow for SwiftUI screens.
- Keep view state in testable types (for example, view models or reducers) rather than in view bodies.
- Use protocol-based abstractions to isolate side effects and support mocking.
- Inject dependencies explicitly (constructor injection by default).

## Concurrency and Background Work
- Use structured concurrency (`async`/`await`, `Task`, task groups) for asynchronous flows.
- Keep long-running work outside views; trigger through state/domain layers.
- Centralize cancellation handling for user-initiated and lifecycle-driven tasks.
- Ensure UI updates happen on the main actor.
- Execute user-triggered actions on the main thread.
- Mark model-layer entry points with `@MainActor` so model functions are called on the main thread.

## Model Layer Conventions
- Store SwiftData types in `Models/`.
- Expose model-layer operations in `Models/` through model extensions using the `Model+Operations.swift` naming pattern.
- Define these operations as `static` functions on the model type to provide a consistent, discoverable API surface.

## Package and Module Boundaries
- Split reusable functionality into Swift packages when ownership or reuse is clear.
- Keep module APIs narrow and stable; avoid exposing internal implementation details.
- Place cross-cutting concerns (logging, analytics, feature flags) behind interfaces in dedicated modules.

## Testing Guidelines
- Mirror test structure to source modules for discoverability.
- Focus tests on stable behavior at domain and state-management boundaries.
- Prefer lightweight integration tests for repositories and adapters.
- Keep UI tests for critical flows and accessibility behavior.
- Tests must not include frameworks or types that depend on SwiftUI, AppKit, or UIKit.
- Use deterministic fixtures/builders and avoid hidden global state.
- Use test-driven development for new components and behavior changes.
- Define the component interface first.
- Write tests against that interface before implementation.
- Implement only what is needed to satisfy the tests.
- Verify implementation by running the tests and ensuring they pass.

## Naming and Placement Conventions
- Use feature-oriented naming that reflects business intent.
- Keep extensions scoped and purposeful (for example `Type+Formatting.swift`).
- Co-locate files with the module that owns the behavior.
