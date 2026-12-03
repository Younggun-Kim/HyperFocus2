# App

앱 진입점과 조립. 공통 규칙은 루트 `CLAUDE.md`를 따른다.

## 조립

- `HyperFocusApp.init`에서 Store를 만들기 **전에** `DataModule.migrateLegacyStorage()`(원본 앱이 남긴 토큰과 보내지 못한 세션 완료를 옮긴다), 그다음 `DataModule.bootstrap(isInternalBuild:)`를 호출한다. `isInternalBuild`에는 `AppEnvironment.isInternal`을 넘긴다. 순서와 위치를 옮기지 않는다. 이전이 늦으면 로그인 확인이 빈 키체인을 보고 새 익명 계정을 만든다.
- 같은 자리에서 `prepareDependencies`로 `analyticsClient`에 Amplitude 구현을 넣고 환경 사용자 속성(`environment`, `is_internal`, `app_version`)을 보낸다. 출시 빌드라도 설정에서 버전을 일곱 번 눌러 내부 테스터로 표시한 기기는 `RootFeature.task`가 `FetchInternalTrafficUseCase`로 `is_internal`을 다시 맞춘다. 내부 트래픽이면 앱 리뷰도 묻지 않는다(`ClaimReviewPromptUseCase`). 무엇을 보낼지는 `AppEnvironment`가 정한다. 키가 비었거나 테스트 실행 중(유닛 테스트의 호스트, `-uiTesting` 인자로 띄운 앱)이면 넣지 않아 아무 데도 보내지 않는다. SDK 설정(세션 간격 90분, 자동 수집 범위)은 `AnalyticsClient+Amplitude.swift`에 있다.
- 세션 완료의 분석 이벤트(`complete_focus_session`, `end_focus_session`, `session_complete_*`)는 `RootFeature`가 `ObserveFocusCompletionReportsUseCase`를 `.task`에서 구독해 남긴다. 집중 화면에서 끝낸 것과 나중에 동기화한 것이 같은 길로 온다. 같은 세션을 만족도를 골라 다시 끝내도 한 번만 남긴다(`trackedCompletions`).
- 분석 도구의 계정은 `RootFeature`가 맞춘다. 프로필을 받으면 `setUserID`와 `account_type`을, 로그아웃과 세션 만료 때는 `setUserID(nil)`을 보낸다. 비우는 일이 끝난 뒤에 새 계정을 받는다(`.concatenate`).
- Feature는 `RootFeature`에서 조립하고, 화면 이동은 자식의 delegate 액션으로 처리한다.
- 메인 위를 덮는 집중 흐름(집중 화면 → 휴식 화면)은 `RootFeature.Focus` 하나로 띄운다. 덮개를 둘로 나누면 하나를 닫으며 다른 하나를 띄울 때 순서가 꼬인다. 집중 화면이 요청한 피드백 화면은 그 덮개 위에 시트로 띄운다.
- 설문은 `RootFeature`가 언제 찾을지만 정한다. 홈이 물을 것이 없다고 알리면(`readyForPrompt`) `SurveyFeature`에 `check`를 보내고, 집중 화면을 띄울 때는 `cancelCheck`를 보낸다. 찾고, 띄우고, 답을 보내는 일은 Survey 모듈이 한다. 시트는 `RootView`의 메인에 `surveyPrompt(store:)`로 붙인다.
- 세션 만료는 `RootFeature`가 `ObserveSessionExpiredUseCase`의 `AsyncStream`을 `.task`에서 구독해서 로그아웃과 같은 흐름(계정 비우기 → 타이머 탭 → 익명 로그인)으로 보낸다. 개별 Feature에서 처리하지 않는다.
- 로컬 우선 데이터의 동기화 시점은 `RootFeature`가 정한다. 지금은 기기 설정을 프로필을 받았을 때(로그인 직후, 계정이 바뀐 뒤)와 로그인된 채로 앱이 다시 활성화될 때 `SyncSettingUseCase`로 맞춘다. 결과는 기다리지 않는다. 서버에 보내지 못한 집중 세션 완료도 같은 시점에 `SyncFocusCompletionsUseCase`로 보낸다.
- 세션 도중 앱이 꺼졌을 때의 복원도 `RootFeature`가 한다. 앱을 켠 뒤 처음 프로필을 받았을 때 한 번 `FetchCurrentFocusSessionUseCase`로 찾고, 있으면 `RootFeature.Focus`로 띄운다. 응답을 기다리며 메인 진입을 막지 않는다.
- 위젯·Live Activity의 딥링크는 `RootView`의 `onOpenURL`이 받아 `urlOpened`로, 홈 화면 Quick Action은 `SceneDelegate`가 받아 `quickActionTapped`로 보낸다(Quick Action은 `onOpenURL`로 오지 않는다). 어디서 열었는지를 `app_launched`로 남기려고 액션을 나눴고, 그 뒤는 같은 길이다. 바로 시작해 달라는 주소(`FocusDeepLink.start`)나 Quick Action이면 타이머 탭으로 옮기고 홈에 `quickStartRequested`를 보낸다. 스플래시 도중이면 메인으로 넘어간 뒤에 보내고, 집중 흐름이 떠 있으면 보내지 않는다. 이때는 하던 세션의 복원을 하지 않는다.
- Quick Action 항목은 `Project.swift`의 `UIApplicationShortcutItems`에, URL scheme은 `CFBundleURLTypes`에 있다.
- 푸시 알림은 `AppDelegate`가 받는다. 앱을 켤 때 APNs에 등록하고, 받은 토큰을 16진수 문자열로 바꿔 `pushTokenReceived`로 보낸다. 서버는 이 토큰으로 APNs에 직접 보내므로 Firebase는 쓰지 않는다. `RootFeature`는 토큰을 `RegisterPushTokenUseCase`로 등록하고, 계정이 정해질 때마다 `SyncPushTokenUseCase`로 그 계정의 것으로 다시 등록한다. 알림 권한은 여기서 묻지 않는다(집중 세션을 끝낸 뒤 `SystemPromptClient`가 묻는다).
- 알림을 받거나 눌러 열면 `AppDelegate`가 알림의 종류(`PushNotification.type`)만 꺼내 `notificationReceived` / `notificationOpened`로 보내고, `RootFeature`가 분석 이벤트로 남긴다. 알림을 눌렀을 때 특정 화면으로 옮기지는 않는다. 테스트가 띄운 앱은 APNs에 등록하지 않는다.

## 설정과 비밀값

- 환경별 값은 `Configs/{Debug,Release}.xcconfig` → 빌드 설정 → Info.plist 순서로 흘려보낸다(예: `APP_DISPLAY_NAME`, `APP_GROUP_ID`, `API_BASE_URL`, `APP_ENVIRONMENT`). entitlements로 가는 값도 같다(`APS_ENVIRONMENT` → `aps-environment`). 번들 ID도 같다: 앱과 위젯은 `Module.appBundleId`에 `APP_BUNDLE_ID_SUFFIX`(Debug `.dev`, Release 빈 값)를 붙여 개발 빌드와 출시 앱을 따로 설치한다. 코드에 `#if DEBUG`로 하드코딩하지 않는다.
- xcconfig에 키를 추가하면 파일 끝 줄바꿈을 확인한다. 없으면 값이 에러 없이 빈 문자열이 된다.
- 비밀값은 커밋하지 않는다. gitignore된 `Configs/Secrets.xcconfig`에 두고 각 xcconfig가 `#include? "Secrets.xcconfig"`로 선택적으로 포함한다. 키 목록은 `Configs/Secrets.xcconfig.example`에 있다. Amplitude 키는 `AMPLITUDE_API_KEY_DEBUG` / `AMPLITUDE_API_KEY_RELEASE`로 나누고, 두 값은 서로 다른 Amplitude 프로젝트여야 한다. 키가 빈 채로 아카이브하면 `Check Secrets` 빌드 단계가 실패한다(`Project.swift`). (미적용) CI는 GitHub Secrets로 이 파일을 만든다.
- 버전(`MARKETING_VERSION`)과 빌드 번호(`CURRENT_PROJECT_VERSION`)는 매니페스트나 xcconfig에서 관리한다. Xcode UI에서 바꾸지 않는다(생성물이라 사라진다).

## 테스트

- `Tests`(Swift Testing): App 수준 조립 검증. `HyperFocusTests`는 모든 Feature에 의존해서 선택적 테스트에서도 매번 다시 실행된다.
- `UITests`(XCTest): 핵심 사용자 흐름만(앱 실행, 타이머 시작·종료). 앱을 띄울 때 `-uiTesting` 인자를 넘긴다.
