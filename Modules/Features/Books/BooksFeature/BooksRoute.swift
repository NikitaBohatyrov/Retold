import Domain

public enum BooksRoute: Hashable, Identifiable {
    case book(Book.ID)
    /// The form of a new book made from these recordings.
    case newBook([Recording.ID])
    case details(Book.ID)
    case writing(WritingJob)
    case reader(Book.ID)

    public var id: Self { self }
}
