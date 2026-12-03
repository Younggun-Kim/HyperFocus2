# Data

Domain의 Repository 포트를 구현하는 모듈. 루트 `CLAUDE.md`의 기준대로, 코드를 읽어서는 알 수 없거나 어겨도 통과하는 규칙만 둔다.

## bootstrap 등록

- Repository를 추가하면 `Sources/DataModule.swift`의 `bootstrap()`에 **반드시 등록**한다.
- 빠뜨려도 컴파일은 통과하고 런타임에 실패한다. swift-dependencies는 `liveValue`를 런타임 조회로 찾는데, 정적 링크에서는 코드가 참조하지 않는 `liveValue`가 바이너리에서 빠지기 때문이다.

## 구조

- 저장 방식 타입(DTO, `APIEndpoint`, `@Model`, DataSource)은 `internal`로 둔다. `liveValue`에서 Entity로 변환해 반환하고 `public`으로 열지 않는다.
- DataSource는 구체 타입으로 두고 swift-dependencies로 주입하지 않는다.
- `APIService`는 `Sources/Network/DataNetwork.swift`에서 하나만 만든다. Repository마다 새로 만들지 않는다.
- Repository `liveValue`는 의존(서비스, 기기 저장소)을 인자로 받는 팩토리로 만들어 테스트가 가짜를 넣을 수 있게 한다.

## 로컬 우선 동기화

- 기기에 남긴 값이 기준이다. 바꾼 값은 기기에 쓰고 구독자에게 보낸 뒤 서버에 보낸다. 서버에 닿지 못해도 변경의 실패가 아니다. "보낼 변경 있음"으로 표시해 두고 다음 동기화에서 보낸다.
- 동기화는 보낼 변경이 있으면 먼저 보내고, 없으면 서버 값을 받는다. 다른 계정의 값이 남아 있으면 버린다.
- 서버 요청은 한 번에 하나씩 보낸다. 요청을 기다리는 동안 기기 값이 바뀌었으면 받은 서버 값을 버리고 다시 맞춘다.
- 쌓이는 변경은 보내지 못한 것만 기기에 남긴다. 보내면 지우고, 서버가 거절했거나 하루가 지난 것은 버린다.
- 기기에서 만든 것을 올릴 때는 기기에서 정한 id와 일어난 시각을 함께 보내, 다시 올려도 서버에서 겹치지 않게 한다.
- 예시: `Repository/Setting/SettingSynchronizer.swift`(값 하나), `Repository/FocusSession/FocusCompletionSynchronizer.swift`(쌓이는 변경).
- UserDefaults 저장 형식을 바꾸면 키의 버전(`.v1`)을 올리고, 읽지 못하는 값은 없는 것으로 본다.

## 에러

- `APIError`와 SwiftData 에러를 Domain 에러로 바꾸기 **전에** 원본을 `os.Logger`로 로깅한다. 통신 결과는 `domainResult(_:)`가 둘 다 처리한다.
- 취소는 로깅하지 않고 `DomainError.cancelled`로 올린다.

## SwiftData

- 저장소는 App Group 컨테이너(`$(APP_GROUP_ID)`)에 만든다. 앱 확장이 같은 스키마를 공유하게 하기 위해서다.

## 테스트

- Repository `liveValue`: DTO/`@Model` → Entity 변환과 에러 변환을 검증한다.
- 로컬 우선 Repository: 오프라인 변경이 남았다가 다음 동기화에서 보내지는지, 계정이 바뀌면 이전 값이 버려지는지, 다시 열어도 값이 남는지 검증한다.
