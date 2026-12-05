import SwiftUI
import Combine

/// Enum representing the sender of a message: either the user or the assistant.
enum MessageSender { case user, assistant }

/// Represents a chat message with text, sender, and an optional duration.
/// - `text`: The content of the message.
/// - `sender`: Who sent the message (user or assistant).
/// - `duration`: The time taken to generate the assistant's message (nil for user messages).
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

/// Main chat interface view showcasing conversation with AI models, input field, and model selection.
struct OmniAIDemoView: View {
    @Environment(\.colorScheme) var colorScheme
    
    /// Tracks if the user is a pro subscriber (currently placeholder).
    @State private var isProUser: Bool = false  // TODO: Replace with real subscription check
    
    /// Controls presentation of the model picker sheet.
    @State private var modelSheetPresented = false
    
    /// ViewModel managing the selected model and available models.
    @StateObject var modelPickerVM = ModelPickerViewModel()
    
    /// Holds the current input prompt text.
    @State private var prompt: String = ""
    
    /// Array of all chat messages displayed.
    @State private var messages: [Message] = []
    
    /// Indicates if a message generation call is in progress.
    @State private var isLoading = false
    
    /// Controls presentation of the paywall screen.
    @State private var showPaywall = false

    /// Stores the message ID for which the options menu is currently shown.
    @State private var showOptionsMenuMessageID: UUID? = nil
    
    /// Stores the message ID of the message that was recently copied.
    @State private var copiedMessageID: UUID? = nil
    
    /// Computed property returning all available AI models.
    var availableModels: [Universal.ModelChoice] {
        Universal.allModels
    }
    
    /// The scrollable list of messages, or a placeholder if empty.
    var scroll: some View {
        
        // Displays conversation messages or an empty state placeholder image.
        return VStack{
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
                // ScrollView with scroll-to-latest-message support.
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
                    .scrollDismissesKeyboard(.interactively) // Dismiss keyboard when scrolling
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
          
        }
        
    }

    /// The main body containing navigation, message list, input area, toolbars, and modal sheets.
    var body: some View {
        // NavigationStack provides the navigation context for the view.
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                
                // The chat messages scroll view or placeholder.
                scroll
                
                // Input field and send button.
                HStack{
                    TextField("Start typing...", text: $prompt, axis: .vertical)
                        .font(.system(size: 14).weight(.regular))
                        .textFieldStyle(.plain)
                        .frame(height: 40)
                        .cornerRadius(99)
                    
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
                        Button(action: callLLMStreaming) {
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
                .padding(.bottom,-30)
                .padding(.horizontal,15)
                
                .ignoresSafeArea(.all)
                
            }
            // Navigation bar title hidden.
            .navigationTitle("")
            
            // Toolbars for model selection and paywall access.
            .toolbar {
                
                // Leading toolbar item: Model picker button.
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: { modelSheetPresented = true }) {
                        HStack {
                            Text("\(modelPickerVM.selectedModel.displayName)")
                                .font(.system(size: 14).weight(.semibold))
                                .foregroundStyle(.primary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 7).weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                       
                    }
                }
                
                // Trailing toolbar item: Button to show paywall.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showPaywall = true }) {
                        Image(systemName: "infinity")
                            .font(.system(size: 14).weight(.semibold))
                            .padding()
                            .foregroundStyle(.primary)
                    }
                }
                
            }
           
            // Sheet presenting the paywall view.
            .sheet(isPresented: $showPaywall) {
                InApp()
            }
            
            // Sheet presenting the model picker.
            .sheet(isPresented: $modelSheetPresented) {
                ModelPickerSheet(selectedModel: $modelPickerVM.selectedModel,
                                 availableModels: availableModels,
                                 isPresented: $modelSheetPresented)
              
            }
            
            // Confirmation dialog showing options for a message (delete/report/cancel).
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
        ._statusBarHidden()
    }
    
    /// Sends the prompt as a batch request to the selected AI model and appends the response message.
    /// This uses a non-streaming approach.
    func callLLM() {
        guard !prompt.isEmpty else { return }
        
        // Add user's message to chat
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
                
                // Call appropriate batch API for the selected provider and model.
                switch provider {
                case .openAI(let model):
                    text = try await OmniAI.OpenAIBatch(prompt: currentPrompt, model: model)
                case .deepSeek(let model):
                    text = try await OmniAI.DeepSeekBatch(prompt: currentPrompt, model: model)
                default:
                    text = try await OmniAI.OpenRouterBatch(prompt: currentPrompt, provider: provider)
                }
                
                let duration = Date().timeIntervalSince(startTime)
                
                // Append assistant's response with duration.
                let assistantMessage = Message(text: text, sender: .assistant, duration: duration)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            } catch {
                // Append error message if call fails.
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
    }
    
    /// Sends the prompt specifically using OpenAI GPT-4.1 Nano model in batch mode.
    /// This is a specialized helper function.
    func callLLMOpeAI41Nano() {
        guard !prompt.isEmpty else { return }
        
        // Add user's message to chat
        let userMessage = Message(text: prompt, sender: .user, duration: nil)
        messages.append(userMessage)
        
        isLoading = true
        let currentPrompt = prompt
        prompt = ""
        
        Task {
            defer { isLoading = false }
            do {
                let startTime = Date()
                
                // Use GPT-4.1 Nano model explicitly.
                let model = OmniAI.OpenAIModel.gpt41Nano
                let text = try await OmniAI.OpenAIBatch(prompt: currentPrompt, model: model)
                
                let duration = Date().timeIntervalSince(startTime)
                
                // Append assistant's response with duration.
                let assistantMessage = Message(text: text, sender: .assistant, duration: duration)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            } catch {
                // Append error message if call fails.
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
    }
    
    /// Sends the prompt to the selected AI model using streaming API and appends the response in real-time.
    func callLLMStreaming() {
        guard !prompt.isEmpty else { return }
        
        // Add user's message to chat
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
                
                // Call streaming API based on provider, update messages live.
                switch provider {
                case .openAI(let model):
                    _ = try await OmniAI.OpenAIStreaming(prompt: "\(currentPrompt) in less than 30 words.", model: model) { chunk in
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
                
                // Update final assistant message with total duration.
                await MainActor.run {
                    if let last = messages.last, last.sender == .assistant {
                        messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: duration)
                    }
                }
            } catch {
                // Append error message if call fails.
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
    }
}

/// View displaying a single chat message bubble with copy, share, retry, and options controls.
/// Shows message text, alignment based on sender, and duration for assistant messages.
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
                    .background(message.sender == .user ? .white.opacity(0.2) : .clear)
                    .foregroundStyle(.primary)
                    .cornerRadius(18)
                    .font(.system(size: 13))
                if message.sender == .assistant { Spacer() }
            }
            .padding(.horizontal, 4)
            
            // Assistant message controls: copy, share, retry, options, and duration display.
            if message.sender == .assistant {
                HStack(spacing: 16) {
                    Button(action: {
                        onCopy()
                    })  {
                        Image(systemName: copiedMessageID == message.id ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 14).weight(.semibold))
                            .animation(.easeInOut(duration: 0.2), value: copiedMessageID)
                    }
                    .buttonStyle(.borderless)
                    ShareLink(item: message.text) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    Button(action: {
                        onRetry()
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    Button(action: {
                        onOptions()
                    }) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    if let duration = message.duration {
                        Spacer()
                        Text("\(String(format: "%.2fs", duration))")
                            .font(.system(size: 10).weight(.semibold))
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

/// Preview of the main chat interface view.
#Preview {
    OmniAIDemoView()
}
