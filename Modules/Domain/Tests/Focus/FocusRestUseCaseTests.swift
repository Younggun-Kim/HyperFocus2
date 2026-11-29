import Dependencies
import Domain
import Testing

struct FocusRestUseCaseTests {
    private static let rest = FocusRest(id: "rest-1", targetDurationSeconds: 300, canExtend: true)
    private static let current = FocusRest(
        id: "rest-0",
        targetDurationSeconds: 600,
        actualDurationSeconds: 120,
        canExtend: false
    )

    @Test func 휴식은_5분으로_시작한다() async {
        let received = LockIsolated<(String, Int)?>(nil)

        let result = await withDependencies {
            $0.focusRestRepository.startRest = { id, seconds in
                received.setValue((id, seconds))
                return .success(Self.rest)
            }
        } operation: {
            await StartFocusRestUseCase.liveValue.execute("session-1")
        }

        #expect(result == .success(Self.rest))
        #expect(received.value?.0 == "session-1")
        #expect(received.value?.1 == 300)
    }

    @Test func 진행_중인_휴식에_막히면_그_휴식을_이어받는다() async {
        let result = await withDependencies {
            $0.focusRestRepository.startRest = { _, _ in .failure(.conflict) }
            $0.focusRestRepository.fetchCurrentRest = { .success(Self.current) }
        } operation: {
            await StartFocusRestUseCase.liveValue.execute("session-1")
        }

        #expect(result == .success(Self.current))
    }

    @Test func 진행_중인_휴식을_찾지_못하면_conflict를_돌려준다() async {
        let result = await withDependencies {
            $0.focusRestRepository.startRest = { _, _ in .failure(.conflict) }
            $0.focusRestRepository.fetchCurrentRest = { .failure(.notFound) }
        } operation: {
            await StartFocusRestUseCase.liveValue.execute("session-1")
        }

        #expect(result == .failure(.conflict))
    }

    @Test func 다른_실패는_진행_중인_휴식을_찾지_않고_그대로_돌려준다() async {
        // fetchCurrentRest를 넣지 않았다. 불리면 테스트가 실패한다.
        let result = await withDependencies {
            $0.focusRestRepository.startRest = { _, _ in .failure(.offline) }
        } operation: {
            await StartFocusRestUseCase.liveValue.execute("session-1")
        }

        #expect(result == .failure(.offline))
    }

    @Test func 건너뛰기와_끝내기와_연장은_휴식_ID를_저장소에_넘긴다() async throws {
        let calls = LockIsolated<[String]>([])
        let extended = FocusRestExtension(targetDurationSeconds: 600, canExtend: false)

        let result = try await withDependencies {
            $0.focusRestRepository.skipRest = { id in
                calls.withValue { $0.append("skip:\(id)") }
                return .success(())
            }
            $0.focusRestRepository.completeRest = { id, seconds in
                calls.withValue { $0.append("complete:\(id):\(seconds)") }
                return .success(())
            }
            $0.focusRestRepository.extendRest = { id in
                calls.withValue { $0.append("extend:\(id)") }
                return .success(extended)
            }
        } operation: {
            try await SkipFocusRestUseCase.liveValue.execute("rest-1").get()
            try await CompleteFocusRestUseCase.liveValue.execute("rest-1", 280).get()
            return try await ExtendFocusRestUseCase.liveValue.execute("rest-1").get()
        }

        #expect(calls.value == ["skip:rest-1", "complete:rest-1:280", "extend:rest-1"])
        #expect(result == extended)
    }
}
