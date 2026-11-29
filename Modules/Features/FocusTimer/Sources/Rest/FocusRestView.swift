import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

public struct FocusRestView: View {
    @Bindable var store: StoreOf<FocusRestFeature>
    @Environment(\.scenePhase) private var scenePhase

    public init(store: StoreOf<FocusRestFeature>) {
        self.store = store
    }

    public var body: some View {
        AmbientZStack(style: .calmDark) {
            VStack {
                TimerRing(remainingSeconds: store.remainingSeconds, progress: store.progress)
                    .padding(.top, 86)
                Spacer()
                FocusControlBar(
                    isRunning: store.isRunning,
                    onCheck: { store.send(.view(.checkTapped)) },
                    onPlay: { store.send(.view(.playTapped)) },
                    onPause: { store.send(.view(.pauseTapped)) }
                ) {
                    Button {
                        store.send(.view(.skipTapped))
                    } label: {
                        DesignSystemAsset.Assets.icSkip.swiftUIImage
                    }
                    .accessibilityLabel("Skip rest")
                }
                .disabled(store.isBusy)
                .padding(.bottom, 113)
            }
        }
        .task {
            store.send(.view(.task))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.send(.view(.sceneActivated))
            }
        }
        .toast(message: toastBinding)
        .dialog(store.alert) { store.send(.alert(.presented($0))) }
    }

    /// 토스트가 시간이 지나 사라지면 nil이 들어온다.
    private var toastBinding: Binding<String?> {
        Binding(
            get: { store.toast },
            set: { if $0 == nil { store.send(.view(.toastDismissed)) } }
        )
    }
}

#Preview {
    FocusRestView(
        store: Store(
            initialState: FocusRestFeature.State(
                session: FocusSession(id: "preview", goal: "Reading", targetDurationSeconds: 1500, startedAt: .now)
            )
        ) {
            FocusRestFeature()
        } withDependencies: {
            $0.startFocusRestUseCase.execute = { _ in
                .success(FocusRest(id: "rest", targetDurationSeconds: 300, canExtend: true))
            }
            $0.skipFocusRestUseCase.execute = { _ in .success(()) }
            $0.completeFocusRestUseCase.execute = { _, _ in .success(()) }
            $0.extendFocusRestUseCase.execute = { _ in
                .success(FocusRestExtension(targetDurationSeconds: 600, canExtend: false))
            }
        }
    )
}
