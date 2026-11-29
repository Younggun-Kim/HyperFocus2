import ComposableArchitecture

extension AlertState where Action == FocusSessionDetailFeature.Alert {
    /// 충분히 집중한 뒤 끝내려 할 때. 저장을 먼저 권한다.
    static var wrapUp: Self {
        AlertState {
            TextState("Wrapping up early?")
        } actions: {
            ButtonState(action: .saveTapped) { TextState("Save & Complete") }
            ButtonState(action: .resumeTapped) { TextState("Resume Timer") }
            ButtonState(role: .destructive, action: .discardTapped) { TextState("Delete") }
        }
    }

    /// 시작한 지 얼마 안 돼 끝내려 할 때. 이어 가기를 먼저 권하고, 짧아도 저장할 수 있게 한다.
    static var earlyWrapUp: Self {
        AlertState {
            TextState("Just getting started")
        } actions: {
            ButtonState(action: .resumeTapped) { TextState("Keep going") }
            ButtonState(action: .saveTapped) { TextState("Save it") }
            ButtonState(role: .destructive, action: .discardTapped) { TextState("Discard") }
        } message: {
            TextState("Short sessions count too.\nSave it, or keep going.")
        }
    }
}
