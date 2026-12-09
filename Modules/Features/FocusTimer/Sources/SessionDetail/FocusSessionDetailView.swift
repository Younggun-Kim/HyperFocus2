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

public struct FocusSessionDetailView<CompletedSheetOverlay: View>: View {
    @Bindable var store: StoreOf<FocusSessionDetailFeature>
    @Environment(\.scenePhase) private var scenePhase
    private let completedSheetOverlay: CompletedSheetOverlay

    /// - Parameter completedSheetOverlay: 완료 시트에 얹는 뷰. 완료 시트 위로 다른 화면을 띄울 때 쓴다.
    public init(
        store: StoreOf<FocusSessionDetailFeature>,
        @ViewBuilder completedSheetOverlay: () -> CompletedSheetOverlay
    ) {
        self.store = store
        self.completedSheetOverlay = completedSheetOverlay()
    }

    public var body: some View {
        AmbientZStack(style: .white) {
            VStack {
                TimerRing(remainingSeconds: store.remainingSeconds, progress: store.progress)
                    .padding(.top, 86)
                if store.canChangeTarget {
                    TargetControl(seconds: store.totalSeconds) { store.send(.view(.targetTapped)) }
                        .disabled(store.isChangingTarget || store.isEnding)
                        .padding(.top, 12)
                }
                Spacer()
                FocusControlBar(
                    isRunning: store.isRunning,
                    onCheck: { store.send(.view(.checkTapped)) },
                    onPlay: { store.send(.view(.playTapped)) },
                    onPause: { store.send(.view(.pauseTapped)) }
                ) {
                    SoundControl(
                        isOn: store.isBackgroundSoundAudible,
                        soundName: store.backgroundSound?.name,
                        onToggle: { store.send(.view(.soundTapped)) },
                        onPick: { store.send(.view(.soundPickerTapped)) }
                    )
                }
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
        .milestone(message: milestoneBinding)
        .toast(message: toastBinding)
        .dialog(store.alert) { store.send(.alert(.presented($0))) }
        .sheet(item: sheetBinding) { sheet in
            switch sheet {
            case .completed:
                SessionCompletedSheet(
                    satisfaction: store.satisfaction,
                    shareCard: ShareCardContent(
                        actualSeconds: store.elapsedSeconds,
                        targetSeconds: store.totalSeconds,
                        goal: store.session.goal
                    ),
                    onSelect: { store.send(.view(.satisfactionTapped($0))) },
                    onShare: { store.send(.view(.shareTapped)) },
                    onFinish: { store.send(.view(.finishTapped)) },
                    onRest: { store.send(.view(.restTapped)) },
                    onFeedback: { store.send(.view(.feedbackTapped)) }
                )
                .interactiveDismissDisabled()
                .background { completedSheetOverlay }
            case .abandonReason:
                AbandonReasonSheet(
                    onSelect: { store.send(.view(.abandonReasonTapped($0))) }
                )
                .presentationDragIndicator(.visible)
            case .soundPicker:
                SoundPickerSheet(
                    backgrounds: store.sounds?.backgrounds ?? [],
                    alarms: store.sounds?.alarms ?? [],
                    selectedBackgroundID: store.isBackgroundSoundAudible ? store.backgroundSound?.id : nil,
                    selectedAlarmID: store.alarmSound?.id,
                    onSelectBackground: { store.send(.view(.backgroundSoundTapped($0))) },
                    onSelectAlarm: { store.send(.view(.alarmSoundTapped($0))) }
                )
                .presentationDragIndicator(.visible)
                .presentationDetents([.medium, .large])
            case .targetPicker:
                TargetPickerSheet(
                    selectedSeconds: store.totalSeconds,
                    minimumSeconds: store.minimumTargetSeconds,
                    onSelect: { store.send(.view(.targetDurationTapped($0))) }
                )
                .presentationDragIndicator(.visible)
            }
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

    /// 응원이 시간이 지나 사라지면 nil이 들어온다.
    private var milestoneBinding: Binding<String?> {
        Binding(
            get: { store.milestone },
            set: { if $0 == nil { store.send(.view(.milestoneDismissed)) } }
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

extension FocusSessionDetailView where CompletedSheetOverlay == EmptyView {
    public init(store: StoreOf<FocusSessionDetailFeature>) {
        self.init(store: store) { EmptyView() }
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
            $0.resumeFocusSessionUseCase.execute = { _ in .success(nil) }
            $0.changeFocusTargetUseCase.execute = { _, _ in .success(()) }
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(.recorded(accepted: true)) }
            $0.abandonFocusSessionUseCase.execute = { _, _ in .success(()) }
            $0.observeSettingUseCase.execute = { AsyncStream { $0.yield(.default) } }
            $0.fetchFocusSoundsUseCase.execute = {
                .success(
                    FocusSounds(
                        backgrounds: [FocusSound(id: "campfire", name: "Campfire", kind: .background, filePath: "")],
                        alarms: []
                    )
                )
            }
            $0.fetchFocusSoundFileUseCase.execute = { _ in .failure(.notFound) }
            $0.selectFocusSoundUseCase.execute = { _ in .success(()) }
            $0.fetchFocusMilestoneUseCase.execute = { _, minute in
                .success(FocusMilestone(id: "preview", minute: minute, message: "Engine's warming up!"))
            }
            $0.claimReviewPromptUseCase.execute = { _, _ in
                .success(ReviewPromptDecision(verdict: .alreadyPromptedThisVersion, completedSessionCount: 1))
            }
        }
    )
}
