# `no_model_task`

**No Task in models or view models** · Architecture · default severity: warning

An ObservableObject, @Observable type, Model, or ViewModel spawns or stores an unstructured Task.

## Rationale

Models and view models should expose `async` methods instead of spawning fire-and-forget `Task`s or managing stored `Task` handles by hand. Unstructured tasks break structured cancellation, leak past a view's lifetime, and force manual `cancel()` plumbing in `deinit` and `onDisappear`. Keeping concurrency structured lets the view or view controller own the task lifecycle through `.task`, `.task(id:)`, or a controller-scoped task. Applies to any `ObservableObject`, `@Observable`, `*Model`, or `*ViewModel` type and its extensions, excluding `View`, `ViewModifier`, `DynamicProperty`, and `UIViewController` subclasses. Cooperative APIs such as `Task.isCancelled`, `Task.checkCancellation()`, `Task.sleep`, `Task.yield()`, and `withTaskGroup` stay allowed.

## How to fix

Make the method `async` and remove any stored `Task` handle from the model or view model. Call the `async` method from the SwiftUI view via `.task` or `.task(id:)` triggered by view state, or from a view controller that cancels the task with its lifecycle.

## Reported

```swift
@MainActor
final class ConfigurationModel: ObservableObject {
    private var loadTask: ↓Task<Void, Never>?

    func pickZone() {
        ↓Task {
            await loadZone()
        }
    }
}
```

```swift
@Observable
final class ProfileViewModel {
    func refresh() {
        ↓Task.detached {
            await sync()
        }
    }
}
```

## Not reported

```swift
@MainActor
final class ConfigurationModel: ObservableObject {
    func pickZone() async {
        guard !Task.isCancelled else { return }
        try? await Task.sleep(for: .milliseconds(100))
        await loadZone()
    }
}

struct ConfigurationScreen: View {
    @ObservedObject var model: ConfigurationModel
    @State private var pickTrigger: UUID?

    var body: some View {
        Button("Pick Zone") {
            pickTrigger = UUID()
        }
        .task(id: pickTrigger) {
            guard pickTrigger != nil else { return }
            await model.pickZone()
        }
    }
}
```
