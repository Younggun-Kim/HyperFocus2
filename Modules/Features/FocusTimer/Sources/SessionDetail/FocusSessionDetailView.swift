//
//  FocusSessionDetailView.swift
//  FocusTimer
//
//  Created by 김영건 on 11/29/26.
//

import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

public struct FocusSessionDetailView: View {
    @Bindable var store: StoreOf<FocusSessionDetailFeature>
    @Environment(\.scenePhase) private var scenePhase

    public init(store: StoreOf<FocusSessionDetailFeature>) {
        self.store = store
    }

    public var body: some View {
        AmbientZStack(style: .white) {
            VStack {
                TimerRing(remainingSeconds: store.remainingSeconds, progress: store.progress)
                    .padding(.top, 86)
                Spacer()
                FocusControlBar(
                    isRunning: store.isRunning,
                    onCheck: { store.send(.view(.checkTapped)) },
                    onPlay: { store.send(.view(.playTapped)) },
                    onPause: { store.send(.view(.pauseTapped)) }
                )
                .disabled(store.isEnding)
                .padding(.bottom, 113)
            }
        }
        .task {
            store.send(.view(.task))
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.send(.view(.sceneActivated))
            case .background: store.send(.view(.sceneBackgrounded))
            default: break
            }
        }
        .toast(message: toastBinding)
        .alert($store.scope(state: \.alert, action: \.alert))
        .sheet(item: sheetBinding) { sheet in
            Group {
                switch sheet {
                case .completed:
                    SessionCompletedSheet(
                        satisfaction: store.satisfaction,
                        onSelect: { store.send(.view(.satisfactionTapped($0))) },
                        onFinish: { store.send(.view(.finishTapped)) }
                    )
                case .abandonReason:
                    AbandonReasonSheet(
                        onSelect: { store.send(.view(.abandonReasonTapped($0))) }
                    )
                }
            }
            .presentationDragIndicator(.visible)
            .presentationDetents([.medium])
        }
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
    private var sheetBinding: Binding<FocusSessionDetailFeature.Sheet?> {
        Binding(
            get: { store.sheet },
            set: { if $0 == nil, store.sheet != nil { store.send(.view(.sheetDismissed)) } }
        )
    }
}

// MARK: - Preview

#Preview {
    FocusSessionDetailView(
        store: Store(
            initialState: FocusSessionDetailFeature.State(
                session: FocusSession(id: "preview", goal: "Reading", targetDurationSeconds: 1500, startedAt: .now)
            )
        ) {
            FocusSessionDetailFeature()
        } withDependencies: {
            $0.recordFocusProgressUseCase.execute = { _, _ in .success(()) }
            $0.pauseFocusSessionUseCase.execute = { _ in .success(()) }
            $0.resumeFocusSessionUseCase.execute = { _ in .success(()) }
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(.recorded) }
            $0.abandonFocusSessionUseCase.execute = { _, _ in .success(()) }
        }
    )
}
