import ComposableArchitecture
import SwiftUI

extension View {
    /// 띄울 설문이 생기면 이 화면 위에 시트로 띄운다.
    public func surveyPrompt(store: StoreOf<SurveyFeature>) -> some View {
        modifier(SurveyPresenter(store: store))
    }
}

private struct SurveyPresenter: ViewModifier {
    @Bindable var store: StoreOf<SurveyFeature>

    func body(content: Content) -> some View {
        content.sheet(item: $store.scope(state: \.pmf, action: \.pmf)) { store in
            if store.isFollowUp {
                PmfFollowUpView(store: store)
                    .presentationDragIndicator(.visible)
            } else {
                PmfSurveyView(store: store)
            }
        }
    }
}
