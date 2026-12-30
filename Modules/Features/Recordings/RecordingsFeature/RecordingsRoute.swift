import Domain

public enum RecordingsRoute: Hashable, Identifiable {
    case detail(Recording.ID)
    case recorder

    public var id: Self { self }
}
