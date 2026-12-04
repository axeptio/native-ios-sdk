import AxeptioSDK

enum ActionType {
    case openMainFlow
    case openCookieFlow
    case openPermissionsFlow
    case openCookieChoicesOnly

    var entryPoint: RootEntryPointType {
        switch self {
        case .openMainFlow: .all
        case .openCookieFlow: .cookieAndAttOnly
        case .openPermissionsFlow: .permissionsOnly
        case .openCookieChoicesOnly: .cookieOnly
        }
    }

    var title: String {
        switch self {
        case .openMainFlow: "Open main flow"
        case .openCookieFlow: "Open Cookie flow"
        case .openPermissionsFlow: "Open Permissions flow"
        case .openCookieChoicesOnly: "Open cookie choices only"
        }
    }

    var subtitle: String {
        switch self {
        case .openMainFlow: "Cookie → ATT → Permissions"
        case .openCookieFlow: "Cookie → ATT"
        case .openPermissionsFlow: "Permissions only"
        case .openCookieChoicesOnly: "Cookie only, never ATT"
        }
    }
}
