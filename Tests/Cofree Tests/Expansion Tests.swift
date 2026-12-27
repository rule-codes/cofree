import Cofree_Macro
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import Testing

private func declaration(_ source: String) -> DeclSyntax {
    let file = Parser.parse(source: source)
    guard let item = file.statements.first, let declaration = item.item.as(DeclSyntax.self) else {
        preconditionFailure("The source holds no declaration")
    }
    return declaration
}

private func expansion(_ source: String) -> String {
    guard let enumeration = declaration(source).as(EnumDeclSyntax.self) else {
        preconditionFailure("The source holds no enum")
    }
    return Derivation.expansion(of: enumeration).map(\.description).joined()
}

enum `Expansion Tests` {}

extension `Expansion Tests` {
    @Suite
    struct `Cofree expansion` {
        @Test
        func `The expansion refers to Base without checking that it exists`() {
            let text = expansion("indirect enum Bare { case leaf; case node(Bare) }")
            #expect(text.contains("Base<Cofree<Value>>"))
            #expect(!text.contains("#error"))
        }

        @Test(arguments: ["public", "package"])
        func `The generated Cofree and its members get the enum's access level`(access: String) {
            let text = expansion("\(access) indirect enum Count { case zero; case successor(Count) }")
            #expect(text.contains("\(access) indirect enum Cofree<Value>"))
            #expect(text.contains("\(access) var extract"))
            #expect(text.contains("\(access) func map"))
            #expect(text.contains("\(access) func extend"))
            #expect(text.contains("\(access) func duplicate"))
        }

        @Test(arguments: ["", "private", "fileprivate", "internal"])
        func `An enum below package access gives its Cofree no access keyword of its own`(access: String) {
            let text = expansion("\(access) indirect enum Count { case zero; case successor(Count) }")
            #expect(text.hasPrefix("indirect enum Cofree<Value>"))
            for keyword in ["public ", "package ", "private ", "fileprivate ", "internal "] {
                #expect(!text.contains(keyword))
            }
        }

        @Test(arguments: ["struct Count {}", "class Count {}", "actor Count {}", "extension Int {}"])
        func `Attaching Cofree to anything other than an enum is a macro error`(source: String) throws {
            let attribute = AttributeSyntax(attributeName: IdentifierTypeSyntax(name: .identifier("Cofree")))
            guard let group = declaration(source).asProtocol((any DeclGroupSyntax).self) else {
                Issue.record("The source holds no declaration group")
                return
            }
            #expect(throws: (any Swift.Error).self) {
                try Macro.expansion(
                    of: attribute,
                    providingMembersOf: group,
                    conformingTo: [],
                    in: BasicMacroExpansionContext()
                )
            }
        }

        @Test
        func `The expansion is the annotated carrier with extract, map, extend and duplicate`() {
            let expected = """
                public indirect enum Cofree<Value> {
                    case cofree(Value, Base<Cofree<Value>>)

                    public var extract: Value {
                        switch self { case .cofree(let value, _): return value }
                    }
                    public func map<Mapped>(_ transform: (Value) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(let value, let layer): return .cofree(transform(value), layer.map { $0.map(transform) })
                        }
                    }
                    public func extend<Mapped>(_ transform: (Cofree<Value>) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(_, let layer): return .cofree(transform(self), layer.map { $0.extend(transform) })
                        }
                    }
                    public func duplicate() -> Cofree<Cofree<Value>> { extend { $0 } }
                }
                """
            #expect(expansion("public indirect enum Count { case zero; case successor(Count) }") == expected)
        }

        @Test
        func `An enum whose cases are not polynomial expands to an error that carries the failure`() {
            let text = expansion("indirect enum Loop { case leaf; case node((Loop) -> Int) }")
            #expect(text.hasPrefix("#error(\""))
            #expect(text.count > "#error(\"\")".count)
            #expect(!text.contains("enum Cofree"))
        }
    }
}
