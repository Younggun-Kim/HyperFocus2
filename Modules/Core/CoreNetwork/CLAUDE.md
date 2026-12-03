# CoreNetwork

통신 공통 코드(`APIService`, 인터셉터, 토큰 갱신)를 두는 모듈. 루트 `CLAUDE.md`의 기준대로, 코드를 읽어서는 알 수 없거나 어겨도 통과하는 규칙만 둔다.

## 경계

- 공개 API에 Alamofire 타입을 드러내지 않는다. 라이브러리를 교체할 때 이 모듈만 바뀌게 하기 위해서다.
- API별 `APIEndpoint`와 DTO는 여기 두지 않는다. Data의 `DataSource/Remote`에 둔다.
- `APIServiceProtocol`의 요구 사항은 `requestData` 하나로 두고, `request`는 extension으로 둔다. 가짜 구현도 실제와 같은 디코더와 봉투 규칙을 거치게 하기 위해서다.
- 응답은 직렬화기 없이 받는다(`request.response`). Alamofire의 async API(`serializingData` 등)는 실패한 요청을 인터셉터에 한 번 더 넘겨서, 세션 만료가 토큰 없음으로 덮인다.
- 로그에 헤더를 찍지 않는다. 본문은 `.debug`에 `privacy: .private`로만 찍는다.

## 에러

- `APIError`는 통신 사실만 담는다(상태 코드, 디코딩, 세션 만료). 사용자에게 보여 줄 문구를 갖지 않는다.
- 세션 만료는 호출 하나의 에러가 아니라 앱 전역 이벤트로 내보낸다(`TokenManager`의 `onSessionExpired`).

## 테스트

- 공개 API로 보내고 `Tests/Helpers`의 `MockURLProtocol`로 응답한다. 테스트는 통신 라이브러리 타입을 import하지 않는다. 구현을 바꿔도 테스트는 그대로 통과해야 한다.
- fixture에 실제 토큰을 넣지 않는다.
