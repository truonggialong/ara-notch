import Foundation

/// Which picture to read the text of next. A picture is offered once while the app runs: when
/// what was read cannot be written down, the history still lists it as unread, and it would
/// otherwise come up again at once, for ever.
public struct ImageTextQueue: Sendable {
    private var tried: Set<Int64> = []

    public init() {}

    /// The newest unread picture not offered before.
    /// - Parameter unread: the newest unread pictures, at most as many as asked for.
    public mutating func next(unread: (_ limit: Int) throws -> [ClipItem]) -> ClipItem? {
        // One more than were tried always holds a new one, if there is one.
        guard let item = try? unread(tried.count + 1).first(where: { !tried.contains($0.id) }) else { return nil }
        tried.insert(item.id)
        return item
    }
}
