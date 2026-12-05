import SwiftUI
import Combine
import FoundationModels
import GoogleMobileAds

// MARK: - Models and Supporting Types
// Enum to identify if a message was sent by the user or the assistant.
// Model representing a chat message, including text, sender, and optional response duration.
enum MessageSender { case user, assistant }
struct Message: Identifiable {
    let id = UUID()
    let text: String
    let sender: MessageSender
    let duration: Double?
    init(text: String, sender: MessageSender, duration: Double? = nil) {
        self.text = text
        self.sender = sender
        self.duration = duration
    }
}

// MARK: - Main Chat View
// This SwiftUI View provides the primary interface for chatting with various AI models.
struct OmniAIDemoView: View {
    @Environment(\.colorScheme) var colorScheme
    
    // Tracks whether the user is a Pro (subscribed) user.
    @State private var isProUser: Bool = false  // TODO: Replace with real subscription check
    // Controls the presentation of the model picker sheet.
    @State private var modelSheetPresented = false
    // Handles model selection and state.
    @StateObject var modelPickerVM = ModelPickerViewModel()
    // ViewModel for handling rewarded ads and credit balance.
    @StateObject private var rewardedVM = RewardedViewModel()
    // The session object for communicating with the language model.
    let session = LanguageModelSession()
    
    // Current user input in the chat text field.
    @State private var prompt: String = ""
    // List of messages in the current chat session.
    @State private var messages: [Message] = []
    // Indicates if a response is currently loading.
    @State private var isLoading = false
    // Controls the display of the paywall UI.
    @State private var showPaywall = false

    // Holds the message ID for which the options menu is shown.
    @State private var showOptionsMenuMessageID: UUID? = nil
    // Tracks the message (by ID) that was recently copied to the clipboard.
    @State private var copiedMessageID: UUID? = nil
    
    // ViewModel for displaying interstitial ads.
    var interstitialVM = InterstitialViewModel()
    
    // Returns all available model choices for the user to select.
    var availableModels: [Universal.ModelChoice] {
        Universal.allModels
    }

    // Main chat UI layout, including message display, input, and toolbars.
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                
                /*Rewarded Ad + Credits
                HStack(spacing: 18) {
                    Spacer()
                    Image(systemName: "star.circle.fill")
                        .foregroundStyle(.yellow)
                        .font(.title)
                    Text("Credits: \(rewardedVM.credits)")
                        .font(.headline)
                    Spacer()
                    Button(action: {
                        Task {
                            await rewardedVM.loadAd()
                            #if canImport(UIKit)
                            rewardedVM.showAd()
                            #endif
                        }
                    }) {
                        Label("Add Credits", systemImage: "gift.fill")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.blue.opacity(0.18))
                            .cornerRadius(10)
                    }
                    Spacer()
                }
                .padding(.top, 5)
                */
                /*
                HStack{
                    Spacer()
                    let adSize = currentOrientationAnchoredAdaptiveBanner(width: 375)
                    BannerViewContainer(adSize)
                        .frame(width: adSize.size.width, height: adSize.size.height)
                    Spacer()
                }
                */
                // Shows placeholder logo when chat is empty.
                if messages.isEmpty {
                    Spacer()
                    HStack{
                        Spacer()
                        Image("OmniAI")
                            .resizable()
                            .frame(width: 170, height: 50)
                            .opacity(0.20)
                        Spacer()
                    }
                    Spacer()
                }else{
                    // Displays the chat messages with reply, share, copy, and options.
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 8) {
                                ForEach(messages) { message in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            if message.sender == .user { Spacer() }
                                            Text(message.text)
                                                .padding(12)
                                                .background(message.sender == .user ? Color.userBubbleBackground : Color.assistantBubbleBackground)
                                                .foregroundStyle(.primary)
                                                .cornerRadius(18)
                                            if message.sender == .assistant { Spacer() }
                                        }
                                        .padding(.horizontal, 4)
                                        if message.sender == .assistant {
                                            HStack(spacing: 16) {
                                                Button(action: {

                                                    UIPasteboard.general.string = message.text

                                                    copiedMessageID = message.id
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                        if copiedMessageID == message.id {
                                                            copiedMessageID = nil
                                                        }
                                                    }
                                                })  {
                                                    Image(systemName: copiedMessageID == message.id ? "checkmark" : "doc.on.doc")
                                                        .font(.system(size: 16).weight(.semibold))
                                                        .animation(.easeInOut(duration: 0.2), value: copiedMessageID)
                                                }
                                                ShareLink(item: message.text) {
                                                    Image(systemName: "square.and.arrow.up")
                                                        .font(.system(size: 16).weight(.semibold))
                                                }
                                                Button(action: {
                                                    prompt = message.text
                                                }) {
                                                    Image(systemName: "arrow.clockwise")
                                                        .font(.system(size: 16).weight(.semibold))
                                                }
                                                Button(action: {
                                                    showOptionsMenuMessageID = message.id
                                                }) {
                                                    Image(systemName: "ellipsis")
                                                        .font(.system(size: 16).weight(.semibold))
                                                }
                                                if let duration = message.duration {
                                                    Spacer()
                                                    Text("\(String(format: "%.2fs", duration))")
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                            .opacity(0.4)
                                            .foregroundStyle(.primary)
                                            .padding(.vertical, 2)
                                            .padding(.horizontal, 4)
                                            .padding(.leading,10)
                                        }
                                    }
                                    .id(message.id)
                                }
                            }
                            .padding(.trailing,5)
                            .padding(.top, 8)
                        }
                        .padding(.trailing,-5)
                        .scrollDismissesKeyboard(.interactively) // Added per instructions
                        .onChange(of: messages.count) { oldValue, newValue in
                            if let last = messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }
              
                // Input section for typing prompts and sending messages.
                HStack{
                    HStack{
                        TextField("Start typing...", text: $prompt, axis: .vertical)
                            .textFieldStyle(.plain)
                            .padding(.leading,10)
                        
                        Spacer()
                        
                        HStack{
                            /* Batch Responses
                            Button(action: callLLM) {
                                VStack {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundStyle(.primary)
                                        .font(.system(size: 35).weight(.semibold))
                                }
                            }
                            .padding(.trailing,-3)
                            .disabled(isLoading || prompt.isEmpty)
                            */
                            Button(action: {
                                if case .appleIntelligence = modelPickerVM.selectedModel.provider {
                                    Task { try? await AppleIntelligenceStreaming(Prompt: prompt) }
                                } else {
                                    callLLMStreaming()
                                }
                            }) {
                                VStack {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundStyle(colorScheme == .dark  ? .white : .black)
                                        .font(.system(size: 35).weight(.semibold))
                                }
                            }
                            .disabled(isLoading || prompt.isEmpty)
                            .opacity(prompt.isEmpty ? 0.2 : 1)
                            .opacity(isLoading ? 0.2 : 1)
                        }
                    }
                    .padding(6)
                    .background(Color.textFieldBackground)
                    .cornerRadius(30)
                }
               
                
            }
            .padding(.bottom,10)
            .padding(.horizontal,12)
            // Toolbar for switching models and accessing the paywall.
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { modelSheetPresented = true }) {
                        HStack {
                            Text("\(modelPickerVM.selectedModel.displayName)")
                                .font(.system(size: 17).weight(.semibold))
                                .foregroundStyle(.primary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10).weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding()
                    }
                   // .glassEffect()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showPaywall = true }) {
                        Image(systemName: "infinity")
                            .padding()
                            .foregroundStyle(.primary)
                    }
                   // .glassEffect()
                }
            }
           
            // Presents the paywall and model picker sheets.
            .sheet(isPresented: $showPaywall) {
                InApp()
            }
            .sheet(isPresented: $modelSheetPresented) {
                ModelPickerSheet(selectedModel: $modelPickerVM.selectedModel,
                                 availableModels: availableModels,
                                 isPresented: $modelSheetPresented)
              
            }
            // Confirmation dialog for message options (delete/report).
            .confirmationDialog("Options", isPresented: Binding(get: {
                showOptionsMenuMessageID != nil
            }, set: { newValue in
                if !newValue { showOptionsMenuMessageID = nil }
            })) {
                Button("Delete Message", role: .destructive) {
                    if let id = showOptionsMenuMessageID {
                        messages.removeAll { $0.id == id }
                        showOptionsMenuMessageID = nil
                    }
                }
                Button("Report", role: .destructive) {
                    // Placeholder for report action
                    showOptionsMenuMessageID = nil
                }
                Button("Cancel", role: .cancel) {
                    showOptionsMenuMessageID = nil
                }
            }
        }
    }
    
    // Sends a batch request to Apple Intelligence and displays the response.
    func AppleIntelligenceBatch(Prompt: String) async throws {
        let startTime = Date()
        let response = try await session.respond(to: Prompt)
        let duration = Date().timeIntervalSince(startTime)
        let assistantMessage = Message(text: String(response.content), sender: .assistant, duration: duration)
        await MainActor.run {
            messages.append(assistantMessage)
        }
    }
    
    // Streams a response from Apple Intelligence, updating the UI as data arrives.
    func AppleIntelligenceStreaming(Prompt: String) async throws {
        let startTime = Date()
        let stream = session.streamResponse(to: Prompt)
        var lastMessageIndex: Int? = nil
        for try await part in stream {
            await MainActor.run {
                if let idx = lastMessageIndex, idx < messages.count {
                    // Replace the text of the existing assistant message
                    messages[idx] = Message(text: part.content, sender: .assistant, duration: nil)
                } else {
                    // First chunk: insert new assistant message
                    messages.append(Message(text: part.content, sender: .assistant, duration: nil))
                    lastMessageIndex = messages.count - 1
                }
            }
        }
        let duration = Date().timeIntervalSince(startTime)
        await MainActor.run {
            if let idx = lastMessageIndex, idx < messages.count {
                let finalText = messages[idx].text
                messages[idx] = Message(text: finalText, sender: .assistant, duration: duration)
            }
        }
    }
    // Sends a batch request to the selected LLM provider/model.
    func callLLM() {
        guard !prompt.isEmpty else { return }
        let userMessage = Message(text: prompt, sender: .user, duration: nil)
        messages.append(userMessage)
        isLoading = true
        let currentPrompt = prompt
        prompt = ""
        Task {
            defer { isLoading = false }
            do {
                let startTime = Date()
                let provider = modelPickerVM.selectedModel.provider
                var text: String = ""
                switch provider {
                case .openAI(let model):
                    text = try await OmniAI.OpenAIBatch(prompt: currentPrompt, model: model)
                case .deepSeek(let model):
                    text = try await OmniAI.DeepSeekBatch(prompt: currentPrompt, model: model)
                default:
                    text = try await OmniAI.OpenRouterBatch(prompt: currentPrompt, provider: provider)
                }
                let duration = Date().timeIntervalSince(startTime)
                let assistantMessage = Message(text: text, sender: .assistant, duration: duration)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            } catch {
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
    }
    
    // Streams a response from the selected LLM provider/model, updating as data arrives.
    func callLLMStreaming() {
        guard !prompt.isEmpty else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let userMessage = Message(text: prompt, sender: .user, duration: nil)
        messages.append(userMessage)

        if let vc = UIApplication.shared.rootController {
            interstitialVM.showAd(from: vc)
        }
        isLoading = true
        let currentPrompt = prompt
        prompt = ""
        Task {
            defer { isLoading = false }
            do {
                let startTime = Date()
                let provider = modelPickerVM.selectedModel.provider
                var accumulatedText = ""
                switch provider {
                case .openAI(let model):
                    _ = try await OmniAI.OpenAIStreaming(prompt: "\(currentPrompt) in less than 50 words", model: model) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                case .deepSeek(let model):
                    _ = try await OmniAI.DeepSeekStreaming(prompt: currentPrompt, model: model) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                default:
                    _ = try await OmniAI.OpenRouterStreaming(prompt: currentPrompt, provider: provider) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                }
                let duration = Date().timeIntervalSince(startTime)
                await MainActor.run {
                    if let last = messages.last, last.sender == .assistant {
                        messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: duration)
                    }
                }
            } catch {
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
    }
    
}

// Helper extension to access the app's root view controller (for ad presentation).
private extension UIApplication {
    var rootController: UIViewController? {
        if #available(iOS 15, *) {
            return self.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        } else {
            return self.windows.first(where: { $0.isKeyWindow })?.rootViewController
        }
    }
}

// SwiftUI preview for the main chat view.
#Preview {
    OmniAIDemoView()
}

// MARK: - Custom Colors for Chat UI
// Defines bubble and text field backgrounds for light/dark mode.
extension Color {
    static var userBubbleBackground: Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(white: 1.0, alpha: 0.08) : UIColor(.gray.opacity(0.1))
        })
    }
    static var assistantBubbleBackground: Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? .clear : .clear
        })
    }
    static var textFieldBackground: Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(white: 1.0, alpha: 0.08) : UIColor.systemGray6
        })
    }
}
