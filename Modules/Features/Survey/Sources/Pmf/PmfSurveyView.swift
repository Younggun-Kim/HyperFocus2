import ComposableArchitecture
import Domain
import SwiftUI

/// 답을 고르면 그 답에 이어지는 질문이 아래에 나타난다.
struct PmfSurveyView: View {
    @Bindable var store: StoreOf<PmfSurveyFeature>

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // 제목이 길어 내비게이션 바에서는 잘린다. 질문과 함께 본문에 둔다.
                    VStack(alignment: .leading, spacing: 6) {
                        Text(PmfSurveyText.title)
                            .font(.headline)
                        Text(PmfSurveyText.question)
                            .font(.subheadline)
                    }
                    ForEach(PmfAnswer.allCases, id: \.self) { answer in
                        CheckRow(title: answer.title, isSelected: store.answer == answer) {
                            store.send(.view(.answerTapped(answer)))
                        }
                    }
                }

                // 답을 고르기 전에는 보여 주지 않는다. 한꺼번에 보이면 긴 양식처럼 보인다.
                if let topic = store.topic {
                    Section(topic.question) {
                        ForEach(topic.choices, id: \.self) { choice in
                            CheckRow(title: choice, isSelected: store.comment == choice) {
                                store.send(.view(.choiceTapped(choice)))
                            }
                        }
                        TextField(
                            PmfSurveyText.commentPlaceholder,
                            text: $store.comment.sending(\.view.commentChanged),
                            axis: .vertical
                        )
                        .lineLimit(2...4)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PmfSurveyText.notNow) {
                        store.send(.view(.closeTapped))
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(PmfSurveyText.submit) {
                        store.send(.view(.submitTapped))
                    }
                    .disabled(!store.canSubmit)
                }
            }
        }
    }
}

private struct CheckRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                // 버튼 안에서 `.primary`는 강조색으로 풀린다. 고르는 줄이 링크처럼 보이지 않게 색을 직접 준다.
                Text(title)
                    .foregroundStyle(Color.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    PmfSurveyView(
        store: Store(initialState: PmfSurveyFeature.State()) {
            PmfSurveyFeature()
        }
    )
}
