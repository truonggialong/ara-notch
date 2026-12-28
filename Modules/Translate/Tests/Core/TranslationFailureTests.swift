import Foundation
import Testing
@testable import TranslateCore

@Suite struct TranslationFailureTests {
    @Test func noInternetIsToldApartFromAServiceThatDoesNotAnswer() {
        #expect(TranslationFailure(URLError(.notConnectedToInternet)) == .offline)
        #expect(TranslationFailure(URLError(.networkConnectionLost)) == .offline)
        #expect(TranslationFailure(URLError(.timedOut)) == .unreachable)
        #expect(TranslationFailure(URLError(.cannotFindHost)) == .unreachable)
    }

    @Test func eachSaysSomethingOfItsOwn() {
        let all: [TranslationFailure] = [.offline, .unreachable, .refused, .tooLong]
        #expect(Set(all.map(\.messageKey)).count == all.count)
    }
}
