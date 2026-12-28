import Foundation

/// Why a translation did not come back, as far as it changes what the user can do about it.
public enum TranslationFailure: Error, Equatable, Sendable {
    /// This Mac is not on the internet.
    case offline
    /// The service did not answer in time, or could not be reached.
    case unreachable
    /// The service answered, but not with a translation.
    case refused
    case tooLong

    public init(_ error: any Error) {
        switch (error as? URLError)?.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff: self = .offline
        default: self = .unreachable
        }
    }

    public var messageKey: String {
        switch self {
        case .offline: "translate.error.offline"
        case .unreachable: "translate.error.unreachable"
        case .refused: "translate.error.refused"
        case .tooLong: "translate.error.tooLong"
        }
    }
}
