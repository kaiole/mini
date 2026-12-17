/// Decides when a confirmation by Return is given: on the release of a press that began after
/// the confirmation was asked for. A key held since the result was chosen, and its repeats,
/// never confirm. See docs/spec/system.md#mini-asks-macos-acts.
public struct ReturnConfirmation: Sendable {
    public enum Key: Sendable {
        case returnDown(isRepeat: Bool)
        case returnUp
    }

    private var waitingForRelease: Bool
    private var pressed = false

    /// returnHeld: Return is down as the confirmation is asked for.
    public init(returnHeld: Bool) {
        waitingForRelease = returnHeld
    }

    /// Whether this key confirms.
    public mutating func handle(_ key: Key) -> Bool {
        switch key {
        case .returnDown(let isRepeat):
            if !isRepeat && !waitingForRelease { pressed = true }
            return false
        case .returnUp:
            if pressed { return true }
            waitingForRelease = false
            return false
        }
    }
}
