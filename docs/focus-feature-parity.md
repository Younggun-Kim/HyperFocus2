# Focus 기능 비교: 원본 vs 리팩터링

원본 앱의 Focus 기능을 하나씩 나열하고, 이 저장소에 구현됐는지 확인한 문서다.

| | 저장소 | 기준 커밋 | 살펴본 범위 |
| --- | --- | --- | --- |
| 원본 | `../HyperFocus` | `37563e6` (2026-11-30) | `Features/FocusFeature`, `FocusUseCase`, `AppFeature`·`MainFeature`의 Focus 연결부 |
| 리팩터링 | 이 저장소 | `feat/focus-widget-live-activity` (2026-11-30) | `Modules/Features/FocusTimer`, `Modules/Features/Survey`, Domain·Data의 Focus·Survey 코드, `App/Sources`, `Widget`, `Modules/Core/WidgetShared` |

혼자 하는 집중 세션만 다룬다. BodyDoubling, 온보딩, 기록 탭, 설정은 범위 밖이다.
코드를 읽어 대조했다. 실행해 확인한 것은 해당 메모에 적었다.

## 요약

**50개 중 48개 구현, 1개 부분 구현, 1개 제외.**

| 영역 | 전체 | ✅ 구현 | 🟡 부분 | ❌ 미구현 | ➖ 제외 |
| --- | :-: | :-: | :-: | :-: | :-: |
| 1. 집중 홈 | 14 | 14 | 0 | 0 | 0 |
| 2. 집중 화면 (타이머) | 13 | 12 | 0 | 0 | 1 |
| 3. 세션 끝내기 | 12 | 12 | 0 | 0 | 0 |
| 4. 휴식 | 4 | 4 | 0 | 0 | 0 |
| 5. 앱·시스템 연동 | 7 | 6 | 1 | 0 | 0 |
| **합계** | **50** | **48** | **1** | **0** | **1** |

제외는 원본에 있지만 리팩터링에서는 만들지 않기로 한 항목이다.

> 앱 안의 흐름과, 앱 밖과 이어지는 위젯 · Live Activity · 빠른 시작까지 끝났다.
> 계측(5-2)도 화면이 있는 이벤트는 모두 보낸다. 온보딩, 바디더블링의 이벤트는 그 기능이 생길 때 넣는다.

---

## 1. 집중 홈

| # | 기능 | 상태 | 리팩터링 위치 · 메모 |
| --- | --- | :-: | --- |
| 1-1 | 지난 기록에서 뽑은 목표 추천 칩 | ✅ | `FetchFocusSuggestionsUseCase`, `GoalSuggestionChips` |
| 1-2 | 시간 추천 칩. 받지 못하면 기본 시간(5·15·25·60분) | ✅ | `FocusDuration.defaults` |
| 1-3 | 첫 시간을 미리 골라 둠 | ✅ | `FocusHomeFeature.applySuggestions` |
| 1-4 | 고른 시간을 크게 보여 주는 미리보기 | ✅ | `SessionPreview` |
| 1-5 | 목표 입력 (최대 60자) | ✅ | 넘는 입력은 받지 않고 알린다. `FocusHomeFeature.changeGoal` |
| 1-6 | return 키로 키보드 닫기 | ✅ | `FocusHomeView.goalBinding` |
| 1-7 | 추천 칩을 고르면 목표와 그때 쓴 시간이 함께 선택됨 | ✅ | `selectGoalSuggestion` |
| 1-8 | 추천을 받는 동안 칩 자리 표시 | ✅ | `ChipRow` (`redacted`) |
| 1-9 | 세션 시작 후 집중 화면으로 이동 | ✅ | `delegate(.sessionStarted)` → `RootFeature`가 `fullScreenCover`로 띄움 |
| 1-10 | 끝을 보고하지 못한 세션을 정리하고 시작 | ✅ | `StartFocusSessionUseCase`. 아래 참고 |
| 1-11 | 서버에 닿지 못해도 세션 시작 (기기에서 만든 세션), 끝내면 서버에 올림 | ✅ | `StartFocusSessionUseCase`, `FocusSession.isLocal`, `FocusCompletionSynchronizer`. 아래 참고 |
| 1-12 | 지난 세션 되찾기 시트 (저장 / 되찾지 않기, 같은 세션은 다시 묻지 않음) | ✅ | `ClaimPastSessionSheet`, `handledClaimIDs` |
| 1-13 | PMF 설문 시트와 후속 질문 시트 | ✅ | `Survey` 모듈(`SurveyFeature`, `PmfSurveyFeature`). 아래 참고 |
| 1-14 | 시작 버튼 햅틱 (설정의 햅틱 옵션 반영) | ✅ | `FocusHomeView`의 `sensoryFeedback`, `startHapticAccessory`, `ObserveSettingUseCase`. 설정에서 껐으면 진동하지 않는다 |

**1-10 메모.** 원본은 시작할 때마다 진행 중인 세션을 먼저 조회해 정리했고, 그래도 409가 오면 서버에 있는 세션을 그대로 이어받았다.
리팩터링은 409가 왔을 때만 남은 세션을 정리하고 한 번 더 시작한다(`StartFocusSessionUseCase`).
서버가 정리를 거절했거나 정리하고도 다시 409가 오면 서버에 있는 세션을 이어받는다. 홈에서 고른 목표와 시간이 아니라 그 세션의 것으로 집중 화면이 뜬다.
원본과 다른 점:

- 이어받을 때 서버에 다시 시작을 알린다. 남은 세션이 멈춘 채였을 수 있다.
- 정리하다 서버에 닿지 못하면 이어받지 않고 기기에서 세션을 만든다(1-11).

**1-11 메모.** 시작 요청이 서버에 닿지 못하면(네트워크 오류, 서버 장애, 기기에 계정 없음) 기기에서 세션을 만들어 타이머를 돌린다.
이 세션은 도는 동안 서버에 없으므로 일시 정지 · 진행 기록 · 포기 · 마일스톤 · 휴식 시작을 서버에 알리지 않는다(`FocusSessionRepository`의 live 구현이 막는다).
끝내면 서버에 세션을 만들고(`clientSessionId`, `startedAt`) 완료를 보낸다. 닿지 못하면 기기에 남겼다가 다음 동기화(5-6)에서 올린다(원본 `0c386ac`).
`clientSessionId`는 기기 세션 id의 UUID이고, 서버는 같은 값을 다시 받으면 있던 세션을 돌려준다. 그래서 여러 번 시도해도 세션은 하나만 생긴다.
원본과 다른 점:

- 끝낼 때 바로 올려 본다. 그사이 연결이 돌아왔으면 그 자리에서 기록에 남고 기록 탭으로 간다. 원본은 항상 기기에 남기고 다음 동기화를 기다린다.
- 만족도와 그때 쓴 배경음도 함께 올린다.
- 진행 중인 다른 세션 때문에 서버가 만들기를 막으면(409) 버리지 않고 다음 동기화에서 다시 올린다.
- 포기한 기기 세션은 올리지 않는다. 원본도 같다.
- 원본은 기기 세션을 끝낸 뒤 휴식으로 가지 못한다. 리팩터링은 쉴 수 있다. 휴식은 타이머만 돌고 서버에 남기지 않으며 연장은 할 수 없다.

**1-13 메모.** 원본은 홈이 설문을 직접 띄웠다. 리팩터링은 홈이 되찾을지 물을 세션이 없을 때 `delegate(.readyForPrompt)`만 보내고,
`RootFeature`가 `SurveyFeature`에 넘긴다. 띄울 설문을 찾고, 시트를 띄우고, 답을 보내는 일은 `Survey` 모듈 안에서 끝난다.
보낸 답의 출처(보기를 눌렀는지, 직접 썼는지)를 남기는 계측은 5-2에 묶여 있어 넣지 않았다.
되찾을 세션 조회가 실패해도 원본처럼 `readyForPrompt`를 보내 설문을 찾는다.

## 2. 집중 화면 (타이머)

| # | 기능 | 상태 | 리팩터링 위치 · 메모 |
| --- | --- | :-: | --- |
| 2-1 | 화면에 들어오면 타이머 자동 시작 | ✅ | `FocusSessionDetailFeature` `.task` |
| 2-2 | 타이머 화면에 도착했다는 기록 (진행 0초 전송) | ✅ | `recordProgress` |
| 2-3 | 일시 정지 / 다시 시작 (서버에 알림) | ✅ | `PauseFocusSessionUseCase`, `ResumeFocusSessionUseCase` |
| 2-4 | 원형 타이머와 남은 시간 표시 | ✅ | `TimerRing` |
| 2-5 | 앱이 뒤에 있다 돌아오면 남은 시간 보정 | ✅ | 종료 시각(`endDate`)에서 매번 계산한다 |
| 2-6 | 앱이 뒤로 갈 때 집중한 시간 전송 | ✅ | `sceneBackgrounded` |
| 2-7 | 타이머가 끝나면 완료 시트 | ✅ | `syncTimer` |
| 2-8 | 배경음 재생, 켜고 끄기 (설정의 소리 옵션 반영) | ✅ | `AudioPlayerClient`, `syncBackgroundSound`, `ObserveSettingUseCase`. 설정에서 껐으면 토스트로 알린다 |
| 2-9 | 소리 선택 시트 (배경음 · 알람, 고른 값 기억) | ✅ | `SoundPickerSheet`, `FetchFocusSoundsUseCase`, `SelectFocusSoundUseCase` |
| 2-10 | 타이머가 끝나면 알람 소리 (설정의 알람 옵션 반영) | ✅ | `ringAlarm` |
| 2-11 | 마일스톤 응원 문구 (1·3·5·15·25·40·60분) | ✅ | `FetchFocusMilestoneUseCase`, `MilestoneBanner` |
| 2-12 | 디버그용 타이머 배속 | ➖ | 만들지 않기로 했다 (2026-11-29) |
| 2-13 | 세션에서 쓴 배경음을 서버에 보고 (시작 · 완료 · 포기 요청의 `ambientSound`) | ✅ | `FocusSoundRepository.recordUsedBackground` · `fetchLastUsedBackgroundID`, 세 UseCase. 아래 참고 |

**2-13 메모.** 집중 화면이 쓸 배경음을 정할 때(`FetchFocusSoundsUseCase`)와 사용자가 배경음을 고를 때(`SelectFocusSoundUseCase`) 그 id를 기기에 남긴다.
고른 소리와는 따로 남는다. 고르지 않고 목록의 첫 소리를 쓴 것까지 고른 소리로 남기면 서버가 첫 소리를 바꿔도 따라가지 못하기 때문이다.
시작 · 완료 · 포기 UseCase가 이 값을 읽어 요청에 싣는다. 설치하고 처음 시작할 때는 값이 없어 비어 가고, 그 세션의 완료 · 포기 요청이 채운다.
원본과 다른 점:

- 소리 선택 시트에서 "배경음 없음"을 골라도 남긴 값을 지우지 않는다. 원본은 지워서 그 세션의 완료 · 포기와 다음 시작이 비어 갔다.
- 시작이 409로 막혀 남은 세션을 정리할 때는 배경음을 비워 보낸다. 그 세션이 무엇을 썼는지 알 수 없다.
- 서버에 닿지 못해 기기에 남긴 완료에도 그때의 배경음이 함께 남는다.

## 3. 세션 끝내기

| # | 기능 | 상태 | 리팩터링 위치 · 메모 |
| --- | --- | :-: | --- |
| 3-1 | 완료 버튼 → 끝낼지 묻는 알림 (3분 기준으로 문구가 다름) | ✅ | `AlertState+WrapUp` |
| 3-2 | 완료 시트에서 만족도 선택 (Hyperfocus / Good / Distracted) | ✅ | `SessionCompletedSheet` |
| 3-3 | Finish Session → 완료와 만족도를 서버에 기록 | ✅ | `CompleteFocusSessionUseCase` |
| 3-4 | 서버에 닿지 못하면 기기에 남기고 나중에 전송 | ✅ | `FocusCompletionSynchronizer`, `PendingCompletionStore` |
| 3-5 | 그만두는 이유 시트 → 세션 포기 | ✅ | `AbandonReasonSheet`, `AbandonFocusSessionUseCase` |
| 3-6 | 포기한 뒤 홈에서 이유에 맞는 토스트 | ✅ | `delegate(.abandoned(reason))` → `FocusHomeFeature.sessionEnded`. 원본처럼 고른 이유의 문구를 그대로 띄운다 |
| 3-7 | 공유 카드 (`ShareLink`) | ✅ | `FocusShareCard`, `ShareCardContent` |
| 3-8 | 완료 시트의 "5분 휴식" 버튼 | ✅ | `restTapped` → `delegate(.restRequested)` |
| 3-9 | 완료 시트에서 피드백 보내기 | ✅ | `delegate(.feedbackRequested)` → `RootFeature`가 Setting의 피드백 화면을 띄우고 `feedbackEnded`로 알린다 |
| 3-10 | 완주 후 앱 리뷰 요청 | ✅ | `ClaimReviewPromptUseCase`, `SystemPromptClient` |
| 3-11 | 완주 후 알림 권한 요청 | ✅ | `SystemPromptClient`. 리뷰를 묻지 않은 때에만 묻는다 |
| 3-12 | 타이머가 끝나면 바로 서버에 완주 보고 (완료 시트를 누르지 않아도) | ✅ | `FocusSessionDetailFeature.showTimeUp`. 아래 참고 |

**3-12 메모.** 원본 `e2acbf1`(2026-11-30 머지)에서 들어왔다. 완료 시트를 보고 그대로 떠나면 완주가 서버에 남지 않던 문제를 고친 것이다.
리팩터링은 시간이 다 돼 완료 시트를 띄울 때 `CompleteFocusSessionUseCase`를 한 번 부른다. 집중한 시간이 0초면 부르지 않는다.
원본과 다른 점:

- 서버에 닿지 못한 보고도 기기에 남는다. 원본은 시트를 눌러야 기기에 남겼다(별도 작업으로 미뤄 둠).
- 보고가 서버 기록에 남았으면 시트에서는 만족도를 골랐을 때만 다시 보낸다. 완료와 만족도를 함께 보내기 때문이다. 이때 서버에 닿지 못해도 기록된 것으로 끝낸다.
- 완주한 세션에 포기를 받지 않는 처리는 따로 넣지 않았다. 시간이 다 되면 완료 버튼이 묻지 않고 완료 시트를 띄우므로 포기로 가는 길이 없다.

끝난 뒤 이동은 원본과 같다. 서버에 기록되면 기록 탭으로, 기기에만 남으면 홈에 머물며 안내 토스트를 띄운다(`RootFeature`).

## 4. 휴식

| # | 기능 | 상태 | 리팩터링 위치 · 메모 |
| --- | --- | :-: | --- |
| 4-1 | 휴식 타이머 (5분, 시작 · 일시 정지) | ✅ | `FocusRestFeature`, `StartFocusRestUseCase`. 서버에 닿지 못해도 타이머는 돈다 |
| 4-2 | 휴식 건너뛰기 | ✅ | `SkipFocusRestUseCase` |
| 4-3 | 휴식 연장 (남은 횟수 제한) | ✅ | `ExtendFocusRestUseCase`. 더 연장할 수 있는지는 서버가 정한다(`canExtend`) |
| 4-4 | 휴식이 끝나면 다음 작업으로 가거나 같은 목표로 바로 다시 시작 | ✅ | `delegate(.nextTask / .resumeFlow)` → `FocusHomeFeature.restEnded` |

## 5. 앱·시스템 연동

| # | 기능 | 상태 | 리팩터링 위치 · 메모 |
| --- | --- | :-: | --- |
| 5-1 | 앱을 켰을 때 진행 중인 세션이 있으면 집중 화면으로 복원 | ✅ | `FetchCurrentFocusSessionUseCase`, `RootFeature.restoreFocusSession`. 아래 참고 |
| 5-2 | 계측 이벤트 (시작 · 일시 정지 · 완료 · 포기 · 공유 등 Amplitude) | ✅ | `Analytics` 모듈(`AnalyticsClient`, `AnalyticsEvent`), `App/Sources/AnalyticsClient+Amplitude.swift`, `AppEnvironment`. 아래 참고 |
| 5-3 | Live Activity (남은 시간, 일시 정지 상태) | ✅ | `FocusWidgetClient`, `Widget/Sources/FocusLiveActivity.swift`, `FocusActivityAttributes`. 아래 참고 |
| 5-4 | 홈 화면 위젯 상태 갱신 (카운트다운, 완료, 마지막 세션 값) | ✅ | `HyperFocusWidget` 타깃(`Widget/`), `FocusWidgetState`, `FocusWidgetStore`. 아래 참고 |
| 5-5 | 위젯 딥링크로 빠른 시작 (`hyperfocus://focus/start`) | ✅ | `FocusDeepLink`, `RootFeature`의 `urlOpened`, `FocusHomeFeature`의 `quickStartRequested`. 아래 참고 |
| 5-6 | 기기에 남은 완료를 계정 준비 · 앱 활성화 때 전송 | ✅ | `RootFeature.syncFocusCompletions` |
| 5-7 | 홈 화면 Quick Action "Start Focus"로 빠른 시작 | ✅ | `App/Sources/AppDelegate.swift`(`SceneDelegate`), `Project.swift`의 `UIApplicationShortcutItems`. 5-5와 같은 시작 경로를 쓴다 |

**5-1 메모.** 원본은 로그인 전에 세션을 찾고, 있으면 스플래시에서 곧바로 집중 화면으로 갔다.
리팩터링은 앱을 켠 뒤 처음 프로필을 받았을 때 한 번 찾는다. 응답을 기다리느라 메인 진입을 늦추지 않으므로, 느리면 홈이 먼저 보이고 집중 화면이 그 위에 뜬다.
기기에 남은 완료를 먼저 보내고 찾는다. 보내지 못한 완료가 남으면 끝낸 세션이 다시 열릴 수 있어 복원하지 않는다.
복원한 세션은 타이머를 돌리며 서버에 다시 시작을 알린다(`FocusSessionDetailFeature.State.isRestored`). 원본은 집중 화면에 들어올 때마다 알렸다.

**5-2 메모.** 원본의 이벤트 55종 가운데 43종을 보낸다.

| 보내는 곳 | 이벤트 |
| --- | --- |
| 집중 홈 | `view_home`, `suggestion_times_fallback`, `click_start_focus`, `start_focus_blocked`, `start_focus_failed`, `start_focus_session`, `select_focus_time`, `input_focus_goal`, `claim_past_session` |
| 집중 화면 | `session_pause`, `session_resume`, `session_backgrounded`, `view_stop_alert`, `view_session_completed_sheet`, `click_session_discard`, `end_focus_session`(그만뒀을 때), `view_motivation_toast`, `click_session_feedback`, `share_focus_card`, `change_app_setting`(배경음), `request_app_review`, `grant_permission` |
| 휴식 | `start_rest_timer`, `end_rest_timer` |
| 기록 | `view_log_dashboard`, `click_log_empty_start` |
| 설정 · 피드백 | `view_setting`, `change_app_setting`, `click_login_start`, `convert_account`, `click_logout`, `click_delete_account`, `view_feedback_sheet`, `click_feedback_send` |
| 설문 | `submit_pmf_survey` |
| App (`RootFeature`) | `view_tab`, `app_launch_blocked`, `app_launched`, `notification_received`, `notification_opened`, `complete_focus_session`, `end_focus_session`(완료), `session_complete_deferred`, `session_complete_synced`, `session_complete_dropped` |

이벤트에 실을 값이 Domain이나 Data 안에만 있던 것은 포트가 그 값을 내주게 바꿨다.

| 이벤트 | 바꾼 것 |
| --- | --- |
| `view_home`, `suggestion_times_fallback` | `FocusSuggestions`가 기록 보유 여부(`history`)와 시간 추천을 받지 못한 이유(`durationFailure`)를 함께 준다 |
| 세션 완료 5종 | Data가 완료마다 생긴 일을 `FocusCompletionReport`로 알리고, `RootFeature`가 `ObserveFocusCompletionReportsUseCase`로 받는다. 완료 응답의 `status`를 읽어 서버가 완료로 인정했는지 안다 |
| `view_log_dashboard` | `SessionLogDashboard`가 오늘 집중한 초, 오늘 세션 수, 어제와의 비교를 준다 |
| `request_app_review` | `ClaimReviewPromptUseCase`가 묻지 않는 이유와 센 세션 수를 준다(`ReviewPromptDecision`) |
| `grant_permission` | `SystemPromptClient`가 알림 권한을 물은 결과를 알린다. 사용자 속성 `notification_permission`도 여기서 맞춘다 |
| `convert_account` | `SignInWithAppleUseCase`가 익명 계정에 연동했는지, 있던 계정으로 로그인했는지 준다(`AppleSignInOutcome`) |
| `app_launched` | Quick Action을 `quickActionTapped`로 따로 받는다 |

보내지 않는 12종은 그 기능이 아직 없다: 온보딩 5종, 바디더블링 7종.

원본과 다른 점:

- 이벤트는 Reducer에서만 보낸다. 원본은 UseCase도 보내서, 같은 UseCase를 두 번 부르면 이벤트가 두 번 나갔다.
- `session_resume`의 `elapsed_time`은 화면이 잰 시간이다. 원본은 서버가 돌려준 시간을 실었고, 기기에서 만든 세션은 0이었다.
- `start_rest_timer`는 휴식 화면이 보이면 보낸다. 원본은 서버가 휴식을 만들어 준 뒤에 보냈다.
- `end_rest_timer`의 `end_reason`에 `resume_flow`가 새로 생겼다. 원본은 같은 목표로 이어 갈 때 이 이벤트를 보내지 않았다.
- `click_session_feedback`은 만족도를 고를 때만 보낸다. 고른 것을 다시 눌러 지울 때는 보내지 않는다.
- `submit_pmf_survey`는 답을 낼 때 보낸다. 원본은 서버가 받은 뒤에 보냈다.
- `start_focus_blocked`의 `invalid_goal`은 없다. 넘는 글자를 잘라 내므로 목표가 길어서 막히는 일이 없다.
- 세션 완료의 이벤트는 집중 화면이 아니라 `RootFeature`가 남긴다. 완료는 화면을 떠난 뒤 동기화에서도 보내지기 때문이다. 원본은 UseCase가 남겼다.
- `session_complete_dropped`의 `reason`이 `gone`인 것은 서버가 거절한 모든 경우다(없는 세션, 잘못된 값, 이미 끝난 세션).
- `request_app_review`의 `internal_traffic`은 없다. 내부 빌드에서도 리뷰를 묻는다.
- `view_log_dashboard`는 화면이 보여서 요약을 받을 때만 남긴다. 계정이 정해졌을 때 미리 받아 두는 것은 남기지 않는다.
- `app_launched`는 `widget`, `quick_action`, `notification`을 남긴다. 원본도 `direct`는 보내지 않았다.
- `start_focus_failed`와 `app_launch_blocked`의 `reason`은 `DomainError`에서 만든다(`analyticsReason`). 4xx는 `http_400`, `http_404`, `http_409`로만 나뉘고, `decoding`은 `unknown`에 들어간다.
- 계정 식별은 `RootFeature`가 프로필을 받았을 때 한다. 원본은 로그인 UseCase가 했다.
- 기기 ID(`setDeviceId`)는 맞추지 않는다. 원본은 익명 로그인에 쓴 기기 UUID를 넣었다. 여기서는 그 값이 Data 안에만 있다. SDK가 만든 기기 ID를 쓴다.
- 내부 트래픽은 빌드 환경(`APP_ENVIRONMENT`), 시뮬레이터, TestFlight로만 가른다. 원본에는 사용자가 직접 켜는 내부 테스터 스위치도 있었다.
- 키를 커밋하지 않는다(`App/Configs/Secrets.xcconfig`). 키가 없는 빌드는 이벤트를 보내지 않고, 아카이브는 실패한다.
- 테스트 실행 중에는 SDK를 켜지 않는다.

**5-3 · 5-4 메모.** 집중 화면이 타이머를 시작하고, 멈추고, 시간이 다 되고, 세션을 끝낼 때마다 `FocusWidgetClient.update`로 상태 하나(`FocusWidgetState`)를 알린다.
Client는 그 값을 App Group 저장소(`FocusWidgetStore`)에 남기고, 위젯을 다시 그리게 하고, Live Activity를 맞춘다. 위젯 확장은 저장소만 읽는다.
원본과 다른 점:

- 위젯의 남은 시간은 시스템이 줄여 그린다(`Text(timerInterval:)`). 원본은 1초마다 타임라인 항목을 하나씩 만들었다(60분이면 3,600개).
- 앱이 꺼져 상태를 바꾸지 못해도 끝나는 시각이 지나면 위젯이 완료로, 조금 뒤 준비로 넘어간다. 원본은 `00:00`에 머물렀다.
- 준비 상태의 중간 위젯은 눌렀을 때 시작할 목표와 시간(마지막으로 시작한 세션의 값)을 보여 준다. 원본은 `Reading Book` · `25:00`으로 고정이었다. 목표를 적지 않았으면 `Focus`로 보인다.
- 세션이 진행 중일 때 위젯을 누르면 앱을 열기만 한다(`focus/detail`). 원본은 항상 `focus/start`였다.
- Live Activity의 진행 막대가 타이머와 함께 찬다. 원본은 마지막으로 알린 값에 머물렀다.
- 다른 세션의 Live Activity가 남아 있으면 끝내고 새로 띄운다.
- Xcode 템플릿 그대로 남아 있던 제어 센터 컨트롤(`AppWidgetControl`)과 설정 인텐트(`AppIntent`)는 옮기지 않았다. 아무 일도 하지 않는 코드였다.

**5-5 · 5-7 메모.** 위젯과 Quick Action은 같은 주소로 들어와 `RootFeature`가 홈에 `quickStartRequested`를 보낸다. 홈은 마지막으로 시작한 세션의 목표와 시간으로 시작한다(`FocusWidgetClient.quickStart`).
스플래시 도중에 들어오면 메인으로 넘어간 뒤에 시작한다. 집중 화면이나 휴식 화면이 떠 있으면 시작하지 않는다.
원본과 다른 점:

- 한 번도 시작하지 않았으면 목표 없이 25분으로 시작한다. 원본은 `Reading Book`으로 시작했다.
- 서버에 남은 세션의 정리, 오프라인 시작은 홈에서 시작할 때와 같다(`StartFocusSessionUseCase`). 원본은 이 경로에만 따로 정리 코드가 있었다.
- 빠른 시작으로 켠 앱은 하던 세션을 복원하지 않는다(5-1). 새로 시작하면서 남은 세션이 정리된다.
- 앱이 켜져 있을 때 누른 Quick Action도 받는다. 원본은 앱이 꺼져 있을 때만 받았다.
- Quick Action 항목을 Info.plist에 둔다. 원본은 앱을 켤 때 코드로 등록해, 설치하고 한 번 켜기 전에는 보이지 않았다.

---

## 원본과 다르게 만든 부분

빠진 것이 아니라 리팩터링하면서 바꾼 동작이다. 2026-11-29 이후 추가한 기능(소리, 마일스톤, 휴식, 완료 시트 확장)은 원본과 다시 대조하지 않았다.

| 항목 | 원본 | 리팩터링 |
| --- | --- | --- |
| 기록이 없는 사용자의 목표 칩 | UseCase가 기본 목표(Reading Book 등)로 3개를 채움 | 비워 둔다. 앱이 목표를 대신 정하지 않는다 |
| 집중 화면 띄우기 | 내비게이션 스택에 push | `fullScreenCover` |
| 중복 시작 | 막지 않음 | 응답을 기다리는 중이거나 이미 시작한 세션이 있으면 막는다 |
| 만족도 | 다시 눌러도 그대로 | 다시 누르면 선택이 풀린다 |
| 기기에 남긴 완료 | 만족도는 남기지 않음 | 만족도까지 남겨 함께 보낸다 |
| 되찾기 실패 | 조용히 넘어감 | 토스트로 알리고 다음에 다시 묻는다 |
| 완료 · 포기 실패 | 완료는 기기에 남김, 포기는 토스트 | 서버가 거절했을 때만 실패. 화면에 남아 다시 시도할 수 있다 |
| 타이머 | 틱마다 1초씩 줄임 + 복귀 때 보정 | 종료 시각에서 매번 계산 |
| 닫은 설문 | "Not now"로 닫으면 홈이 다시 보일 때마다 또 뜸. 이어지는 질문만 한 번 닫으면 그 실행에서는 다시 묻지 않음 | 어느 설문이든 한 번 띄웠으면 그 실행에서는 다시 띄우지 않는다 |
| 설문의 적는 칸 | 답마다 적은 글을 따로 기억하고 두 칸을 모두 보냄 | 답을 바꾸면 적은 글을 지우고, 고른 답에 맞는 칸 하나만 보낸다 |

## 제안하는 순서

1. **계측 (5-2).** 홈과 집중 화면의 이벤트부터 보낸다.
