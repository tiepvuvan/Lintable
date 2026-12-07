import LintableKit
import SwiftSyntax

public struct NoModelSwiftUIImportRule: Rule {
    public init(options _: NoOptions) {}

    public func check(_ file: LintFile) -> [Violation] {
        let scope = ModelScope(file: file)
        guard scope.hasModelDeclaration, !scope.hasUIDeclaration else { return [] }
        let visitor = SwiftUIImportVisitor(viewMode: .sourceAccurate)
        visitor.walk(file.tree)
        return visitor.violations.sorted { $0.position < $1.position }
    }
}

private final class SwiftUIImportVisitor: SyntaxVisitor {
    var violations: [Violation] = []

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if node.path.first?.name.text == "SwiftUI" {
            violations.append(Violation(
                at: node,
                message: "Don't import `SwiftUI` in a model or view model file. "
                    + "Import `Combine` for `ObservableObject`/`@Published` or `Observation` for `@Observable`, and keep SwiftUI types in the view layer."
            ))
        }
        return .skipChildren
    }
}
