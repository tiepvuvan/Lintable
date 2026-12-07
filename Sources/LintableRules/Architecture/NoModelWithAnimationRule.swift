import LintableKit
import SwiftSyntax

public struct NoModelWithAnimationRule: Rule {
    public init(options _: NoOptions) {}

    public func check(_ file: LintFile) -> [Violation] {
        let scope = ModelScope(file: file)
        guard scope.hasModelDeclaration else { return [] }
        let visitor = ModelWithAnimationVisitor(scope: scope)
        visitor.walk(file.tree)
        return visitor.violations.sorted { $0.position < $1.position }
    }
}

private final class ModelWithAnimationVisitor: SyntaxVisitor {
    let scope: ModelScope
    var violations: [Violation] = []

    init(scope: ModelScope) {
        self.scope = scope
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let modelName = scope.enclosingModelName(of: node), isWithAnimationCall(node) {
            violations.append(Violation(
                at: node,
                message: "Don't call `withAnimation` inside `\(modelName)`. "
                    + "Keep models UI-agnostic and animate state changes in the SwiftUI view using `.animation(_:value:)` or `withAnimation`."
            ))
        }
        return .visitChildren
    }

    private func isWithAnimationCall(_ call: FunctionCallExprSyntax) -> Bool {
        let callee = call.calledExpression
        if let ref = callee.as(DeclReferenceExprSyntax.self) {
            return ref.baseName.text == "withAnimation"
        }
        if let member = callee.as(MemberAccessExprSyntax.self),
           member.declName.baseName.text == "withAnimation",
           let base = member.base?.as(DeclReferenceExprSyntax.self)
        {
            return base.baseName.text == "SwiftUI"
        }
        return false
    }
}
