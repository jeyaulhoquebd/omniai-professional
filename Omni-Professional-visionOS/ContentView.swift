import SwiftUI
import Combine
import FoundationModels

// Enum representing who sent a message, user or assistant
enum MessageSender { case user, assistant }

// Struct representing a chat message with text, sender, and optional duration
struct Message: Identifiable {
    let id = UUID()
    let text: String
    let sender: MessageSender
    let duration: Double?  // nil for user messages, time in seconds for assistant messages
    init(text: String, sender: MessageSender, duration: Double? = nil) {
        self.text = text
        self.sender = sender
        self.duration = duration
    }
}

// Main chat UI view for interacting with language models (LLMs)
struct OmniAIDemoView: View {
    @Environment(\.colorScheme) var colorScheme
    
    @State private var isProUser: Bool = false  // Tracks subscription status (placeholder)
    @State private var modelSheetPresented = false  // Tracks model picker sheet presentation
    @StateObject var modelPickerVM = ModelPickerViewModel()  // Holds model picker state
    
    let session = LanguageModelSession()
    
    @State private var prompt: String = ""  // Current user input prompt
    @State private var messages: [Message] = []  // Array of chat messages
    @State private var isLoading = false  // Tracks if a response is loading
    @State private var showPaywall = false  // Controls paywall sheet presentation

    @State private var showOptionsMenuMessageID: UUID? = nil  // Tracks which message options menu is shown
    @State private var copiedMessageID: UUID? = nil  // Tracks which message was copied
    
    // List of available language model choices
    var availableModels: [Universal.ModelChoice] {
        Universal.allModels
    }
    
    // The scrolling view area displaying chat messages or placeholder if empty
    var scroll: some View {
        
        return VStack{
            if messages.isEmpty {
                // Show a placeholder OmniAI image when no messages exist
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
                // ScrollView with LazyVStack displaying each message bubble
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(messages) { message in
                                MessageBubbleView(
                                    message: message,
                                    copiedMessageID: copiedMessageID,
                                    onCopy: {
                                        copiedMessageID = message.id
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                            if copiedMessageID == message.id {
                                                copiedMessageID = nil
                                            }
                                        }
                                    },
                                    onShare: {},
                                    onRetry: {
                                        prompt = message.text
                                    },
                                    onOptions: {
                                        showOptionsMenuMessageID = message.id
                                    }
                                )
                                .id(message.id)
                            }
                        }
                        .padding(.trailing,5)
                        .padding(.top, 8)
                    }
                    .padding(.trailing,-5)
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
          
        }
        
    }

    // Main body layout with navigation and chat UI components
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                
                scroll
                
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
                            // Send button triggers streaming or Apple Intelligence based on model provider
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
                            .buttonStyle(.borderless)
                            .disabled(isLoading || prompt.isEmpty)
                            .opacity(prompt.isEmpty ? 0.2 : 1)
                            .opacity(isLoading ? 0.2 : 1)
                        }
                    }
                    .padding(6)
                    .background(.gray.opacity(0.1))
                    .cornerRadius(30)
                }
                
            }
            .padding(.bottom,10)
            .padding(.horizontal,12)
            .navigationTitle("")
            .toolbar {
                // Model picker button to open the model selection sheet
                ToolbarItem(placement: .navigation) {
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
                // Paywall button to open subscription/in-app purchase screen
                ToolbarItem(placement: .destructiveAction) {
                    Button(action: { showPaywall = true }) {
                        Image(systemName: "infinity")
                            .padding()
                            .foregroundStyle(.primary)
                    }
                    
                   // .glassEffect()
                }
            }
           
            .sheet(isPresented: $showPaywall) {
                InApp()
            }
            .sheet(isPresented: $modelSheetPresented) {
                ModelPickerSheet(selectedModel: $modelPickerVM.selectedModel,
                                 availableModels: availableModels,
                                 isPresented: $modelSheetPresented)
              
            }
            // Confirmation dialog presenting message options such as delete or report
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
    
    // Sends a complete Apple Intelligence batch request and appends assistant message with duration
    func AppleIntelligenceBatch(Prompt: String) async throws {
        let startTime = Date()
        let response = try await session.respond(to: Prompt)
        let duration = Date().timeIntervalSince(startTime)
        let assistantMessage = Message(text: String(response.content), sender: .assistant, duration: duration)
        await MainActor.run {
            messages.append(assistantMessage)
        }
    }
    
    // Streams Apple Intelligence response and updates assistant message incrementally, then adds duration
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
    // Sends a batch request to the selected provider and appends assistant response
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
                    text = try await OmniAI.OpenAIBatch(prompt: "\(currentPrompt) in less than 40 words", model: model)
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
    
    // Sends streaming request to selected provider and progressively updates the assistant message
    func callLLMStreaming() {
        guard !prompt.isEmpty else { return }
#if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
#endif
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
                var accumulatedText = ""
                switch provider {
                case .openAI(let model):
                    _ = try await OmniAI.OpenAIStreaming(prompt: "\(currentPrompt) in less than 40 words", model: model) { chunk in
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

// View displaying a single message bubble with user/assistant styling and action buttons
private struct MessageBubbleView: View {
    let message: Message
    let copiedMessageID: UUID?
    let onCopy: () -> Void
    let onShare: () -> Void
    let onRetry: () -> Void
    let onOptions: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if message.sender == .user { Spacer() }
                Text(message.text)
                    .padding(12)
                    .background(message.sender == .user ? Color.white.opacity(0.2): Color.clear)
                    .foregroundStyle(.primary)
                    .cornerRadius(18)
                if message.sender == .assistant { Spacer() }
            }
            .padding(.horizontal, 4)
            if message.sender == .assistant {
                HStack(spacing: 16) {
                    Button(action: {
                        onCopy()
                    })  {
                        Image(systemName: copiedMessageID == message.id ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 16).weight(.semibold))
                            .animation(.easeInOut(duration: 0.2), value: copiedMessageID)
                    }
                    .buttonStyle(.borderless)
                    ShareLink(item: message.text) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    Button(action: {
                        onRetry()
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    Button(action: {
                        onOptions()
                    }) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    if let duration = message.duration {
                        Spacer()
                        Text("\(String(format: "%.2fs", duration))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
                .padding(.vertical, 2)
                .padding(.horizontal, 4)
                .padding(.leading,10)
            }
        }
    }
}

// Preview provider showing the main chat UI in Xcode canvas or SwiftUI previews
#Preview {
    OmniAIDemoView()
}

