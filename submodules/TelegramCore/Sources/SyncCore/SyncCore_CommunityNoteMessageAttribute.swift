import Postbox

/// Context that readers added to a channel post (Community Notes). A note is written by a reader, rated by other
/// readers, and shown under the post once people who usually disagree both rate it helpful.
public final class CommunityNoteMessageAttribute: MessageAttribute, Equatable {
    public enum Status: Int32 {
        /// Readers are still rating it: only its author (and raters) see it.
        case needsRatings = 0
        /// Rated helpful by people with different points of view: shown to everyone.
        case shown = 1
    }

    public enum Rating: Int32 {
        case none = 0
        case helpful = 1
        case somewhatHelpful = 2
        case notHelpful = 3
    }

    /// Who wrote a note, as readers see it: an alias the writer got on joining, never their account. It is fixed, so a
    /// writer builds a record under it, which readers can weigh without knowing who is behind it.
    public struct Author: Equatable {
        /// A made-up name, such as "Calm Otter".
        public let alias: String
        /// The alias's picture: an emoji on one of the peer colours.
        public let emoji: String
        public let colorIndex: Int32
        /// The alias's record: notes written, the share of them rated helpful, and when it started writing.
        public let noteCount: Int32
        public let helpfulPercent: Int32
        public let sinceDate: Int32
        /// Among the writers whose notes are most often rated helpful.
        public let isTopWriter: Bool

        public init(alias: String, emoji: String, colorIndex: Int32, noteCount: Int32, helpfulPercent: Int32, sinceDate: Int32, isTopWriter: Bool) {
            self.alias = alias
            self.emoji = emoji
            self.colorIndex = colorIndex
            self.noteCount = noteCount
            self.helpfulPercent = helpfulPercent
            self.sinceDate = sinceDate
            self.isTopWriter = isTopWriter
        }
    }

    public let text: String
    public let entities: [MessageTextEntity]
    public let status: Status
    /// The note was written on this account.
    public let isOwn: Bool
    /// This account's rating of the note.
    public let rating: Rating
    /// Helpful ratings so far, and how many the note needs (from both sides) to be shown.
    public let helpfulCount: Int32
    public let requiredCount: Int32
    /// The note's writer, by alias (nil while the server has not said).
    public let author: Author?

    public var associatedPeerIds: [PeerId] {
        return []
    }

    public init(text: String, entities: [MessageTextEntity], status: Status, isOwn: Bool, rating: Rating, helpfulCount: Int32, requiredCount: Int32, author: Author? = nil) {
        self.text = text
        self.entities = entities
        self.status = status
        self.isOwn = isOwn
        self.rating = rating
        self.helpfulCount = helpfulCount
        self.requiredCount = requiredCount
        self.author = author
    }

    public init(decoder: PostboxDecoder) {
        self.text = decoder.decodeStringForKey("t", orElse: "")
        self.entities = decoder.decodeObjectArrayWithDecoderForKey("e")
        self.status = Status(rawValue: decoder.decodeInt32ForKey("s", orElse: 0)) ?? .needsRatings
        self.isOwn = decoder.decodeBoolForKey("o", orElse: false)
        self.rating = Rating(rawValue: decoder.decodeInt32ForKey("r", orElse: 0)) ?? .none
        self.helpfulCount = decoder.decodeInt32ForKey("h", orElse: 0)
        self.requiredCount = decoder.decodeInt32ForKey("q", orElse: 0)
        if let alias = decoder.decodeOptionalStringForKey("a.n") {
            self.author = Author(
                alias: alias,
                emoji: decoder.decodeStringForKey("a.e", orElse: ""),
                colorIndex: decoder.decodeInt32ForKey("a.c", orElse: 0),
                noteCount: decoder.decodeInt32ForKey("a.k", orElse: 0),
                helpfulPercent: decoder.decodeInt32ForKey("a.h", orElse: 0),
                sinceDate: decoder.decodeInt32ForKey("a.d", orElse: 0),
                isTopWriter: decoder.decodeBoolForKey("a.t", orElse: false)
            )
        } else {
            self.author = nil
        }
    }

    public func encode(_ encoder: PostboxEncoder) {
        encoder.encodeString(self.text, forKey: "t")
        encoder.encodeObjectArray(self.entities, forKey: "e")
        encoder.encodeInt32(self.status.rawValue, forKey: "s")
        encoder.encodeBool(self.isOwn, forKey: "o")
        encoder.encodeInt32(self.rating.rawValue, forKey: "r")
        encoder.encodeInt32(self.helpfulCount, forKey: "h")
        encoder.encodeInt32(self.requiredCount, forKey: "q")
        if let author = self.author {
            encoder.encodeString(author.alias, forKey: "a.n")
            encoder.encodeString(author.emoji, forKey: "a.e")
            encoder.encodeInt32(author.colorIndex, forKey: "a.c")
            encoder.encodeInt32(author.noteCount, forKey: "a.k")
            encoder.encodeInt32(author.helpfulPercent, forKey: "a.h")
            encoder.encodeInt32(author.sinceDate, forKey: "a.d")
            encoder.encodeBool(author.isTopWriter, forKey: "a.t")
        } else {
            encoder.encodeNil(forKey: "a.n")
        }
    }

    public func withUpdatedRating(_ rating: Rating) -> CommunityNoteMessageAttribute {
        return CommunityNoteMessageAttribute(text: self.text, entities: self.entities, status: self.status, isOwn: self.isOwn, rating: rating, helpfulCount: self.helpfulCount, requiredCount: self.requiredCount, author: self.author)
    }

    public func withUpdatedProgress(helpfulCount: Int32, status: Status) -> CommunityNoteMessageAttribute {
        return CommunityNoteMessageAttribute(text: self.text, entities: self.entities, status: status, isOwn: self.isOwn, rating: self.rating, helpfulCount: helpfulCount, requiredCount: self.requiredCount, author: self.author)
    }

    public static func ==(lhs: CommunityNoteMessageAttribute, rhs: CommunityNoteMessageAttribute) -> Bool {
        return lhs.text == rhs.text && lhs.entities == rhs.entities && lhs.status == rhs.status && lhs.isOwn == rhs.isOwn && lhs.rating == rhs.rating && lhs.helpfulCount == rhs.helpfulCount && lhs.requiredCount == rhs.requiredCount && lhs.author == rhs.author
    }
}
