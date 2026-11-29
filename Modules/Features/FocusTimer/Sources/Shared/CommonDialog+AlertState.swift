import ComposableArchitecture
import DesignSystem
import SwiftUI

extension CommonDialog {
    /// Reducer가 가진 `AlertState`를 다이얼로그로 그린다.
    ///
    /// 첫 버튼을 권하는 선택으로 보고 강조한다. `destructive` 역할은 되돌릴 수 없는 선택으로 그린다.
    /// - Parameter send: 누른 버튼의 액션을 받는다. 액션이 없는 버튼이면 nil이 온다.
    init<Action>(_ alert: AlertState<Action>, send: @escaping (Action?) -> Void) {
        self.init(
            title: String(state: alert.title),
            message: alert.message.map { String(state: $0) },
            buttons: alert.buttons.enumerated().map { index, button in
                Button(
                    id: index,
                    title: String(state: button.label),
                    style: button.role == .destructive ? .destructive : index == 0 ? .primary : .secondary,
                    action: { button.withAction(send) }
                )
            }
        )
    }
}

extension View {
    /// 시스템 알림 대신 다이얼로그로 띄운다. 상태와 액션은 `.alert`를 쓸 때와 같다.
    ///
    /// 버튼을 누르면 `send`로 액션을 보낸다. Reducer의 `ifLet`이 그 액션을 받고 알림 상태를 지운다.
    func dialog<Action>(_ alert: AlertState<Action>?, send: @escaping (Action) -> Void) -> some View {
        dialog(
            alert.map { alert in
                CommonDialog(alert) { action in
                    if let action {
                        send(action)
                    }
                }
            }
        )
    }
}
