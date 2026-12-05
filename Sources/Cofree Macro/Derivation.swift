public import SwiftSyntax
import SwiftSyntaxBuilder
import Algebra_Shape_Macro_Support

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { return try derive(declaration) } catch {
            return [
                DeclSyntax(
                    stringLiteral: "#error(\(String(reflecting: String(describing: error))))"
                )
            ]
        }
    }

    private static func derive(_ declaration: EnumDeclSyntax) throws(Algebra.Shape.Failure) -> [DeclSyntax] {
        // WHY: Algebra Shape Macro Support throws untyped; it throws only Algebra.Shape.Failure.
        do {
            let variable = Algebra.Shape.Variable("Recursion")
            let layer = try Algebra.Shape.Syntax.Recursion.polynomial(of: declaration, variable: variable)
            let carrier = try Algebra.Shape.Recursion.cofree(
                layer: layer.expression,
                variable: variable,
                observing: .atom(.init("Value"))
            )

            let representation = Algebra.Shape.Syntax.Interpretation(
                atoms: [.init("Value"): TypeSyntax(stringLiteral: "Value")],
                representations: [layer.expression: TypeSyntax(stringLiteral: "Base<Cofree<Value>>")]
            )
            let access = Algebra.Shape.Syntax.Recursion.access(of: declaration)

            return [
                """
                \(raw: access)indirect enum Cofree<Value> {
                    case cofree\(try representation.type(carrier.body))

                    \(raw: access)var extract: Value {
                        switch self { case .cofree(let value, _): return value }
                    }
                    \(raw: access)func map<Mapped>(_ transform: (Value) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(let value, let layer): return .cofree(transform(value), layer.map { $0.map(transform) })
                        }
                    }
                    /// Finite eager extension; this does not promise productive infinite corecursion.
                    \(raw: access)func extend<Mapped>(_ transform: (Cofree<Value>) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(_, let layer): return .cofree(transform(self), layer.map { $0.extend(transform) })
                        }
                    }
                    \(raw: access)func duplicate() -> Cofree<Cofree<Value>> { extend { $0 } }
                }
                """
            ]
        } catch {
            throw (error as? Algebra.Shape.Failure) ?? Algebra.Shape.Failure(String(describing: error))
        }
    }
}
