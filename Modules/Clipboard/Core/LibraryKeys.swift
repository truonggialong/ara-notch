import Foundation

/// The arrow keys in the Library: how far each one moves along the clips as they are laid out.
public enum LibraryKeys {
    /// How many cards stand in a row: as many as fit at their narrowest, as the grid itself counts.
    public static func columns(width: Double, cardWidth: Double, spacing: Double) -> Int {
        guard cardWidth + spacing > 0, width.isFinite else { return 1 }
        return max(1, Int((width + spacing) / (cardWidth + spacing)))
    }

    /// - Parameter columns: 1 for the list, where left and right do nothing.
    /// - Returns: how many clips to move by, or nil when the key is not one of the Library's.
    public static func step(keyCode: UInt16, columns: Int) -> Int? {
        switch keyCode {
        case 125: columns
        case 126: -columns
        case 124: columns > 1 ? 1 : nil
        case 123: columns > 1 ? -1 : nil
        default: nil
        }
    }
}
