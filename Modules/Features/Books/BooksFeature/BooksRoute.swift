import Domain

public enum BooksRoute: Hashable, Identifiable {
    /// The form of a new book made from these recordings.
    case newBook([Recording.ID])
    case details(Book.ID)
    case writing(WritingJob)
    case reader(Book.ID)
    case printing(Book.ID)
    case talking(Book.ID)

    public var id: Self { self }
}
