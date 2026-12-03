/// 연결 상태의 변화 가운데 끊겼다가 다시 이어진 순간만 골라낸다.
struct ReconnectionDetector {
    private var wasConnected: Bool?

    /// 새 연결 상태를 받아, 직전이 끊김이고 지금 연결됐으면 true를 돌려준다.
    mutating func update(isConnected: Bool) -> Bool {
        let previous = wasConnected
        wasConnected = isConnected
        return previous == false && isConnected
    }
}
