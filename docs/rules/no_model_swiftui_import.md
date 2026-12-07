# `no_model_swiftui_import`

**No SwiftUI import in model or view model files** · Architecture · default severity: warning

A model or view model file imports SwiftUI even though it declares no View or UI type.

## Rationale

Models and view models should not depend on `SwiftUI`. `ObservableObject` and `@Published` live in `Combine`, and `@Observable` lives in `Observation`. Importing `SwiftUI` in model files leaks presentation types (`Color`, `Image`, `Animation`, `withAnimation`) into state logic and prevents clean separation between state and UI. Files that also declare a `View`, `ViewModifier`, `DynamicProperty`, `UIViewController`, or other UI type are exempt so mixed files and `DynamicProperty` wrappers can keep their `SwiftUI` import.

## How to fix

Replace `import SwiftUI` with `import Combine` (for `ObservableObject` and `@Published`) or `import Observation` (for `@Observable`), and move any SwiftUI-only properties (`Color`, `Image`, `Animation`) to the view layer.

## Reported

```swift
↓import SwiftUI

final class ConfigurationModel: ObservableObject {
    @Published var isEnabled = false
}
```

```swift
↓import SwiftUI

extension ProfileViewModel {
    func reset() {}
}
```

## Not reported

```swift
import Combine

final class ConfigurationModel: ObservableObject {
    @Published var isEnabled = false
}
```

```swift
import SwiftUI

struct ProfileView: View {
    @StateObject private var viewModel = ProfileViewModel()
    var body: some View { EmptyView() }
}

final class ProfileViewModel: ObservableObject {}
```

```swift
import SwiftUI

@propertyWrapper
struct UserObserver: DynamicProperty {
    @StateObject private var storage = Storage()
    var wrappedValue: String { storage.name }
}

private final class Storage: ObservableObject {
    @Published var name = ""
}
```
