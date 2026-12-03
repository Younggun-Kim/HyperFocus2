# CLAUDE.md

HyperFocus는 집중 타이머 iOS 앱이다. 이 저장소는 앱을 Tuist 기반 프로젝트로 다시 구성하면서, 클린 아키텍처를 모듈로 나눈다.

이 파일에는 **코드를 읽어서는 알 수 없거나, 어겨도 빌드와 테스트가 통과하는 규칙**만 둔다. 모듈 구조, 의존 관계, 코드 패턴, 버전은 코드와 설정 파일에서 확인한다.

- 규칙의 기준 문서는 이 파일과 디렉터리별 `CLAUDE.md`다. README와 다르면 이 파일들을 따른다. `docs/blog/`는 당시의 기록이라 현재 규칙의 근거로 쓰지 않는다.
- 모듈 구조와 의존 관계는 `Project.swift`와 `tuist graph`로 확인한다. 디렉터리별 규칙은 `App/`, `Modules/Features/`, `Modules/Domain/`, `Modules/Data/`, `Modules/Core/CoreNetwork/`의 `CLAUDE.md`에 있다.
- 기존 코드가 이 파일의 규칙과 다르면 그 코드를 따라 하지 말고 규칙을 따른다.

## 어겨도 통과하는 규칙

**의존 방향**

`Project.swift`는 지금 무엇에 의존하는지만 보여 준다. 의존을 새로 선언하면 Tuist는 막지 않으므로, 의존할 수 있는 대상은 아래 표를 따른다.

| 모듈 | 의존할 수 있는 대상 |
| --- | --- |
| App | Feature, BaseFeature, Domain, Data, WidgetShared, Analytics, Amplitude, TCA |
| Feature | BaseFeature, Domain, Util, DesignSystem, Analytics, WidgetShared, TCA (다른 Feature는 안 됨) |
| BaseFeature | Domain, TCA |
| Domain | swift-dependencies만 |
| Data | Domain, CoreNetwork, swift-dependencies |
| CoreNetwork | Alamofire |
| Analytics | swift-dependencies만 |
| Util, DesignSystem, WidgetShared | 없음 |
| Widget (앱 확장) | WidgetShared만 |

**아키텍처**
- Feature에서 Repository를 `@Dependency`로 직접 쓰지 않는다. UseCase만 쓴다. 같은 Domain 모듈이라 그래프로는 막히지 않는다.
- Repository를 추가하면 `DataModule.bootstrap()`에 반드시 등록한다. 빠뜨려도 컴파일은 통과하고 런타임에 실패한다.
- Data는 App만 링크한다. Feature, Example 앱, 테스트는 mock을 주입한다.
- 아래 계층의 에러 타입(`APIError`, SwiftData 에러)을 위로 그대로 올리지 않는다. 사용자 문구는 Feature·BaseFeature에서만 만든다.
- 분석 이벤트의 이름과 속성 키는 원본 앱과 같게 둔다. 이벤트에 실을 값이 Domain이나 Data 안에만 있으면 포트가 그 값을 돌려주게 하고, 화면을 거치지 않고 일어나는 일은 앱 전역 이벤트로 알려 App의 `RootFeature`가 남긴다.

**코드와 데이터**
- 환경별 값을 `#if DEBUG`로 하드코딩하지 않는다. xcconfig → 빌드 설정 → Info.plist로 흘려보낸다.
- 비밀값은 gitignore된 `App/Configs/Secrets.xcconfig`에 둔다(`Secrets.xcconfig.example`을 복사해 채운다). 없어도 빌드되지만 그 빌드는 분석 이벤트를 보내지 않는다.
- 비밀값을 커밋하지 않는다. 로그, 에러 메시지, 테스트 fixture에 실제 토큰이나 개인정보를 넣지 않는다. 로그에 `privacy: .public`을 붙이지 않는다.
- SwiftData `@Model`의 저장 속성을 마이그레이션(`VersionedSchema` + `SchemaMigrationPlan`)과 그 테스트 없이 바꾸지 않는다.

**Tuist와 의존성**
- Tuist 동작은 기억으로 판단하지 않고 `mise.toml`에 고정된 버전의 공식 문서로 확인한다. 버전마다 명령의 의미가 다르다(예: 4.216.2의 `tuist build`는 빌드하지 않는다).
- 생성물(`*.xcodeproj`, `*.xcworkspace`, `Derived/`, `graph.png`)과 Xcode UI의 버전·빌드 번호·빌드 설정을 고치지 않는다. 다음 `tuist generate`에서 사라진다. 변경은 `Project.swift`, `Tuist/ProjectDescriptionHelpers/`, `App/Configs/*.xcconfig`에서 한다.
- 타깃은 `Module.swift`의 헬퍼로 만든다. 타깃 공통 설정은 헬퍼에서 일괄로 바꾼다.
- 외부 의존성을 바꾸면 `Tuist/Package.resolved`를 커밋한다. 메이저 업그레이드는 별도 PR로 한다.
- 표준 라이브러리나 기존 의존성으로 되는 일에 새 외부 의존성을 추가하지 않는다. 추가할 때는 PR 설명에 추가 이유, 대안, 유지보수 상태를 적는다.
- Tuist 버전을 바꾸면 `mise.toml`을, Xcode 버전을 바꾸면 `.github/workflows/ci.yml`의 `XCODE_VERSION`도 같이 바꾼다.

## 검증

머지 전에 아래를 모두 통과시킨다.

```bash
tuist install                                   # 외부 의존성 (Tuist/Package.swift)
tuist generate --no-open                        # 프로젝트 생성
tuist inspect dependencies --only implicit      # 암묵적 의존 검사
tuist test <스킴> --device "iPhone 17 Pro"       # 작업 중 테스트 (선택적 테스트)
tuist test --device "iPhone 17 Pro" --no-selective-testing   # 머지 전 전체 테스트
```

- 배포용 아카이브는 `tuist generate --no-binary-cache`로 소스 기반 프로젝트를 생성한 뒤 만든다.

## 브랜치, PR, 커밋

- `main`에 직접 푸시하지 않는다. 브랜치 → PR → 검증 통과 후 squash 머지. PR 설명에 위 검증 결과를 적는다.
- 커밋과 PR 제목: 접두어 `feat:` / `fix:` / `refactor:` / `test:` / `docs:` / `ci:` / `chore:` + 한국어 메시지.
- 아키텍처 규칙을 바꾸는 PR은 루트와 해당 디렉터리의 `CLAUDE.md`도 같이 수정한다.
- 정했지만 아직 적용하지 않은 일은 이 파일이 아니라 GitHub 이슈에 둔다. 요청 범위 밖의 일은 제안만 하고 직접 바꾸지 않는다.
