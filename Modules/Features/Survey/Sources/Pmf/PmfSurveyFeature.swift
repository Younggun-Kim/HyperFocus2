import Analytics
import ComposableArchitecture
import Domain
import Foundation

/// 답을 고르고 이어지는 질문에 답하는 설문지. 이미 답을 고른 사람에게는 이어지는 질문만 묻는다.
@Reducer
public struct PmfSurveyFeature {
    @ObservableState
    public struct State: Equatable {
        /// 답은 이미 골랐고 이어지는 질문만 묻는다. 답을 바꿀 수 없다.
        let isFollowUp: Bool
        var answer: PmfAnswer?
        /// 이어지는 질문에 적은 답. 보기를 고르면 그 문장이 들어간다.
        var comment = ""
        /// 적은 답이 보기를 눌러 채운 것이다. 직접 고치면 아니다.
        var isCommentFromChoice = false

        /// 답을 고르는 것부터 묻는다.
        public init() {
            isFollowUp = false
        }

        /// 이미 고른 답에 이어지는 질문만 묻는다.
        public init(followUpTo answer: PmfAnswer) {
            isFollowUp = true
            self.answer = answer
        }

        var topic: PmfFollowUpTopic? {
            answer?.followUpTopic
        }

        /// 답만 고르면 보낼 수 있다. 이어지는 질문만 물을 때는 적은 답이 있어야 한다.
        var canSubmit: Bool {
            guard answer != nil else { return false }
            return !isFollowUp || !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public enum Action {
        case view(ViewAction)
        case delegate(Delegate)

        /// 사용자가 화면에서 한 일.
        @CasePathable
        public enum ViewAction {
            case answerTapped(PmfAnswer)
            /// 보기를 눌렀다. 고른 보기를 다시 누르면 지운다.
            case choiceTapped(String)
            case commentChanged(String)
            case submitTapped
            case closeTapped
        }

        @CasePathable
        public enum Delegate: Equatable {
            /// 답을 냈다. 보내고 시트를 닫는 것은 부모가 한다.
            case submitted(PmfAnswer, comment: String)
        }
    }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.analyticsClient) var analyticsClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .view(.answerTapped(answer)):
                guard !state.isFollowUp, state.answer != answer else { return .none }
                state.answer = answer
                // 답이 바뀌면 묻는 것도 바뀐다. 앞 질문에 적은 답을 넘기지 않는다.
                state.comment = ""
                state.isCommentFromChoice = false
                return .none

            case let .view(.choiceTapped(choice)):
                state.comment = state.comment == choice ? "" : choice
                state.isCommentFromChoice = !state.comment.isEmpty
                return .none

            case let .view(.commentChanged(comment)):
                guard comment != state.comment else { return .none }
                state.comment = comment
                state.isCommentFromChoice = false
                return .none

            case .view(.submitTapped):
                guard state.canSubmit, let answer = state.answer else { return .none }
                let hasComment = !state.comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let event = AnalyticsEvent.submitPmfSurvey(
                    answer,
                    source: !hasComment ? .none : state.isCommentFromChoice ? .choice : .typed
                )
                return .merge(
                    .run { _ in analyticsClient.track(event) },
                    .send(.delegate(.submitted(answer, comment: state.comment)))
                )

            case .view(.closeTapped):
                return .run { _ in await dismiss() }

            case .delegate:
                return .none
            }
        }
    }
}
