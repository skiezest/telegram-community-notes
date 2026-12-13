import Foundation
import UIKit
import SwiftSignalKit
import Display
import TelegramCore
import TelegramPresentationData
import AccountContext
import ComponentFlow
import TextFormat
import AlertComponent
import AlertMultilineInputFieldComponent

/// Community Notes' English copy. A shipped version moves these into Localizable.strings.
public enum CommunityNotesStrings {
    public static let title = "Readers added context"
    public static let ownTitle = "Your note"
    public static let rate = "Rate it"
    public static let ratedHelpful = "Rated helpful"
    public static let shownToEveryone = "Shown to everyone"
    public static let ratedSomewhat = "Rated somewhat helpful"
    public static let ratedNotHelpful = "Rated not helpful"
    public static func needsRatings(_ count: Int32, of required: Int32) -> String {
        return "\(count) of \(required) ratings"
    }
    public static let shownFooter = "Readers wrote this note, and people who usually disagree rated it helpful. Telegram doesn't write or approve notes."
    public static let topWriter = "Top writer"
    public static func authorRecord(_ author: CommunityNoteMessageAttribute.Author) -> String {
        return "\(author.noteCount) notes, \(author.helpfulPercent)% rated helpful."
    }
    public static let aliasExplanation = "Writers use an alias. Telegram never shows who is behind it, not even to the channel."
    public static let authorNotes = "notes"
    public static let authorHelpful = "rated helpful"
    public static let authorSince = "writing since"
    public static let pendingFooter = "Readers are rating your note. Everyone will see it once people with different points of view find it helpful."

    public static let addContext = "Add Context"
    public static let editNote = "Edit Your Note"
    public static let rateNote = "Rate Context"
    public static let composerText = "Is something missing or misleading? Explain it in plain words, and link a source people can check."
    public static let composerPlaceholder = "Add context and a link to a source"
    public static let submit = "Submit"
    public static let withdraw = "Withdraw"

    public static let ratingTitle = "Is this note helpful?"
    public static let ratingHelpful = "Helpful"
    public static let ratingSomewhat = "Somewhat"
    public static let explainReadersTitle = "Written by readers"
    public static let explainReadersText = "Anyone can add context to a channel post. Telegram doesn't write or approve notes."
    public static let explainAgreeTitle = "Shown when views agree"
    public static let explainAgreeText = "A note appears only when people who usually disagree both rate it helpful."
    public static let explainSourcesTitle = "Backed by sources"
    public static let explainSourcesText = "Notes link to a source, so anyone can check them."
    public static let ratingNotHelpful = "Not helpful"

    public static func ratedLabel(_ rating: CommunityNoteMessageAttribute.Rating) -> String? {
        switch rating {
        case .none:
            return nil
        case .helpful:
            return ratedHelpful
        case .somewhatHelpful:
            return ratedSomewhat
        case .notHelpful:
            return ratedNotHelpful
        }
    }
}

/// Writes or edits your note on a channel post; an emptied edit withdraws it. Built like Add Fact Check.
public func communityNoteComposerController(
    context: AccountContext,
    updatedPresentationData: (initial: PresentationData, signal: Signal<PresentationData, NoError>)? = nil,
    value: String,
    entities: [MessageTextEntity],
    apply: @escaping (String, [MessageTextEntity]) -> Void
) -> ViewController {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let strings = presentationData.strings

    let inputState = AlertMultilineInputFieldComponent.ExternalState()

    let doneIsEnabled: Signal<Bool, NoError>
    if !value.isEmpty {
        doneIsEnabled = .single(true)
    } else {
        doneIsEnabled = inputState.valueSignal
        |> map { value in
            return !value.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var presentImpl: ((ViewController) -> Void)?
    var content: [AnyComponentWithIdentity<AlertComponentEnvironment>] = []
    content.append(AnyComponentWithIdentity(
        id: "title",
        component: AnyComponent(
            AlertTitleComponent(title: value.isEmpty ? CommunityNotesStrings.addContext : CommunityNotesStrings.editNote)
        )
    ))
    content.append(AnyComponentWithIdentity(
        id: "text",
        component: AnyComponent(
            AlertTextComponent(content: .plain(CommunityNotesStrings.composerText))
        )
    ))
    content.append(AnyComponentWithIdentity(
        id: "input",
        component: AnyComponent(
            AlertMultilineInputFieldComponent(
                context: context,
                initialValue: chatInputStateStringWithAppliedEntities(value, entities: entities),
                placeholder: CommunityNotesStrings.composerPlaceholder,
                characterLimit: 280,
                formatMenuAvailability: .available([.bold, .italic]),
                emptyLineHandling: .oneConsecutive,
                isInitiallyFocused: true,
                externalState: inputState,
                present: { c in
                    presentImpl?(c)
                }
            )
        )
    ))

    let doneIsRemove: Signal<Bool, NoError>
    if !value.isEmpty {
        doneIsRemove = inputState.valueSignal
        |> map { value in
            return value.string.isEmpty
        }
        |> distinctUntilChanged
    } else {
        doneIsRemove = .single(false)
    }

    let actionsSignal: Signal<[AlertScreen.Action], NoError> = doneIsRemove
    |> map { doneIsRemove in
        var actions: [AlertScreen.Action] = []
        actions.append(.init(title: strings.Common_Cancel))
        actions.append(
            .init(id: "done", title: doneIsRemove ? CommunityNotesStrings.withdraw : CommunityNotesStrings.submit, type: doneIsRemove ? .defaultDestructive : .default, action: {
                let (text, entities) = inputState.textAndEntities
                // Sources are the point of a note: links typed as plain text become links.
                apply(text, generateTextEntities(text, enabledTypes: [.allUrl], currentEntities: entities))
            }, isEnabled: doneIsEnabled)
        )
        return actions
    }

    let effectiveUpdatedPresentationData: (PresentationData, Signal<PresentationData, NoError>) = updatedPresentationData ?? (presentationData, context.sharedContext.presentationData)
    let alertController = AlertScreen(
        configuration: AlertScreen.Configuration(allowInputInset: true),
        contentSignal: .single(content),
        actionsSignal: actionsSignal,
        updatedPresentationData: effectiveUpdatedPresentationData
    )
    presentImpl = { [weak alertController] c in
        alertController?.present(c, in: .window(.root))
    }
    return alertController
}
