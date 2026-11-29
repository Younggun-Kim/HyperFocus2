/// 집중하는 동안 트는 배경음이나, 시간이 다 됐을 때 울리는 알람.
public struct FocusSound: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case background
        case alarm
    }

    public var id: String
    public var name: String
    /// 어떤 소리인지 한 줄로 적은 설명. 없으면 빈 문자열이다.
    public var detail: String
    public var kind: Kind
    /// 서버에 있는 소리 파일의 경로
    public var filePath: String

    public init(id: String, name: String, detail: String = "", kind: Kind, filePath: String) {
        self.id = id
        self.name = name
        self.detail = detail
        self.kind = kind
        self.filePath = filePath
    }
}

/// 서버가 내려준, 고를 수 있는 소리 목록.
public struct FocusSoundCatalog: Sendable, Equatable {
    public var backgrounds: [FocusSound]
    public var alarms: [FocusSound]

    public init(backgrounds: [FocusSound], alarms: [FocusSound]) {
        self.backgrounds = backgrounds
        self.alarms = alarms
    }
}

/// 사용자가 마지막으로 고른 소리. 고른 적이 없으면 nil이다.
public struct FocusSoundSelection: Sendable, Equatable {
    public var backgroundID: FocusSound.ID?
    public var alarmID: FocusSound.ID?

    public init(backgroundID: FocusSound.ID? = nil, alarmID: FocusSound.ID? = nil) {
        self.backgroundID = backgroundID
        self.alarmID = alarmID
    }
}

/// 고를 수 있는 소리와, 지금 쓸 소리.
public struct FocusSounds: Sendable, Equatable {
    public var backgrounds: [FocusSound]
    public var alarms: [FocusSound]
    /// 목록이 비어 있으면 없다.
    public var selectedBackground: FocusSound?
    /// 목록이 비어 있으면 없다.
    public var selectedAlarm: FocusSound?

    public init(
        backgrounds: [FocusSound],
        alarms: [FocusSound],
        selectedBackground: FocusSound? = nil,
        selectedAlarm: FocusSound? = nil
    ) {
        self.backgrounds = backgrounds
        self.alarms = alarms
        self.selectedBackground = selectedBackground
        self.selectedAlarm = selectedAlarm
    }
}

extension FocusSounds {
    /// 고른 소리가 목록에 있으면 그것을, 없으면 목록의 첫 소리를 쓴다.
    /// 서버가 목록에서 뺀 소리를 붙들고 있으면 소리가 계속 나지 않는다.
    public init(catalog: FocusSoundCatalog, selection: FocusSoundSelection) {
        self.init(
            backgrounds: catalog.backgrounds,
            alarms: catalog.alarms,
            selectedBackground: catalog.backgrounds.first { $0.id == selection.backgroundID }
                ?? catalog.backgrounds.first,
            selectedAlarm: catalog.alarms.first { $0.id == selection.alarmID } ?? catalog.alarms.first
        )
    }
}
