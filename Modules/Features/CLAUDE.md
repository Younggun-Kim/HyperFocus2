# Features

화면 단위 TMA 모듈(Sources, Example, Tests). 루트 `CLAUDE.md`의 기준대로, 코드를 읽어서는 알 수 없거나 어겨도 통과하는 규칙만 둔다.

## 경계

- Reducer에는 화면 상태, 흐름, 화면 이동만 둔다. 비즈니스 규칙은 UseCase로 보낸다.
- 화면 이동은 부모 Reducer가 자식의 delegate 액션을 받아 처리한다. 다른 Feature의 화면이 필요하면 delegate로 부모에게 요청하고, 부모가 띄운 뒤 닫히면 액션으로 알려 준다.
- `SwiftData`를 import하지 않는다(의존 방향 표에 없는 시스템 프레임워크라 따로 적는다).
- 기기 기능(소리, 리뷰·알림 권한 물음, 위젯과 Live Activity 표시)은 데이터가 아니라서 Repository로 만들지 않는다. 쓰는 Feature의 `Sources/Clients`에 `internal` `@DependencyClient`로 두고 `liveValue`도 같은 파일에 둔다. 언제 부를지 정하는 규칙은 UseCase에 둔다. 예시: `FocusTimer/Sources/Clients`.
- 여러 Feature가 함께 쓰는 화면 계층 코드는 `BaseFeature`에 둔다. 특정 화면의 문구나 액션은 넣지 않는다.

## 분석 이벤트

- 이벤트는 그 Feature의 `Sources/Analytics`에 `AnalyticsEvent`의 extension으로 정의하고, 이름과 속성 키는 그 파일에만 적는다.
- 화면 상태를 바꾸지 않으므로 effect(`.run`)로 보낸다. UseCase 결과에 따라 갈리는 이벤트는 그 요청을 보낸 effect 안에서 보낸다.
- 실패 이유는 `BaseFeature`의 `DomainError.analyticsReason`으로 싣는다. Feature마다 따로 만들지 않는다.

## 에러 처리

- Domain 에러를 화면 상태(alert, 재시도, 빈 화면)로 바꾼다. **사용자 문구는 여기서 만든다.**
- 실패 알림은 `BaseFeature`의 `AlertState.failure(title:error:)`로 만든다.
- `DomainError.cancelled`는 사용자에게 알리지 않는다.
- `unauthorized`를 받아도 화면을 이동하지 않는다. 세션 만료는 App의 `RootFeature`가 처리한다.

## 새 Feature 만들기

1. 저장소 루트에서 `--path` 없이 `tuist scaffold Feature --name <이름>`을 실행한다.
2. `Project.swift`의 Features 구간에 `Target.feature(name:dependencies:)`를 **직접** 추가한다. 의존성을 리뷰하려고 일부러 수작업으로 둔다.
3. 앱에 붙이려면 `HyperFocus` 타깃의 `dependencies`에 추가하고 `RootFeature`에서 조립한다.

## Example 앱과 테스트

- mock은 `prepareDependencies`(Example)와 `TestStore`의 `withDependencies`(Tests)로 명시적으로 주입한다. Repository 포트에 mock을 넣어 UseCase는 실제 로직대로 돌게 한다.
- Reducer 테스트: `TestStore`로 액션, 상태, delegate 흐름을 검증한다.
