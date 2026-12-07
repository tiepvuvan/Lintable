import LintableRules
import LintableTesting
import Testing

@Suite struct ArchitectureExampleTests {
    @Test func noModelTaskExamplesAreCorrect() {
        verifyExamples(of: NoModelTaskRule.self)
    }

    @Test func noModelWithAnimationExamplesAreCorrect() {
        verifyExamples(of: NoModelWithAnimationRule.self)
    }

    @Test func noModelSwiftUIImportExamplesAreCorrect() {
        verifyExamples(of: NoModelSwiftUIImportRule.self)
    }
}

@Suite struct NoModelTaskRuleTests {
    @Test func reportsUnstructuredTasksAndStoredTaskProperties() {
        assertLint(NoModelTaskRule.self, """
        final class ConfigurationModel: ObservableObject {
            private var activeTask: 1️⃣Task<Void, Never>?
            private var tasksByID: [String: 2️⃣Swift.Task<Int, Error>] = [:]

            init() {
                3️⃣Task { await load() }
            }

            func pickZone() {
                4️⃣Task(priority: .userInitiated) {
                    await fetch()
                }
                5️⃣Task.detached {
                    await backgroundWork()
                }
                _ = 6️⃣Task<String, Error> {
                    try await compute()
                }
                7️⃣Task.init(operation: { await fetch() })
            }
        }
        """)
    }

    @Test func reportsInObservableMacroNestedNamespaceAndCrossFileExtensions() {
        assertLint(NoModelTaskRule.self, """
        extension Feature {
            @Observable
            final class DetailState {
                func reload() {
                    1️⃣Task { await fetch() }
                }
            }
        }

        extension FlowViewModel {
            func start() {
                2️⃣Task { await boot() }
            }
        }
        """)
    }

    @Test func allowsCooperativeTaskAPIsAndStructuredConcurrency() {
        assertLint(NoModelTaskRule.self, """
        @MainActor
        final class VerificationModel: ObservableObject {
            func poll() async throws {
                while !Task.isCancelled {
                    try Task.checkCancellation()
                    try await Task.sleep(for: .seconds(5))
                    await Task.yield()
                    await withTaskGroup(of: Void.self) { group in
                        group.addTask { await self.check() }
                    }
                }
            }

            func check() async {}
        }
        """)
    }

    @Test func ignoresViewsViewControllersAndServices() {
        assertLint(NoModelTaskRule.self, """
        struct SettingsScreen: View {
            var body: some View {
                Button("Go") {
                    Task { await run() }
                }
            }
        }

        final class LegacyViewController: UIViewController, ObservableObject {
            private var loadTask: Task<Void, Never>?

            func load() {
                loadTask = Task { await fetch() }
            }
        }

        final class SyncService {
            private var syncTask: Task<Void, Never>?

            func start() {
                syncTask = Task { await run() }
            }
        }
        """)
    }

    @Test func distinguishesNestedModelInsideViewAndViewInsideModel() {
        assertLint(NoModelTaskRule.self, """
        struct OuterScreen: View {
            final class InnerModel: ObservableObject {
                func trigger() {
                    1️⃣Task { await run() }
                }
            }

            var body: some View {
                Button("Go") {
                    Task { await run() }
                }
            }
        }

        final class OuterModel: ObservableObject {
            struct InnerView: View {
                var body: some View {
                    Button("Go") {
                        Task { await run() }
                    }
                }
            }
        }
        """)
    }
}

@Suite struct NoModelWithAnimationRuleTests {
    @Test func reportsWithAnimationInsideModelsAndMixedFiles() {
        assertLint(NoModelWithAnimationRule.self, """
        struct Screen: View {
            @StateObject private var model = ScreenModel()

            var body: some View {
                Button("Tap") {
                    withAnimation {
                        model.toggle()
                    }
                }
            }
        }

        final class ScreenModel: ObservableObject {
            @Published var expanded = false

            func toggle() {
                1️⃣withAnimation(.snappy) {
                    expanded.toggle()
                }
            }
        }

        extension FlowViewModel {
            func select() {
                2️⃣SwiftUI.withAnimation {
                    apply()
                }
            }
        }
        """)
    }

    @Test func ignoresUIViewControllerAndViews() {
        assertLint(NoModelWithAnimationRule.self, """
        final class HostingController: UIViewController, ObservableObject {
            func animate() {
                withAnimation {
                    update()
                }
            }
        }
        """)
    }
}

@Suite struct NoModelSwiftUIImportRuleTests {
    @Test func reportsSwiftUIImportInPureModelFiles() {
        assertLint(NoModelSwiftUIImportRule.self, """
        import Foundation
        1️⃣import SwiftUI

        extension HabitGate.UI {
            final class ConfigurationModel: ObservableObject {
                @Published var enabled = false
            }
        }
        """)
    }

    @Test func reportsSwiftUIImportInModelExtensionFiles() {
        assertLint(NoModelSwiftUIImportRule.self, """
        1️⃣import SwiftUI

        extension FlowViewModel {
            func next() {}
        }
        """)
    }

    @Test func allowsSwiftUIImportInMixedViewAndDynamicPropertyFiles() {
        assertLint(NoModelSwiftUIImportRule.self, """
        import SwiftUI

        struct CardView: View {
            @StateObject private var model = CardModel()
            var body: some View { EmptyView() }
        }

        final class CardModel: ObservableObject {}
        """)

        assertLint(NoModelSwiftUIImportRule.self, """
        import Combine
        import SwiftUI

        @propertyWrapper
        struct UserInfoWrapper: DynamicProperty {
            @StateObject private var observer = UserInfoObserver()
            var wrappedValue: String { observer.name }
        }

        private final class UserInfoObserver: ObservableObject {
            @Published var name = ""
        }
        """)
    }

    @Test func allowsSwiftUIImportInNonModelFiles() {
        assertLint(NoModelSwiftUIImportRule.self, """
        import SwiftUI

        extension Color {
            static let brand = Color.blue
        }
        """)
    }
}
