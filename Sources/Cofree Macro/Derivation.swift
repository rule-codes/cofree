import Algebra_Shape_Syntax
public import SwiftSyntax
import SwiftSyntaxBuilder

public enum Derivation {}

extension Derivation {
    public static func expansion(of declaration: EnumDeclSyntax) -> [DeclSyntax] {
        do throws(Algebra.Shape.Failure) { try Algebra.Shape.Syntax.Recursion.validate(declaration) } catch {
            return [parsed("#error(\(String(reflecting: String(describing: error))))")]
        }
        let access = Algebra.Shape.Syntax.Recursion.access(of: declaration)

        return [
            parsed(
                """
                \(access)indirect enum Cofree<Value> {
                    case cofree(Value, Base<Cofree<Value>>)

                    \(access)var extract: Value {
                        switch self { case .cofree(let value, _): return value }
                    }
                    \(access)func map<Mapped>(_ transform: (Value) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(let value, let layer): return .cofree(transform(value), layer.map { $0.map(transform) })
                        }
                    }
                    \(access)func extend<Mapped>(_ transform: (Cofree<Value>) -> Mapped) -> Cofree<Mapped> {
                        switch self {
                        case .cofree(_, let layer): return .cofree(transform(self), layer.map { $0.extend(transform) })
                        }
                    }
                    \(access)func duplicate() -> Cofree<Cofree<Value>> { extend { $0 } }
                }
                """
            )
        ]
    }

    private static func parsed(_ source: String) -> DeclSyntax { DeclSyntax(stringLiteral: source) }
}
