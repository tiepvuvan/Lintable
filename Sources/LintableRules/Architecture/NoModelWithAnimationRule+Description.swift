import LintableKit

public extension NoModelWithAnimationRule {
    static let description = RuleDescription(
        id: "no_model_with_animation",
        name: "No withAnimation in models or view models",
        summary: "An ObservableObject, @Observable type, Model, or ViewModel calls SwiftUI's withAnimation.",
        rationale: """
        Animation is a presentation concern that belongs to the view, not to state mutations inside a model or view \
        model. Calling `withAnimation` in a model couples domain logic to SwiftUI, breaks view-controlled animation \
        curves and reduced-motion decisions, and makes model methods harder to reuse across views or test cleanly. \
        Applies to any `ObservableObject`, `@Observable`, `*Model`, or `*ViewModel` type and its extensions, excluding \
        `View`, `ViewModifier`, `DynamicProperty`, and `UIViewController` subclasses.
        """,
        category: .architecture,
        defaultSeverity: .warning,
        triggeringExamples: [
            Example("""
            final class ConfigurationModel: ObservableObject {
                @Published var isEnabled = false

                func toggle() {
                    1️⃣withAnimation {
                        isEnabled.toggle()
                    }
                }
            }
            """),
        ],
        nonTriggeringExamples: [
            Example("""
            final class ConfigurationModel: ObservableObject {
                @Published var isEnabled = false

                func toggle() {
                    isEnabled.toggle()
                }
            }

            struct ConfigurationScreen: View {
                @ObservedObject var model: ConfigurationModel

                var body: some View {
                    Button("Toggle") {
                        withAnimation {
                            model.toggle()
                        }
                    }
                }
            }
            """),
        ],
        howToFix: """
        Mutate the model's state directly without `withAnimation`, and drive the animation from the SwiftUI view with \
        `.animation(_:value:)` or `withAnimation` around the user action.
        """
    )
}
