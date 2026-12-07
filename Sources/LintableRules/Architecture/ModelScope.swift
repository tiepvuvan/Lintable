import LintableKit
import SwiftSyntax

struct ModelScope {
    static let excludedUITypes: Set<String> = [
        "App",
        "ControlWidget",
        "DynamicProperty",
        "NSView",
        "NSViewController",
        "NSViewControllerRepresentable",
        "NSViewRepresentable",
        "PreviewProvider",
        "Scene",
        "UICollectionReusableView",
        "UICollectionViewCell",
        "UICollectionViewController",
        "UIHostingController",
        "UINavigationController",
        "UIPageViewController",
        "UISplitViewController",
        "UITabBarController",
        "UITableViewCell",
        "UITableViewController",
        "UIView",
        "UIViewController",
        "UIViewControllerRepresentable",
        "UIViewRepresentable",
        "View",
        "ViewModifier",
        "WKHostingController",
        "WKInterfaceController",
        "WKInterfaceObjectRepresentable",
        "Widget",
    ]

    static let swiftUIExtendedTypes: Set<String> = [
        "Animation",
        "AnyTransition",
        "Binding",
        "ButtonStyle",
        "Color",
        "ContentTransition",
        "EnvironmentValues",
        "Font",
        "Image",
        "LabelStyle",
        "Shape",
        "ShapeStyle",
        "Text",
        "Transition",
        "View",
        "ViewModifier",
    ]

    static let modelSuffixes: [String] = [
        "ViewModel",
        "Model",
    ]

    let index: SyntaxIndex
    let declaredModelNames: Set<String>
    let declaredUITypeNames: Set<String>
    let hasModelDeclaration: Bool
    let hasUIDeclaration: Bool

    init(file: LintFile) {
        index = file.index
        let collector = FileTypeCollector(index: file.index)
        collector.walk(file.tree)
        declaredModelNames = collector.declaredModelNames
        declaredUITypeNames = collector.declaredUITypeNames
        hasModelDeclaration = collector.hasModelDeclaration
        hasUIDeclaration = collector.hasUIDeclaration
    }

    func enclosingModelName(of node: some SyntaxProtocol) -> String? {
        for type in index.types(of: node) {
            if type.kind == .enum || type.kind == .protocol {
                continue
            }
            if isExcludedUIType(type) {
                return nil
            }
            if isModelType(type) {
                return type.name
            }
            if type.kind != .extension {
                return nil
            }
        }
        return nil
    }

    func isExcludedUIType(_ type: TypeContext) -> Bool {
        if Self.excludedUITypes.contains(type.name) {
            return true
        }
        if declaredUITypeNames.contains(type.name) {
            return true
        }
        return index.inheritsFrom(type, anyOf: Self.excludedUITypes)
    }

    func isModelType(_ type: TypeContext) -> Bool {
        guard type.kind != .enum, type.kind != .protocol, !isExcludedUIType(type) else {
            return false
        }
        if declaredModelNames.contains(type.name) {
            return true
        }
        if Self.conformsToObservableObject(type, index: index) {
            return true
        }
        if Self.hasObservableAttribute(on: type.node) {
            return true
        }
        return Self.hasModelSuffix(type.name)
    }

    static func conformsToObservableObject(_ type: TypeContext, index: SyntaxIndex) -> Bool {
        index.inheritsFrom(type, anyOf: ["ObservableObject"])
    }

    static func hasObservableAttribute(on node: Syntax) -> Bool {
        let attributes: AttributeListSyntax?
        if let decl = node.as(ClassDeclSyntax.self) {
            attributes = decl.attributes
        } else if let decl = node.as(StructDeclSyntax.self) {
            attributes = decl.attributes
        } else if let decl = node.as(ActorDeclSyntax.self) {
            attributes = decl.attributes
        } else {
            attributes = nil
        }
        guard let attributes else { return false }
        return attributes.contains { element in
            guard case let .attribute(attribute) = element else { return false }
            let name = attribute.attributeName.trimmedDescription
            return name == "Observable" || name == "Observation.Observable"
        }
    }

    static func hasModelSuffix(_ name: String) -> Bool {
        modelSuffixes.contains { name.hasSuffix($0) }
    }
}

private final class FileTypeCollector: SyntaxVisitor {
    let index: SyntaxIndex
    var declaredModelNames: Set<String> = []
    var declaredUITypeNames: Set<String> = []
    var hasModelDeclaration = false
    var hasUIDeclaration = false
    private var extensionTypes: [TypeContext] = []

    init(index: SyntaxIndex) {
        self.index = index
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        recordConcrete(Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        recordConcrete(Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        recordConcrete(Syntax(node))
        return .visitChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        if let type = TypeContext(Syntax(node)) {
            extensionTypes.append(type)
        }
        return .visitChildren
    }

    override func visitPost(_ node: SourceFileSyntax) {
        for type in extensionTypes {
            if ModelScope.excludedUITypes.contains(type.name)
                || ModelScope.swiftUIExtendedTypes.contains(type.name)
                || declaredUITypeNames.contains(type.name)
                || index.inheritsFrom(type, anyOf: ModelScope.excludedUITypes)
            {
                declaredUITypeNames.insert(type.name)
                hasUIDeclaration = true
                continue
            }
            if declaredModelNames.contains(type.name)
                || ModelScope.conformsToObservableObject(type, index: index)
                || ModelScope.hasModelSuffix(type.name)
            {
                declaredModelNames.insert(type.name)
                hasModelDeclaration = true
            }
        }
    }

    private func recordConcrete(_ node: Syntax) {
        guard let type = TypeContext(node) else { return }
        if ModelScope.excludedUITypes.contains(type.name)
            || index.inheritsFrom(type, anyOf: ModelScope.excludedUITypes)
        {
            declaredUITypeNames.insert(type.name)
            hasUIDeclaration = true
            return
        }
        if ModelScope.conformsToObservableObject(type, index: index)
            || ModelScope.hasObservableAttribute(on: node)
            || ModelScope.hasModelSuffix(type.name)
        {
            declaredModelNames.insert(type.name)
            hasModelDeclaration = true
        }
    }
}
