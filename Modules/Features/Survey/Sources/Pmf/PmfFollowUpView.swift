import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

/// 이미 답을 고른 사람에게 이어지는 질문 하나만 묻는다.
struct PmfFollowUpView: View {
    @Bindable var store: StoreOf<PmfSurveyFeature>

    var body: some View {
        // 키보드를 먼저 올리지 않는다. 올라오면 한 번 눌러 답할 수 있는 보기를 가린다.
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if let topic = store.topic {
                    choices(topic.choices)
                }
                commentField
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        // 보기가 많아도 보내기와 건너뛰기는 늘 보이게 아래에 고정한다.
        .safeAreaInset(edge: .bottom) {
            buttons
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(.bar)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(PmfSurveyText.followUpTitle)
                .font(.headline)
            if let topic = store.topic {
                Text(topic.question)
                    .font(.title3.bold())
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(PmfSurveyText.followUpHint)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func choices(_ choices: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(choices, id: \.self) { choice in
                ChoiceButton(title: choice, isSelected: store.comment == choice) {
                    store.send(.view(.choiceTapped(choice)))
                }
            }
        }
    }

    private var commentField: some View {
        TextField(
            PmfSurveyText.commentPlaceholder,
            text: $store.comment.sending(\.view.commentChanged),
            axis: .vertical
        )
        .lineLimit(2...5)
        .textFieldStyle(.plain)
        .padding(14)
        .background(Color.secondary.opacity(0.10), in: .rect(cornerRadius: 12))
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            Button {
                store.send(.view(.submitTapped))
            } label: {
                Text(PmfSurveyText.submit)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!store.canSubmit)

            Button {
                store.send(.view(.closeTapped))
            } label: {
                Text(PmfSurveyText.skip)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }
}

private struct ChoiceButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    private var tint: Color {
        DesignSystemAsset.Colors.systemBlue.swiftUIColor
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? tint : .secondary)
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? tint.opacity(0.10) : Color.secondary.opacity(0.08),
                in: .rect(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("나아졌으면 하는 점") {
    PmfFollowUpView(
        store: Store(initialState: PmfSurveyFeature.State(followUpTo: .somewhatDisappointed)) {
            PmfSurveyFeature()
        }
    )
}

#Preview("가장 큰 효용") {
    PmfFollowUpView(
        store: Store(initialState: PmfSurveyFeature.State(followUpTo: .veryDisappointed)) {
            PmfSurveyFeature()
        }
    )
}
