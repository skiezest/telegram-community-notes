import Foundation
import Postbox
import SwiftSignalKit

/// Helpful ratings a note needs, from readers on both sides, before it is shown to everyone.
public let communityNoteRequiredRatings: Int32 = 20

// Community Notes, client side. The server half is not part of this concept: there, `addCommunityNote` and
// `rateCommunityNote` would be requests (messages.addNote / messages.rateNote), and the server would push the
// attribute's status and counts with the post, as it does for fact checks. Here they update the local message.

func _internal_updateCommunityNote(postbox: Postbox, messageId: EngineMessage.Id, _ f: @escaping (CommunityNoteMessageAttribute?) -> CommunityNoteMessageAttribute?) -> Signal<Never, NoError> {
    return postbox.transaction { transaction -> Void in
        transaction.updateMessage(messageId, update: { currentMessage in
            let current = currentMessage.attributes.first(where: { $0 is CommunityNoteMessageAttribute }) as? CommunityNoteMessageAttribute
            let updated = f(current)
            if updated == current {
                return .skip
            }
            let storeForwardInfo = currentMessage.forwardInfo.flatMap(StoreMessageForwardInfo.init)
            var attributes = currentMessage.attributes.filter { !($0 is CommunityNoteMessageAttribute) }
            if let updated {
                attributes.append(updated)
            }
            return .update(StoreMessage(id: currentMessage.id, customStableId: nil, globallyUniqueId: currentMessage.globallyUniqueId, groupingKey: currentMessage.groupingKey, threadId: currentMessage.threadId, timestamp: currentMessage.timestamp, flags: StoreMessageFlags(currentMessage.flags), tags: currentMessage.tags, globalTags: currentMessage.globalTags, localTags: currentMessage.localTags, forwardInfo: storeForwardInfo, authorId: currentMessage.author?.id, text: currentMessage.text, attributes: attributes, media: currentMessage.media))
        })
    }
    |> ignoreValues
}

func _internal_addCommunityNote(postbox: Postbox, messageId: EngineMessage.Id, text: String, entities: [MessageTextEntity]) -> Signal<Never, NoError> {
    return _internal_updateCommunityNote(postbox: postbox, messageId: messageId, { current in
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // An empty edit withdraws your own note; someone else's stays.
            return (current?.isOwn ?? true) ? nil : current
        }
        if let current, current.isOwn {
            return CommunityNoteMessageAttribute(text: text, entities: entities, status: current.status, isOwn: true, rating: current.rating, helpfulCount: current.helpfulCount, requiredCount: current.requiredCount, author: current.author)
        }
        return CommunityNoteMessageAttribute(text: text, entities: entities, status: .needsRatings, isOwn: true, rating: .none, helpfulCount: 0, requiredCount: communityNoteRequiredRatings)
    })
}

func _internal_rateCommunityNote(postbox: Postbox, messageId: EngineMessage.Id, rating: CommunityNoteMessageAttribute.Rating) -> Signal<Never, NoError> {
    return _internal_updateCommunityNote(postbox: postbox, messageId: messageId, { current in
        return current?.withUpdatedRating(rating)
    })
}

public extension TelegramEngine.Messages {
    func addCommunityNote(messageId: EngineMessage.Id, text: String, entities: [MessageTextEntity]) -> Signal<Never, NoError> {
        return _internal_addCommunityNote(postbox: self.account.postbox, messageId: messageId, text: text, entities: entities)
    }

    func rateCommunityNote(messageId: EngineMessage.Id, rating: CommunityNoteMessageAttribute.Rating) -> Signal<Never, NoError> {
        return _internal_rateCommunityNote(postbox: self.account.postbox, messageId: messageId, rating: rating)
    }

    /// Sets a post's note directly: how notes arrive from the server, and how a demo seeds them.
    func updateCommunityNote(messageId: EngineMessage.Id, _ f: @escaping (CommunityNoteMessageAttribute?) -> CommunityNoteMessageAttribute?) -> Signal<Never, NoError> {
        return _internal_updateCommunityNote(postbox: self.account.postbox, messageId: messageId, f)
    }
}
