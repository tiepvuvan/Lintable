import LintableKit
import SwiftSyntax

public struct NoModelTaskRule: Rule {
    public init(options _: NoOptions) {}

    public func check(_ file: LintFile) -> [Violation] {
        let scope = ModelScope(file: file)
        guard scope.hasModelDeclaration else { return [] }
        let visitor = ModelTaskVisitor(scope: scope)
        visitor.walk(file.tree)
        return visitor.violations.sorted { $0.position < $1.position }
    }
}

private final class ModelTaskVisitor: SyntaxVisitor {
    let scope: ModelScope
    var violations: [Violation] = []

    init(scope: ModelScope) {
        self.scope = scope
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let modelName = scope.enclosingModelName(of: node), isUnstructuredTaskCreation(node) {
            violations.append(Violation(
                at: node,
                message: "Don't create an unstructured `Task` inside `\(modelName)`. "
                    + "Mark the method `async` so the view or controller runs it in a structured concurrent context (for example, `.task(id:)`)."
            ))
        }
        return .visitChildren
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        guard isMemberProperty(node), let modelName = scope.enclosingModelName(of: node) else {
            return .visitChildren
        }
        for binding in node.bindings {
            if let typeAnnotation = binding.typeAnnotation, let taskType = firstTaskType(in: typeAnnotation.type) {
                violations.append(Violation(
                    at: taskType,
                    message: "Don't store a `Task` handle on `\(modelName)`. "
                        + "Expose an `async` method so the view or controller owns the task lifecycle and cancellation."
                ))
            }
        }
        return .visitChildren
    }

    private func isMemberProperty(_ node: VariableDeclSyntax) -> Bool {
        node.parent?.is(MemberBlockItemSyntax.self) == true
    }

    private func isUnstructuredTaskCreation(_ call: FunctionCallExprSyntax) -> Bool {
        let callee = call.calledExpression
        if isDirectTaskTypeReference(callee) {
            return hasTaskCreationShape(call)
        }
        if let specialized = callee.as(GenericSpecializationExprSyntax.self),
           isDirectTaskTypeReference(specialized.expression)
        {
            return true
        }
        if let member = callee.as(MemberAccessExprSyntax.self), let base = member.base {
            let memberName = member.declName.baseName.text
            if isTaskBaseExpression(base) {
                if memberName == "detached" {
                    return true
                }
                if memberName == "init" {
                    return hasTaskCreationShape(call)
                }
            }
        }
        return false
    }

    private func isTaskBaseExpression(_ expr: ExprSyntax) -> Bool {
        if isDirectTaskTypeReference(expr) {
            return true
        }
        if let specialized = expr.as(GenericSpecializationExprSyntax.self) {
            return isDirectTaskTypeReference(specialized.expression)
        }
        return false
    }

    private func isDirectTaskTypeReference(_ expr: ExprSyntax) -> Bool {
        if let ref = expr.as(DeclReferenceExprSyntax.self) {
            return ref.baseName.text == "Task"
        }
        if let member = expr.as(MemberAccessExprSyntax.self),
           member.declName.baseName.text == "Task",
           let base = member.base?.as(DeclReferenceExprSyntax.self)
        {
            return base.baseName.text == "Swift" || base.baseName.text == "_Concurrency"
        }
        return false
    }

    private func hasTaskCreationShape(_ call: FunctionCallExprSyntax) -> Bool {
        if call.trailingClosure != nil {
            return true
        }
        return call.arguments.contains { $0.label?.text == "operation" }
    }

    private func firstTaskType(in type: TypeSyntax) -> Syntax? {
        let finder = TaskTypeFinder(viewMode: .sourceAccurate)
        finder.walk(type)
        return finder.match
    }
}

private final class TaskTypeFinder: SyntaxVisitor {
    var match: Syntax?

    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        guard match == nil else { return .skipChildren }
        if node.name.text == "Task", node.genericArgumentClause?.arguments.count == 2 {
            match = Syntax(node)
            return .skipChildren
        }
        return .visitChildren
    }

    override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
        guard match == nil else { return .skipChildren }
        let baseName = node.baseType.trimmedDescription
        if baseName == "Swift" || baseName == "_Concurrency",
           node.name.text == "Task",
           node.genericArgumentClause?.arguments.count == 2
        {
            match = Syntax(node)
            return .skipChildren
        }
        return .visitChildren
    }
}
