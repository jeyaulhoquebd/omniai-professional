//
//  ContentView.swift
//
//  This file contains the main SwiftUI view for the OmniAI demo application.
//  It manages the chat interface, user input, model selection, and streaming or batch responses
//  from various language model providers including Apple Intelligence, OpenAI, and others.
//

import SwiftUI
import Combine
import FoundationModels

/// Enum to identify the sender of a message in the chat
enum MessageSender { case user, assistant }

/// Represents a chat message with text, sender identity, and optional duration for assistant responses
struct Message: Identifiable {
    let id = UUID()
    let text: String
    let sender: MessageSender
    let duration: Double?  // nil for user messages, time in seconds for assistant messages
    
    /// Initializes a new message instance
    /// - Parameters:
    ///   - text: The content of the message
    ///   - sender: The sender of the message (user or assistant)
    ///   - duration: Optional duration for assistant response time
    init(text: String, sender: MessageSender, duration: Double? = nil) {
        self.text = text
        self.sender = sender
        self.duration = duration
    }
}

/// The primary view displaying the OmniAI chat interface, including message display,
/// input field, and model selection controls.
struct OmniAIDemoView: View {
    @Environment(\.colorScheme) var colorScheme
    
    /// Flag for pro user subscription status (stubbed currently)
    @State private var isProUser: Bool = false  // TODO: Replace with real subscription check
    
    /// Controls presentation of the model picker sheet
    @State private var modelSheetPresented = false
    
    /// ViewModel managing the selected model and available models
    @StateObject var modelPickerVM = ModelPickerViewModel()
    
    /// Session object for interacting with language models
    let session = LanguageModelSession()
    
    /// The current prompt text typed by the user
    @State private var prompt: String = ""
    
    /// The list of chat messages in the conversation
    @State private var messages: [Message] = []
    
    /// Indicates if a response is currently loading
    @State private var isLoading = false
    
    /// Controls presentation of the paywall view
    @State private var showPaywall = false

    /// Tracks the message ID for which the options menu is shown
    @State private var showOptionsMenuMessageID: UUID? = nil
    
    /// Tracks the message ID that was recently copied to clipboard
    @State private var copiedMessageID: UUID? = nil
    
    /// A computed list of available models from the Universal namespace
    var availableModels: [Universal.ModelChoice] {
        Universal.allModels
    }
    
    /// The scrollable chat message area, showing a logo placeholder if empty
    var scroll: some View {
        return VStack {
            if messages.isEmpty {
                Spacer()
                HStack {
                    Spacer()
                    Image("OmniAI")
                        .resizable()
                        .frame(width: 170, height: 50)
                        .opacity(0.20) // Dimmed logo when no messages are present
                    Spacer()
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(messages) { message in
                                MessageBubbleView(
                                    message: message,
                                    copiedMessageID: copiedMessageID,
                                    onCopy: {
                                        // Mark message as copied and reset after 3 seconds
                                        copiedMessageID = message.id
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                            if copiedMessageID == message.id {
                                                copiedMessageID = nil
                                            }
                                        }
                                    },
                                    onShare: {},
                                    onRetry: {
                                        // Retry message by setting prompt to message text
                                        prompt = message.text
                                    },
                                    onOptions: {
                                        // Show options dialog for the selected message
                                        showOptionsMenuMessageID = message.id
                                    }
                                )
                                .id(message.id) // For ScrollViewReader scrolling
                            }
                        }
                        .padding(.trailing, 5)
                        .padding(.top, 8)
                    }
                    .padding(.trailing, -5)
                    // Allow interactive keyboard dismissal when scrolling
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.count) {
                        if let last = messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
        }
    }

    /// The main view body containing the navigation stack, chat messages, input field,
    /// and toolbar for model switching and paywall access.
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                
                scroll
                
                HStack {
                    HStack {
                        // Multi-line text field for user prompt input
                        TextField("Start typing...", text: $prompt, axis: .vertical)
                            .font(.system(size: 15))
                            .textFieldStyle(.plain)
                            .padding(.leading, 10)
                            .onSubmit {
                                // On submit, trigger model-specific streaming call
                                if case .appleIntelligence = modelPickerVM.selectedModel.provider {
                                    Task { try? await AppleIntelligenceStreaming(Prompt: prompt) }
                                } else {
                                    callLLMStreaming()
                                }
                            }
                        
                        Spacer()
                        
                        HStack {
                            Button(action: {
                                // Trigger streaming call based on provider type
                                if case .appleIntelligence = modelPickerVM.selectedModel.provider {
                                    Task { try? await AppleIntelligenceStreaming(Prompt: prompt) }
                                } else {
                                    callLLMStreaming()
                                }
                            }) {
                                VStack {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundStyle(colorScheme == .dark ? .white : .black)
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
            .padding(.bottom, 10)
            .padding(.horizontal, 12)
            .navigationTitle("")
            .toolbar {
                // Toolbar item to present model picker sheet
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
                }
                // Toolbar item to show paywall
                ToolbarItem(placement: .destructiveAction) {
                    Button(action: { showPaywall = true }) {
                        Image(systemName: "infinity")
                            .padding()
                            .foregroundStyle(.primary)
                    }
                }
            }
            // Present paywall sheet when triggered
            .sheet(isPresented: $showPaywall) {
                InApp()
            }
            // Present model picker sheet when triggered
            .sheet(isPresented: $modelSheetPresented) {
                ModelPickerSheet(selectedModel: $modelPickerVM.selectedModel,
                                 availableModels: availableModels,
                                 isPresented: $modelSheetPresented)
            }
            // Confirmation dialog for message options (delete, report, cancel)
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
    
    // MARK: - Apple Intelligence Model Integration
    
    /// This function launches an async batch response for Apple Intelligence models.
    /// It measures the response time, appends the assistant message, and runs on the main actor.
    /// - Parameter Prompt: The user prompt string
    func AppleIntelligenceBatch(Prompt: String) async throws {
        let startTime = Date()
        let response = try await session.respond(to: Prompt)
        let duration = Date().timeIntervalSince(startTime)
        let assistantMessage = Message(text: String(response.content), sender: .assistant, duration: duration)
        await MainActor.run {
            messages.append(assistantMessage)
        }
    }
    
    /// This function launches an async streaming response for Apple Intelligence models.
    /// It updates the assistant message progressively as chunks arrive, then finalizes with duration.
    /// - Parameter Prompt: The user prompt string
    func AppleIntelligenceStreaming(Prompt: String) async throws {
        let startTime = Date()
        let stream = session.streamResponse(to: Prompt)
        var lastMessageIndex: Int? = nil
        
        // Iterate over streaming chunks asynchronously
        for try await part in stream {
            await MainActor.run {
                if let idx = lastMessageIndex, idx < messages.count {
                    // Update the existing assistant message with new chunk content
                    messages[idx] = Message(text: part.content, sender: .assistant, duration: nil)
                } else {
                    // First chunk: append new assistant message
                    messages.append(Message(text: part.content, sender: .assistant, duration: nil))
                    lastMessageIndex = messages.count - 1
                }
            }
        }
        
        // After streaming completes, set duration for the final message
        let duration = Date().timeIntervalSince(startTime)
        await MainActor.run {
            if let idx = lastMessageIndex, idx < messages.count {
                let finalText = messages[idx].text
                messages[idx] = Message(text: finalText, sender: .assistant, duration: duration)
            }
        }
    }

    // MARK: - Batch LLM Call
    
    /// Executes a batch call to the selected language model provider.
    /// Appends user message, clears prompt, performs async call, then appends assistant response.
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
                    text = try await OmniAI.OpenAIBatch(prompt: "\(currentPrompt) in less than 50 words", model: model)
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
    
    // MARK: - Streaming LLM Call
    
    /// Streams a response from the selected language model provider.
    /// Manages cancellation of keyboard, shows user message, and appends incremental assistant messages.
    func callLLMStreaming() {
       
        //Explain the benefits of Artificial Intelligence Development
        guard !prompt.isEmpty else { return }
#if canImport(UIKit)
        // Dismiss keyboard on iOS before starting streaming response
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
                    // Call OpenAI streaming API with chunk handler
                    _ = try await OmniAI.OpenAIStreaming(prompt: "\(currentPrompt) in less than 50 words", model: model) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                // Update the last assistant message with accumulated text
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                // Append first assistant message chunk
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                case .deepSeek(let model):
                    // Call DeepSeek streaming API with chunk handler
                    _ = try await OmniAI.DeepSeekStreaming(prompt: currentPrompt, model: model) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                // Update existing assistant message
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                // Append new assistant message chunk
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                default:
                    // Call OpenRouter streaming API with chunk handler
                    _ = try await OmniAI.OpenRouterStreaming(prompt: currentPrompt, provider: provider) { chunk in
                        accumulatedText += chunk
                        Task { @MainActor in
                            if let last = messages.last, last.sender == .assistant {
                                // Update the existing assistant message with new content
                                messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: nil)
                            } else {
                                // Append first chunk as new assistant message
                                let newMessage = Message(text: chunk, sender: .assistant, duration: nil)
                                messages.append(newMessage)
                            }
                        }
                    }
                }
                // After streaming completes, update the message with duration
                let duration = Date().timeIntervalSince(startTime)
                await MainActor.run {
                    if let last = messages.last, last.sender == .assistant {
                        messages[messages.count - 1] = Message(text: accumulatedText, sender: .assistant, duration: duration)
                    }
                }
            } catch {
                // On error, append an error message from assistant
                let assistantMessage = Message(text: "Error: \(error.localizedDescription)", sender: .assistant, duration: nil)
                await MainActor.run {
                    messages.append(assistantMessage)
                }
            }
        }
        prompt = ""
    }
    
}

/// A view representing a single message bubble in the chat interface.
/// Shows message text, action buttons (copy, share, retry, options), and optionally the response duration.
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
                    .background(message.sender == .user ? Color.userBubbleBackground : Color.assistantBubbleBackground)
                    .foregroundStyle(.primary)
                    .cornerRadius(18)
                    .font(.system(size: 15))
                
                    
                if message.sender == .assistant { Spacer() }
            }
            .padding(.horizontal, 4)
            
            if message.sender == .assistant {
                HStack(spacing: 16) {
                    // Copy button with visual feedback when message is copied
                    Button(action: {
                        onCopy()
                    })  {
                        Image(systemName: copiedMessageID == message.id ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 16).weight(.semibold))
                            .animation(.easeInOut(duration: 0.2), value: copiedMessageID)
                    }
                    .buttonStyle(.borderless)
                    
                    // Share button automatically shares the message text
                    ShareLink(item: message.text) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    
                    // Retry button to resend the message prompt
                    Button(action: {
                        onRetry()
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    
                    // Options button to show additional actions (delete, report)
                    Button(action: {
                        onOptions()
                    }) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16).weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    
                    // Display duration of assistant response if available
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
                .padding(.leading, 10)
            }
        }
    }
}

#Preview {
    OmniAIDemoView()
}

/// Extension to provide custom colors for message bubbles and text field backgrounds
extension Color {
    /// Background color for user message bubbles, adapting to current appearance (dark or light)
    static var userBubbleBackground: Color {
       
            return Color(nsColor: NSColor.gray.withAlphaComponent(0.1))
        
    }
    
    /// Background color for assistant message bubbles (currently clear)
    static var assistantBubbleBackground: Color {
        Color.clear
    }
    
    /// Background color for text fields, adapting to current appearance
    static var textFieldBackground: Color {
       
            return Color(nsColor: NSColor.windowBackgroundColor)
        
    }
}

