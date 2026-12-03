# Domain

Entity, Repository 포트, UseCase를 두는 모듈. 루트 `CLAUDE.md`의 기준대로, 코드를 읽어서는 알 수 없거나 어겨도 통과하는 규칙만 둔다.

## 경계

- `SwiftData`, `Alamofire`, `CoreNetwork`를 import하지 않는다. 보이면 경계가 샌 것이다.
- Entity에 저장 방식(SwiftData, API)에 의존하는 타입을 넣지 않는다.
- 에러 타입에 사용자 문구를 넣지 않는다.

## UseCase와 Repository

- 모든 Repository 앞에는 UseCase를 둔다. 단순 위임이어도 만든다.
- **UseCase 선언과 `liveValue`는 같은 파일에 둔다.** Feature가 선언을 참조할 때 구현도 함께 링크되게 하기 위해서다. Repository의 `liveValue`는 Data에 둔다.
- 비즈니스 규칙과 여러 Repository 조합은 UseCase `liveValue`에, 여러 Feature가 함께 쓰는 순수 계산은 Entity extension이나 순수 함수로 둔다.
- UseCase 이름은 데이터 출처(캐시, 서버)가 아니라 Feature가 원하는 일로 짓는다(`Observe`, `Update`, `Sync`).
- Repository 메서드는 `fetch`(한 번 읽기) / `observe`(구독) / 도메인 동사(상태 변경) / `has`·`is`(기기 안에서 바로 답하는 Bool) 뒤에 대상 명사를 붙인다. 대상 명사는 Repository 이름과 겹쳐도 붙여서, UseCase 이름에서 대상만 따라가면 메서드를 찾을 수 있게 한다. 상태 변경에 `create`, `post`처럼 통신 방식을 드러내는 동사를 쓰지 않는다.

## 에러와 반환

- 서버에 닿지 못한 실패(`isServerUnreachable`)는 서버가 거절한 것과 달리 기기에서 대신 처리할 수 있다. UseCase에서 둘을 구분한다.
- `cancelled`는 실패가 아니라 흐름이다.
- 에러에 실린 상태 코드(`statusCode`, `unexpectedStatus`)와 `malformedResponse`는 분석 이벤트의 `reason`을 원본 앱과 같은 값으로 남기기 위한 것이다. 화면 동작을 이 값으로 가르지 않는다.
- 비즈니스 규칙 위반을 `Result`에 싣는 방법은 아직 정하지 않았다. 첫 사례가 생기면 임의로 만들지 말고 먼저 정해서 이 문서에 적는다.
- `Result` 대신 `AsyncStream`을 돌려주는 경우는 두 가지뿐이고, 이름은 `ObserveXxxUseCase`로 짓는다.
  - 앱 전역 이벤트: 일어날 때마다 보낸다(세션 만료, 세션 완료에 생긴 일).
  - 구독하는 값: 지금 값을 먼저 보내고 바뀔 때마다 다시 보낸다. 기기에 남긴 값을 보내므로 실패가 없고, 서버와 맞추는 일은 `Result`를 돌려주는 `SyncXxxUseCase`가 한다.

## 테스트

- UseCase: Repository mock을 주입해 비즈니스 규칙을 검증한다.
