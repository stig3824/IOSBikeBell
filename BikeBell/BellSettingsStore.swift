import Foundation

final class BellSettingsStore {
    static let shared = BellSettingsStore()
    private let currentBellTypeKey = "currentBellType"
    
    var currentBellType: BellType {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: currentBellTypeKey),
                  let bellType = BellType(rawValue: rawValue) else {
                return .regular
            }
            return bellType
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: currentBellTypeKey)
        }
    }
    
    private init() { }
}
