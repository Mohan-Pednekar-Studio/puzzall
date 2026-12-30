import Messages
import PuzzleCore
import SwiftUI

/// The iMessage app: send a friend a puzzle and play it inside the conversation.
/// It only ever puts a message in the input field; the player presses send.
final class MessagesViewController: MSMessagesAppViewController {
    private let model = MessagesModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        model.expand = { [weak self] in self?.requestPresentationStyle(.expanded) }
        model.insert = { [weak self] match, image in await self?.insert(match, image: image) ?? false }
        let host = UIHostingController(rootView: MessagesRootView(model: model))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        model.open(conversation.selectedMessage?.url, me: conversation.localParticipantIdentifier.uuidString)
        model.isExpanded = presentationStyle == .expanded
    }

    override func didSelect(_ message: MSMessage, conversation: MSConversation) {
        super.didSelect(message, conversation: conversation)
        model.open(message.url, me: conversation.localParticipantIdentifier.uuidString)
    }

    override func willTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        super.willTransition(to: presentationStyle)
        model.isExpanded = presentationStyle == .expanded
    }

    override func didStartSending(_ message: MSMessage, conversation: MSConversation) {
        super.didStartSending(message, conversation: conversation)
        if let url = message.url { model.sent(url) }
    }

    private func insert(_ match: FriendMatch, image: UIImage?) async -> Bool {
        guard let conversation = activeConversation, let url = MatchLink.url(for: match) else { return false }
        // Answering in the same session replaces that bubble; a new puzzle gets its own, and so
        // does a second answer in a group, so it doesn't write over the first.
        let selected = conversation.selectedMessage
        let answers = selected?.url.map { url in
            MatchLink.peek(url) == match.id && MatchLink.responder(url).map { $0 == match.responder } ?? true
        } ?? false
        let message = MSMessage(session: (answers ? selected?.session : nil) ?? MSSession())
        let layout = MSMessageTemplateLayout()
        layout.image = image
        layout.caption = MatchLink.caption(for: match)
        layout.subcaption = MatchLink.subcaption(for: match)
        message.layout = layout
        message.url = url
        message.summaryText = layout.caption
        do {
            try await conversation.insert(message)
        } catch {
            return false
        }
        requestPresentationStyle(.compact)
        return true
    }
}
