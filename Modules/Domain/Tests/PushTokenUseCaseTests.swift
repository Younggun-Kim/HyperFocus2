import Dependencies
import Domain
import Testing

struct PushTokenUseCaseTests {
    @Test func 받은_토큰을_그대로_등록한다() async {
        let registered = LockIsolated<[String]>([])

        let result = await withDependencies {
            $0.pushTokenRepository.registerPushToken = { token in
                registered.withValue { $0.append(token) }
                return .success(())
            }
        } operation: {
            await RegisterPushTokenUseCase.liveValue.execute("abc123")
        }

        #expect(registered.value == ["abc123"])
        #expect((try? result.get()) != nil)
    }

    @Test func 다시_등록하다_실패하면_그_에러를_돌려준다() async {
        let result = await withDependencies {
            $0.pushTokenRepository.syncPushToken = { .failure(.offline) }
        } operation: {
            await SyncPushTokenUseCase.liveValue.execute()
        }

        #expect(throws: DomainError.offline) { try result.get() }
    }
}
