# Domain

Entity, Repository 포트, UseCase를 두는 모듈. 공통 규칙은 루트 `CLAUDE.md`를 따른다.

## 경계

- 내부 모듈에 의존하지 않는다. 쓸 수 있는 외부 의존성은 swift-dependencies(`Dependencies`, `DependenciesMacros`)뿐이다.
- `SwiftData`, `Alamofire`, `CoreNetwork`를 import하지 않는다. 보이면 경계가 샌 것이다.

## 타입 규칙

- Entity는 `public struct` + `Sendable, Equatable, Identifiable` + 직접 쓴 `public init`. 계정마다 하나뿐인 값(예: `AppSetting`)은 `Identifiable`을 빼도 된다. 저장 방식(SwiftData, API)에 의존하는 타입을 넣지 않는다.
- Repository 포트와 UseCase는 `@DependencyClient` struct로 만들고, 이름은 `XxxRepository` / `XxxUseCase`, 시그니처는 처음부터 `async`이고 `Result<_, DomainError>`를 돌려준다(던지지 않는다). `@DependencyClient`가 요구하는 기본값은 `{ .failure(.unknown) }`으로 둔다.
- UseCase 이름은 데이터 출처(캐시, 서버)가 아니라 Feature가 원하는 일로 짓는다(`Observe`, `Update`, `Sync`).
- Repository 메서드 이름은 하는 일의 종류에 따라 정한다. 대상 명사는 Repository 이름과 겹쳐도 붙인다. UseCase 이름에서 대상만 따라가면 메서드를 찾을 수 있게 하기 위해서다(`FetchClaimableSessionsUseCase` → `fetchClaimableSessions`).

  | 종류 | 형식 | 예 |
  | --- | --- | --- |
  | 한 번 읽기 | `fetch` + 대상 | `fetchProfile`, `fetchCurrentSession` |
  | 구독(`AsyncStream`) | `observe` + 대상 | `observeSetting` |
  | 상태를 바꾸는 일 | 도메인 동사 + 대상 | `startSession`, `claimSession`, `updateSetting`, `sendFeedback` |
  | 기기 안에서 바로 답하는 Bool | `has` / `is` + 대상 | `hasToken` |

  상태를 바꾸는 일에는 `create`, `post`처럼 통신 방식을 드러내는 동사를 쓰지 않는다.
- 모든 Repository 앞에는 UseCase를 둔다. 단순 위임이어도 만든다(Feature의 진입점을 UseCase로 통일).
- **UseCase 선언과 `liveValue`는 같은 파일에 둔다.** Feature가 선언을 참조할 때 구현도 함께 링크되게 하기 위해서다. Repository의 `liveValue`는 여기 두지 않는다(Data에 둔다).
- 비즈니스 규칙과 여러 Repository 조합은 UseCase `liveValue`에 둔다. 여러 Feature가 함께 쓰는 순수 계산은 Entity extension이나 순수 함수로 둔다.

## 에러

- Repository와 UseCase의 실패는 `DomainError`뿐이다(`offline`, `unauthorized`, `notFound`, `invalid`, `unknown` 등).
- 서버에 닿지 못한 실패(`offline`, `serverUnavailable`, `signedOut`)는 `isServerUnreachable`로 묶는다. 서버가 받고 거절한 것과 달리, 기기에서 대신 처리할 수 있다(예: `StartFocusSessionUseCase`가 기기에서 세션을 만들어 타이머를 돌리고, 끝낼 때 서버에 올린다).
- `cancelled`는 실패가 아니라 흐름이다. Feature는 알리지 않는다.
- 서버가 거절한 상태 코드(`unauthorized`·`invalid`의 `statusCode`, `unexpectedStatus`)와 응답을 읽지 못한 것(`malformedResponse`)은 분석 이벤트의 `reason`을 원본 앱과 같은 값(`http_<코드>`, `decoding`)으로 남기려고 싣는다. 화면 동작을 이 값으로 가르지 않는다.
- 비즈니스 규칙 위반(예: `FocusSessionError.alreadyRunning`)을 `Result`에 싣는 방법은 첫 사례가 생길 때 정한다.
- 에러 타입은 `Sendable, Equatable`로 만들어 `TestStore`에서 비교할 수 있게 한다. 사용자 문구는 넣지 않는다.
- `Result` 대신 `AsyncStream`을 돌려주는 예외는 두 가지다. 이름은 `ObserveXxxUseCase`로 짓는다.
  - 앱 전역 이벤트: 세션 만료(`ObserveSessionExpiredUseCase`), 세션 완료에 생긴 일(`ObserveFocusCompletionReportsUseCase`). 일어날 때마다 보낸다.
    세션 완료는 집중 화면에서도, 동기화에서도 보내진다. 서버가 완료로 인정했는지, 왜 보내지 못했는지처럼 화면이 받는 결과에 없는 것은 `FocusCompletionReport`로 알린다.
  - 구독하는 값: 기기 설정(`ObserveSettingUseCase`). 지금 값을 먼저 보내고, 바뀔 때마다 다시 보낸다. 기기에 남긴 값을 보내므로 실패가 없다. 서버와 맞추는 일은 `Result`를 돌려주는 별도 UseCase(`SyncXxxUseCase`)가 한다.

## 테스트

- UseCase: Repository mock을 주입해 비즈니스 규칙을 검증한다.
