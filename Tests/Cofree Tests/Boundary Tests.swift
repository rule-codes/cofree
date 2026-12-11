import Cofree
import Functor_Base_Macro
import Testing

@FunctorBase
@Cofree
private indirect enum Count {
    case zero
    case successor(Count)
}

private func annotations(_ value: Count.Cofree<Int>) -> [Int] {
    switch value {
    case .cofree(let number, .zero): [number]
    case .cofree(let number, .successor(let child)): [number] + annotations(child)
    }
}

enum `Boundary Tests` {}

extension `Boundary Tests` {
    @Suite
    struct `Cofree boundaries` {
        fileprivate let two = Count.Cofree<Int>.cofree(
            2,
            .successor(.cofree(1, .successor(.cofree(0, .zero))))
        )

        @Test
        func `extract returns the outermost annotation`() {
            #expect(two.extract == 2)
            #expect(Count.Cofree<Int>.cofree(7, .zero).extract == 7)
        }

        @Test
        func `map transforms the annotation of every layer`() {
            #expect(annotations(two.map { $0 * 10 }) == [20, 10, 0])
        }

        @Test
        func `extending with extract changes nothing`() {
            #expect(annotations(two.extend { $0.extract }) == [2, 1, 0])
        }

        @Test
        func `duplicate annotates each layer with its own subtree`() {
            #expect(annotations(two.duplicate().map { $0.extract }) == [2, 1, 0])
        }
    }
}

extension `Boundary Tests` {
    @Suite
    struct `Cofree traversal` {
        fileprivate let two = Count.Cofree<Int>.cofree(
            2,
            .successor(.cofree(1, .successor(.cofree(0, .zero))))
        )

        @Test
        func `map keeps the shape`() {
            #expect(annotations(two.map { $0 }).count == annotations(two).count)
            guard case .cofree(_, .zero) = Count.Cofree<Int>.cofree(7, .zero).map({ $0 + 1 }) else {
                Issue.record("Expected the zero layer kept")
                return
            }
        }

        @Test
        func `extend annotates each layer with the transform of the subtree rooted there`() {
            #expect(annotations(two.extend { annotations($0).reduce(0, +) }) == [3, 1, 0])
            #expect(annotations(two.extend { annotations($0).count }) == [3, 2, 1])
        }

        @Test
        func `map, extend and duplicate traverse the whole structure at once`() {
            var mapped = 0
            _ = two.map { value -> Int in
                mapped += 1
                return value
            }
            #expect(mapped == 3)

            var extended = 0
            _ = two.extend { tree -> Int in
                extended += 1
                return tree.extract
            }
            #expect(extended == 3)

            #expect(annotations(two.duplicate().map { annotations($0).count }) == [3, 2, 1])
        }

        @Test
        func `Nothing is cached between two traversals`() {
            var calls = 0
            let transform = { (value: Int) -> Int in
                calls += 1
                return value
            }
            _ = two.map(transform)
            _ = two.map(transform)
            #expect(calls == 6)
        }
    }
}
