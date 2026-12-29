import Domain

/// A piece of writing the reader asked for.
public enum WritingJob: Hashable {
    case add([Recording.ID], to: Book.ID)
    case retell(Act.ID, of: Book.ID, in: Tone)

    var bookID: Book.ID {
        switch self {
        case .add(_, let book), .retell(_, let book, _): book
        }
    }
}
