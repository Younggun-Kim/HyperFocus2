import Analytics
import ComposableArchitecture
import Domain
import Foundation

/// 띄울 설문을 찾아 시트로 띄우고, 받은 답을 보낸다.
@Reducer
public struct SurveyFeature {
    @ObservableState
    public struct State: Equatable {
        @Presents var pmf: PmfSurveyFeature.State?
        /// 이번 실행에서 설문을 이미 띄웠다. 닫은 뒤에는 다시 찾지 않는다.
        /// 보낸 답이 서버에 남기 전에 다시 찾으면 같은 설문이 또 뜬다.
        var isPrompted = false

        public init() {}
    }

    public enum Action {
        /// 띄울 설문이 있는지 찾는다.
        case check
        /// 찾던 것을 그만둔다. 아직 띄우지 않은 설문은 띄우지 않는다.
        case cancelCheck
        case effect(EffectAction)
        case pmf(PresentationAction<PmfSurveyFeature.Action>)

        /// UseCase 응답.
        @CasePathable
        public enum EffectAction {
            case promptResponse(Result<SurveyPrompt, DomainError>)
        }
    }

    @Dependency(\.fetchSurveyPromptUseCase) var fetchSurveyPromptUseCase
    @Dependency(\.submitPmfSurveyUseCase) var submitPmfSurveyUseCase
    @Dependency(\.submitPmfFollowUpUseCase) var submitPmfFollowUpUseCase
    @Dependency(\.skipPmfFollowUpUseCase) var skipPmfFollowUpUseCase
    @Dependency(\.analyticsClient) var analyticsClient

    enum CancelID {
        case check
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .check:
                guard !state.isPrompted else { return .none }
                return .run { send in
                    await send(.effect(.promptResponse(fetchSurveyPromptUseCase.execute())))
                }
                .cancellable(id: CancelID.check, cancelInFlight: true)

            case .cancelCheck:
                return .cancel(id: CancelID.check)

            case let .effect(.promptResponse(.success(prompt))):
                guard !state.isPrompted else { return .none }
                switch prompt {
                case .none:
                    return .none
                case .pmf:
                    state.pmf = PmfSurveyFeature.State()
                case let .pmfFollowUp(answer):
                    state.pmf = PmfSurveyFeature.State(followUpTo: answer)
                }
                state.isPrompted = true
                return .none

            case .effect(.promptResponse(.failure)):
                // 알리지 않는다. 사용자가 청한 일이 아니고, 다음에 다시 찾는다.
                return .none

            case let .pmf(.presented(.delegate(.submitted(answer, comment, source)))):
                let isFollowUp = state.pmf?.isFollowUp == true
                state.pmf = nil
                return submit(answer: answer, comment: comment, source: source, isFollowUp: isFollowUp)

            case .pmf(.dismiss):
                // 이어지는 질문을 닫았으면 답하지 않기로 한 것이다. 남겨 두어야 다음 실행에서 다시 묻지 않는다.
                guard state.pmf?.isFollowUp == true else { return .none }
                return .run { _ in
                    _ = await skipPmfFollowUpUseCase.execute()
                }

            case .pmf:
                return .none
            }
        }
        .ifLet(\.$pmf, action: \.pmf) { PmfSurveyFeature() }
    }

    /// 결과는 기다리지 않는다. 사용자가 청한 일이 아니라서 실패해도 알리지 않는다.
    private func submit(
        answer: PmfAnswer,
        comment: String,
        source: PmfCommentSource,
        isFollowUp: Bool
    ) -> Effect<Action> {
        .run { _ in
            let result =
                if isFollowUp {
                    await submitPmfFollowUpUseCase.execute(answer, comment)
                } else {
                    await submitPmfSurveyUseCase.execute(answer, comment)
                }
            // 서버에 남은 답만 센다.
            if case .success = result {
                analyticsClient.track(.submitPmfSurvey(answer, source: source))
            }
        }
    }
}
