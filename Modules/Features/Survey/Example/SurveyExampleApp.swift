import ComposableArchitecture
import Domain
import Survey
import SwiftUI

@main
struct SurveyExampleApp: App {
    init() {
        // 예제 앱은 Data를 링크하지 않는다. Repository 포트에 mock을 넣으면 UseCase는 실제 로직대로 동작한다.
        // 실행 인자: `-followUp` 답은 이미 골랐고 이어지는 질문만 남음, `-none` 띄울 설문이 없음
        let arguments = ProcessInfo.processInfo.arguments
        prepareDependencies {
            $0.surveyRepository.fetchSurveyPrompt = {
                try? await Task.sleep(for: .seconds(1))
                if arguments.contains("-none") { return .success(.none) }
                return .success(arguments.contains("-followUp") ? .pmfFollowUp(.somewhatDisappointed) : .pmf)
            }
            $0.surveyRepository.submitPmfSurvey = { _, _ in .success(()) }
            $0.surveyRepository.submitPmfFollowUp = { _, _ in .success(()) }
            $0.surveyRepository.skipPmfFollowUp = { .success(()) }
        }
    }

    var body: some Scene {
        WindowGroup {
            ExampleHome(
                store: Store(initialState: SurveyFeature.State()) {
                    SurveyFeature()
                }
            )
        }
    }
}

/// 설문을 띄울 바탕 화면. 설문은 한 번 띄우면 다시 찾지 않으므로, 다시 보려면 앱을 다시 실행한다.
private struct ExampleHome: View {
    let store: StoreOf<SurveyFeature>

    var body: some View {
        Text("Survey")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .surveyPrompt(store: store)
            .task {
                await store.send(.check).finish()
            }
    }
}
