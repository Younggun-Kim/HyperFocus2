# App

앱 진입점과 조립. 루트 `CLAUDE.md`의 기준대로, 코드를 읽어서는 알 수 없거나 어겨도 통과하는 규칙만 둔다.

## 조립

- `HyperFocusApp.init`에서 Store를 만들기 **전에** `DataModule.migrateLegacyStorage()`와 `FocusWidgetStore.shared.migrateLegacyValues()`, 그다음 `DataModule.bootstrap`을 호출한다. 순서와 위치를 옮기지 않는다. 이전이 늦으면 로그인 확인이 빈 키체인을 보고 새 익명 계정을 만들고, 원본 앱의 값보다 새로 쓴 값이 먼저 자리를 차지한다.
- 테스트 실행 중(유닛 테스트의 호스트, `-uiTesting` 인자로 띄운 앱)에는 Amplitude 구현을 넣지 않고 APNs에도 등록하지 않는다. 새 외부 연동도 같게 한다.
- 분석 도구의 계정 식별(`setUserID`)은 `RootFeature`만 한다.
- 세션 완료의 분석 이벤트는 `RootFeature`가 `ObserveFocusCompletionReportsUseCase`를 구독해 남긴다. Feature에서 보내지 않는다. 집중 화면에서 끝낸 것과 나중에 동기화한 것이 같은 길로 와야 빠지거나 두 번 남지 않는다.
- 로컬 우선 데이터의 동기화 시점은 `RootFeature`가 정한다. Feature가 직접 동기화하지 않는다.
- 메인 위를 덮는 집중 흐름(집중 화면 → 휴식 화면)은 `RootFeature.Focus` 하나로 띄운다. 덮개를 둘로 나누면 하나를 닫으며 다른 하나를 띄울 때 순서가 꼬인다.
- 하던 세션의 복원과 동기화는 응답을 기다리며 메인 진입을 막지 않는다.
- 설문은 `RootFeature`가 언제 찾을지만 정하고, 찾고·띄우고·답을 보내는 일은 Survey 모듈이 한다.
- 홈 화면 Quick Action은 `onOpenURL`로 오지 않는다. 딥링크는 `RootView`의 `onOpenURL`, Quick Action은 `SceneDelegate`가 받는다.
- 알림 권한은 앱을 켤 때 묻지 않는다. 묻는 시점은 Feature의 `SystemPromptClient`가 정한다.

## 설정과 비밀값

- xcconfig에 키를 추가하면 파일 끝 줄바꿈을 확인한다. 없으면 값이 에러 없이 빈 문자열이 된다.
- Amplitude 키 `AMPLITUDE_API_KEY_DEBUG`와 `AMPLITUDE_API_KEY_RELEASE`는 서로 다른 Amplitude 프로젝트여야 한다.

## 테스트

- `Tests`(Swift Testing)에는 App 수준 조립 검증만 둔다. `HyperFocusTests`는 모든 Feature에 의존해 선택적 테스트에서도 매번 다시 실행된다.
- `UITests`(XCTest)는 핵심 사용자 흐름만(앱 실행, 타이머 시작·종료). 앱을 띄울 때 `-uiTesting` 인자를 넘긴다.
