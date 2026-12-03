import ProjectDescription
import ProjectDescriptionHelpers


let project = Project(
    name: "HyperFocus",
    targets: [
        // MARK: - App
        .target(
            name: "HyperFocus",
            destinations: Module.destinations,
            product: .app,
            bundleId: Module.appBundleId,
            deploymentTargets: Module.deploymentTargets,
            infoPlist: .extendingDefault(
                with: [
                    // Splash 첫 화면과 같은 배경색(#121619). 색은 App/Resources의 에셋에 있다.
                    "UILaunchScreen": [
                        "UIColorName": "LaunchScreenBackground",
                    ],
                    "CFBundleDisplayName": "$(APP_DISPLAY_NAME)",
                    "API_BASE_URL": "$(API_BASE_URL)",
                    "APP_GROUP_ID": "$(APP_GROUP_ID)",
                    "APP_ENVIRONMENT": "$(APP_ENVIRONMENT)",
                    "AMPLITUDE_API_KEY": "$(AMPLITUDE_API_KEY)",
                    "NSSupportsLiveActivities": true,
                    // HTTPS와 키체인 같은 OS 암호화만 쓴다. 업로드할 때마다 수출 규정을 묻지 않게 한다.
                    "ITSAppUsesNonExemptEncryption": false,
                    // 위젯과 Live Activity가 앱을 여는 주소 (`FocusDeepLink`)
                    "CFBundleURLTypes": [
                        [
                            "CFBundleURLName": .string(Module.bundleIdPrefix),
                            "CFBundleURLSchemes": ["hyperfocus"],
                        ],
                    ],
                    // 홈 화면 Quick Action. type은 `FocusDeepLink.startShortcutType`과 같아야 한다.
                    "UIApplicationShortcutItems": [
                        [
                            "UIApplicationShortcutItemType": "com.hyperfocus.quickaction.startfocus",
                            "UIApplicationShortcutItemTitle": "Start Focus",
                            "UIApplicationShortcutItemSubtitle": "Begin a focus session",
                            "UIApplicationShortcutItemIconSymbolName": "timer",
                        ],
                    ],
                ]
            ),
            buildableFolders: [
                "./App/Sources",
                "./App/Resources",
            ],
            entitlements: .dictionary([
                "com.apple.security.application-groups": ["$(APP_GROUP_ID)"],
                "com.apple.developer.applesignin": ["Default"],
                // 푸시 알림. 값은 xcconfig가 정한다(development / production).
                "aps-environment": "$(APS_ENVIRONMENT)",
            ]),
            scripts: [
                // 키 없이 만든 아카이브는 지표를 하나도 보내지 않는데, 겉으로는 알 수 없다.
                .pre(
                    script: """
                    if [ -z "$AMPLITUDE_API_KEY" ]; then
                      echo "error: AMPLITUDE_API_KEY가 비었다. App/Configs/Secrets.xcconfig를 확인한다."
                      exit 1
                    fi
                    """,
                    name: "Check Secrets",
                    basedOnDependencyAnalysis: false,
                    runForInstallBuildsOnly: true
                ),
            ],
            dependencies: [
                .target(name: "Splash"),
                .target(name: "FocusTimer"),
                .target(name: "SessionLog"),
                .target(name: "Setting"),
                .target(name: "Survey"),
                .target(name: "BaseFeature"),
                .target(name: "Domain"),
                .target(name: "Data"),
                .target(name: "WidgetShared"),
                .target(name: "Analytics"),
                .target(name: "HyperFocusWidget"),
                .external(name: "ComposableArchitecture"),
                .external(name: "AmplitudeSwift"),
            ],
            settings: .settings(
                // 위젯도 같은 xcconfig를 읽으므로 xcconfig가 아니라 앱 타깃에서 아이콘을 고른다.
                base: ["ASSETCATALOG_COMPILER_APPICON_NAME": "$(APP_ICON_NAME)"],
                configurations: [
                    .debug(name: .debug, xcconfig: "./App/Configs/Debug.xcconfig"),
                    .release(name: .release, xcconfig: "./App/Configs/Release.xcconfig"),
                ]
            ),
        ),
        // 홈 화면 위젯과 Live Activity. 앱과는 App Group 저장소(WidgetShared)로만 이어진다.
        .target(
            name: "HyperFocusWidget",
            destinations: Module.destinations,
            product: .appExtension,
            bundleId: "\(Module.appBundleId).widget",
            deploymentTargets: Module.deploymentTargets,
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": "$(APP_DISPLAY_NAME)",
                    "APP_GROUP_ID": "$(APP_GROUP_ID)",
                    "NSExtension": [
                        "NSExtensionPointIdentifier": "com.apple.widgetkit-extension",
                    ],
                ]
            ),
            buildableFolders: [
                "./Widget/Sources",
                "./Widget/Resources",
            ],
            entitlements: .dictionary([
                "com.apple.security.application-groups": ["$(APP_GROUP_ID)"],
            ]),
            dependencies: [
                .target(name: "WidgetShared"),
            ],
            settings: .settings(
                configurations: [
                    .debug(name: .debug, xcconfig: "./App/Configs/Debug.xcconfig"),
                    .release(name: .release, xcconfig: "./App/Configs/Release.xcconfig"),
                ]
            ),
        ),
        .target(
            name: "HyperFocusTests",
            destinations: Module.destinations,
            product: .unitTests,
            bundleId: "\(Module.bundleIdPrefix).tests",
            deploymentTargets: Module.deploymentTargets,
            infoPlist: .default,
            buildableFolders: [
                "./App/Tests"
            ],
            dependencies: [
                .target(name: "HyperFocus"),
                .target(name: "Splash"),
                .target(name: "FocusTimer"),
                .target(name: "SessionLog"),
                .target(name: "Setting"),
                .target(name: "Survey"),
                .target(name: "Domain"),
                .target(name: "WidgetShared"),
                .target(name: "Analytics"),
                .external(name: "ComposableArchitecture"),
            ]
        ),
        .target(
            name: "HyperFocusUITests",
            destinations: Module.destinations,
            product: .uiTests,
            bundleId: "\(Module.bundleIdPrefix).uitests",
            deploymentTargets: Module.deploymentTargets,
            infoPlist: .default,
            buildableFolders: [
                "./App/UITests"
            ],
            dependencies: [.target(name: "HyperFocus")]
        ),
        
        // MARK: - Features
    ]
    + Target.feature(
        name: "Splash",
        dependencies: [.target(name: "DesignSystem")]
    )
    + Target.feature(
        name: "FocusTimer",
        dependencies: [
            .target(name: "BaseFeature"),
            .target(name: "Domain"),
            .target(name: "Util"),
            .target(name: "DesignSystem"),
            .target(name: "WidgetShared"),
            .target(name: "Analytics"),
        ]
    )
    + Target.feature(
        name: "SessionLog",
        dependencies: [
            .target(name: "BaseFeature"),
            .target(name: "Domain"),
            .target(name: "DesignSystem"),
            .target(name: "Analytics"),
        ],
    )
    + Target.feature(
        name: "Setting",
        dependencies: [
            .target(name: "BaseFeature"),
            .target(name: "Domain"),
            .target(name: "DesignSystem"),
            .target(name: "Analytics"),
        ],
    )
    + Target.feature(
        name: "Survey",
        dependencies: [
            .target(name: "Domain"),
            .target(name: "DesignSystem"),
            .target(name: "Analytics"),
        ],
    )
    + [
        // Feature들이 함께 쓰는 화면 계층 코드. 화면이 없어 Example 없이 module로 만든다.
        .module(
            name: "BaseFeature",
            path: "./Modules/Features/BaseFeature",
            dependencies: [
                .target(name: "Domain"),
                .external(name: "ComposableArchitecture"),
            ]
        ),
        .moduleTests(
            name: "BaseFeature",
            path: "./Modules/Features/BaseFeature",
            dependencies: [
                .target(name: "Domain"),
                .external(name: "ComposableArchitecture"),
            ]
        ),


        // MARK: - Domain
        // 내부 모듈에 의존하지 않는다. Entity, Repository 포트, UseCase
        .module(
            name: "Domain",
            path: "./Modules/Domain",
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "DependenciesMacros"),
            ]
        ),
        .moduleTests(
            name: "Domain",
            path: "./Modules/Domain",
            dependencies: [
                .external(name: "Dependencies"),
            ]
        ),
        
        // MARK: - Data
        // Domain의 Repository 포트를 구현한다. App만 링크하고 bootstrap()으로 등록
        .module(
            name: "Data",
            path: "./Modules/Data",
            dependencies: [
                .target(name: "Domain"),
                .target(name: "CoreNetwork"),
                .external(name: "Dependencies"),
            ]
        ),
        .moduleTests(
            name: "Data",
            path: "./Modules/Data",
            dependencies: [
                .target(name: "Domain"),
                .target(name: "CoreNetwork"),
                .external(name: "Dependencies"),
            ]
        ),
        
        // MARK: - Core
        .module(
            name: "Util",
            path: "./Modules/Core/Util"
        ),
        // 앱과 위젯 확장이 함께 쓰는 상태, 저장소, 주소
        .module(
            name: "WidgetShared",
            path: "./Modules/Core/WidgetShared"
        ),
        .moduleTests(
            name: "WidgetShared",
            path: "./Modules/Core/WidgetShared"
        ),
        // 분석 이벤트를 보내는 Client. 실제로 보내는 구현(Amplitude)은 App에 있다.
        .module(
            name: "Analytics",
            path: "./Modules/Core/Analytics",
            dependencies: [
                .external(name: "Dependencies"),
                .external(name: "DependenciesMacros"),
            ]
        ),
        .moduleTests(
            name: "Analytics",
            path: "./Modules/Core/Analytics"
        ),
        .module(
            name: "CoreNetwork",
            path: "./Modules/Core/CoreNetwork",
            dependencies: [
                .external(name: "Alamofire"),
            ]
        ),
        .moduleTests(
            name: "CoreNetwork",
            path: "./Modules/Core/CoreNetwork"
        ),
        .module(
            name: "DesignSystem",
            path: "./Modules/Core/DesignSystem",
            hasResources: true
        ),
    ]
)
