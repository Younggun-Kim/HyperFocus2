import SwiftUI

/// 끝을 보고하지 못해 기록에 남지 않은 지난 세션을 되찾을지 묻는다.
///
/// 질문보다 "집중한 시간을 알고 있다"는 사실을 먼저 말한다.
struct ClaimPastSessionSheet: View {
    let seconds: Int
    let onSave: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("You focused for \(ReadableDuration.text(seconds: seconds)) last time")
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("We never got to log it. Want it in your record?")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 8) {
                Button(action: onSave) {
                    Text("Add to my log")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button(action: onDismiss) {
                    Text("Let it go")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(24)
    }
}

#Preview("46분") {
    ClaimPastSessionSheet(seconds: 2764, onSave: {}, onDismiss: {})
}

#Preview("1시간 12분") {
    ClaimPastSessionSheet(seconds: 4320, onSave: {}, onDismiss: {})
}
