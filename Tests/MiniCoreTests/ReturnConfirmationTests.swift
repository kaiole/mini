import Testing
@testable import MiniCore

/// Which keys of the sequence confirm.
private func confirmations(returnHeld: Bool, _ keys: [ReturnConfirmation.Key]) -> [Bool] {
    var confirmation = ReturnConfirmation(returnHeld: returnHeld)
    return keys.map { confirmation.handle($0) }
}

@Suite struct ConfirmationTests {
    @Test func theReturnThatChoseTheResultNeverConfirms() {
        #expect(confirmations(returnHeld: true, [.returnDown(isRepeat: true), .returnDown(isRepeat: true), .returnUp])
            == [false, false, false])
    }

    @Test func aFreshPressConfirmsOnRelease() {
        #expect(confirmations(returnHeld: true, [.returnUp, .returnDown(isRepeat: false), .returnUp])
            == [false, false, true])
    }

    @Test func aPressBeforeTheReleaseDoesNotCount() {
        // A key-down with no release since the result was chosen, as after a lost key-up.
        #expect(confirmations(returnHeld: true, [.returnDown(isRepeat: false), .returnUp,
                                                 .returnDown(isRepeat: false), .returnUp])
            == [false, false, false, true])
    }

    @Test func chosenByMouseNeedsOnePress() {
        #expect(confirmations(returnHeld: false, [.returnUp, .returnDown(isRepeat: false), .returnUp])
            == [false, false, true])
    }
}
