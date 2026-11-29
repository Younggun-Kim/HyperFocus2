//
//  FocusHomeView.swift
//  FocusTimer
//
//  Created by 김영건 on 11/24/26.
//

import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

public struct FocusHomeView: View {
    let store: StoreOf<FocusHomeFeature>
    @FocusState private var isGoalFocused: Bool

    public init(store: StoreOf<FocusHomeFeature>) {
        self.store = store
    }

    public var body: some View {
        AmbientZStack(style: .input) {
            VStack(spacing: 0) {
                Spacer()
                SessionPreview(seconds: store.selectedDuration?.seconds)
                Spacer()
                goalField
                    .padding(.bottom, 10)
                GoalSuggestionChips(
                    suggestions: store.suggestions?.goals,
                    selected: store.selectedGoal,
                    onSelect: { store.send(.view(.goalSuggestionTapped($0))) }
                )
                .padding(.bottom, 30)
                DurationChips(
                    durations: store.durations,
                    selected: store.selectedDuration,
                    onSelect: { store.send(.view(.durationTapped($0))) }
                )
                startButton
            }
        }
        .ignoresSafeArea(.keyboard)
        .task {
            await store.send(.view(.task)).finish()
        }
        .toast(message: toastBinding)
        .sheet(item: claimableBinding) { session in
            ClaimPastSessionSheet(
                seconds: session.actualDurationSeconds,
                onSave: { store.send(.view(.claimSaveTapped)) },
                onDismiss: { store.send(.view(.claimDismissed)) }
            )
            .presentationDetents([.height(260)])
        }
    }

    // MARK: - 목표 입력

    private var goalField: some View {
        CommonInputField(
            text: goalBinding,
            placeholder: "What will you get done?\n(Optional)",
            style: .multiLine,
            onAdd: start
        )
        .focused($isGoalFocused)
        .padding(.horizontal, 24)
    }

    /// 여러 줄 입력이라 return이 줄바꿈으로 들어온다. 줄바꿈 대신 키보드를 닫는다.
    private var goalBinding: Binding<String> {
        Binding(
            get: { store.goal },
            set: { text in
                if text.contains("\n") {
                    isGoalFocused = false
                }
                store.send(.view(.goalChanged(text.replacing("\n", with: ""))))
            }
        )
    }

    // MARK: - 시작

    private var startButton: some View {
        Button(action: start) {
            DesignSystemAsset.Assets.icPlay.swiftUIImage
        }
        .buttonStyle(.plain)
        .disabled(store.isStarting)
        .accessibilityLabel("Start focus")
        .padding(.top, 78)
        .padding(.bottom, 52)
        .sensoryFeedback(.impact(weight: .medium), trigger: store.startHapticAccessory)
    }

    private func start() {
        isGoalFocused = false
        store.send(.view(.startTapped))
    }

    // MARK: - 바인딩

    /// 토스트가 시간이 지나 사라지면 nil이 들어온다.
    private var toastBinding: Binding<String?> {
        Binding(
            get: { store.toast },
            set: { if $0 == nil { store.send(.view(.toastDismissed)) } }
        )
    }

    /// 사용자가 시트를 내려 닫으면 nil이 들어온다.
    private var claimableBinding: Binding<FocusSession?> {
        Binding(
            get: { store.claimable },
            set: { if $0 == nil { store.send(.view(.claimDismissed)) } }
        )
    }
}

// MARK: - Preview

#Preview("기록 있음") {
    FocusHomeView(
        store: Store(initialState: FocusHomeFeature.State()) {
            FocusHomeFeature()
        } withDependencies: {
            $0.fetchFocusSuggestionsUseCase.execute = {
                .success(
                    FocusSuggestions(
                        goals: [
                            FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500),
                            FocusGoalSuggestion(goal: "Homework", durationSeconds: 900),
                        ],
                        durations: FocusDuration.defaults
                    )
                )
            }
            $0.fetchClaimableSessionsUseCase.execute = { .success([]) }
        }
    )
}

#Preview("받는 중") {
    FocusHomeView(
        store: Store(initialState: FocusHomeFeature.State()) {
            FocusHomeFeature()
        } withDependencies: {
            $0.fetchFocusSuggestionsUseCase.execute = {
                try? await Task.sleep(for: .seconds(60))
                return .failure(.cancelled)
            }
            $0.fetchClaimableSessionsUseCase.execute = { .success([]) }
        }
    )
}
