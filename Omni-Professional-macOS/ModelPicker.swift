//
//  ModelPicker.swift
//
//  This file contains the UI and logic for selecting AI models within the app.
//  It includes filtering logic based on geographic region and feature availability,
//  a SwiftUI view for presenting selectable models, and persistence of the selected model.
//

import SwiftUI
import Combine
import FoundationModels

// MARK: - OpenAIModel Enum

/// Enum representing OpenAI model variants.
/// This should match the provider/variant scheme used elsewhere in your codebase.
enum OpenAIModel: String {
    case gpt5 = "gpt-5"
    case gpt5Mini = "gpt-5-mini"
    case gpt5Nano = "gpt-5-nano"
    case gpt5ChatLatest = "gpt-5-chat-latest"
    case gpt41 = "gpt-4.1"
    case gpt41Mini = "gpt-4.1-mini"
    case gpt41Nano = "gpt-4.1-nano"
    case gpt4o = "gpt-4o"
}

// MARK: - Filtering Models

/// Filters the list of available models based on the user's geographic region and Apple Intelligence availability.
/// - Parameter models: The full array of available models.
/// - Returns: A filtered array of models according to restrictions and feature availability.
func filteredModels(_ models: [Universal.ModelChoice]) -> [Universal.ModelChoice] {
    // If user is identified as being in China, Russia, or certain restricted regions,
    // only allow DeepSeek or Qwen models due to API restrictions.
    if isChinaRussia() {
        return models.filter { model in
            let providerName = Universal.providerDisplayName(for: model.provider)
            return providerName == "DeepSeek" || providerName == "Qwen"
        }
    }
    // Otherwise, allow all models except Apple Intelligence models require special availability check.
    return models.filter { model in
        if Universal.providerDisplayName(for: model.provider) == "Apple Intelligence" {
            // Apple Intelligence models are only shown if `hasAppleIntelligence` is true.
            return hasAppleIntelligence
        }
        return true
    }
}

// MARK: - ModelPickerSheet View

/// A SwiftUI sheet view that displays a list of AI models for the user to pick from.
/// It supports filtering, persistent selection, and uses the environment color scheme for styling.
struct ModelPickerSheet: View {
    @Environment(\.colorScheme) private var colorScheme  // Detect current UI color scheme (light/dark)
    
    @Binding var selectedModel: Universal.ModelChoice    // Currently selected model binding
    let availableModels: [Universal.ModelChoice]         // Full list of available models to pick from
    @Binding var isPresented: Bool                        // Controls sheet presentation state
    
    /// Retrieves the previously saved selected model ID from UserDefaults, if any.
    private var persistedSelectedModelID: UUID? {
        if let savedIDString = UserDefaults.standard.string(forKey: "selectedModelID") {
            return UUID(uuidString: savedIDString)
        }
        return nil
    }
    
    var body: some View {

        VStack{
            ZStack{
                HStack{
                    Spacer()
                    Text("Models")
                        .font(.system(size: 20).weight(.bold))
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                    Spacer()
                }
                .padding(.top,17)
                
                HStack{
                    Spacer()
                    Button(action: { self.isPresented = false }) {
                        Image(systemName: "xmark")
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                            .padding()
                    }
                    .buttonStyle(.borderless)
                    .padding(.trailing,10)
                }
                .padding(.top,15)
            }

            // MARK: Model List ScrollView
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(filteredModels(availableModels)) { model in
                        Button {
                            // Update selected model and dismiss sheet
                            selectedModel = model
                            isPresented = false
                        } label: {
                            HStack(alignment: .center, spacing: 4) {
                                Image(Universal.imageName(for: model.provider))
                                    .renderingMode(.original)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 110, height: 110)
                                    .padding(.vertical, 5)
                                    .padding(.leading,-10)
                                   // .foregroundColor(colorScheme == .dark ? .white : .black)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(model.displayName)
                                        .foregroundColor(colorScheme == .dark ? .white : .black)
                                        .font(.system(size: 17).weight(.semibold))
                                    
                                    Text(model.description)
                                        .font(.system(size: 14))
                                        .foregroundColor(colorScheme == .dark ? .white : .black)
                                        .multilineTextAlignment(.leading)
                                        .opacity(0.4)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                                
                                Spacer(minLength: 12)
                                
                                // Check if this model is the one saved persistently
                                let isPersistentlySelected = model.id == persistedSelectedModelID
                                Image(systemName: isPersistentlySelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(colorScheme == .dark ? .white : .black)
                                    .opacity(isPersistentlySelected ? 1 : 0.6)
                                    .font(.title2)
                                    .frame(width: 30, alignment: .trailing)
                            }
                            .padding(4)
                            .padding(.trailing,5)
                        }
                    }
                }
                .padding()
            }
           
        }
        .onAppear {
            // On appearing, load previously saved selection from UserDefaults,
            // and update the binding if it differs from current selection.
            if let savedIDString = UserDefaults.standard.string(forKey: "selectedModelID"),
               let savedID = UUID(uuidString: savedIDString),
               let saved = availableModels.first(where: { $0.id == savedID }) {
                if selectedModel.id != saved.id {
                    selectedModel = saved
                }
            }
        }
    }
}

// MARK: - ViewModel for ModelPicker

/// ObservableObject responsible for managing the selected model state,
/// including loading from and saving to persistent storage (UserDefaults).
class ModelPickerViewModel: ObservableObject {
    @Published var selectedModel: Universal.ModelChoice {
        didSet {
            saveSelectedModel()
        }
    }
    
    private let selectedModelIDKey = "selectedModelID"
    
    init() {
        // Attempt to load saved model ID from UserDefaults and set selectedModel accordingly.
        // If none is saved, default to the first available model.
        if let savedIDString = UserDefaults.standard.string(forKey: selectedModelIDKey),
           let savedID = UUID(uuidString: savedIDString),
           let model = Universal.allModels.first(where: { $0.id == savedID }) {
            self.selectedModel = model
        } else {
            self.selectedModel = Universal.allModels.first!
        }
    }
    
    /// Save the currently selected model's ID to UserDefaults for persistence.
    private func saveSelectedModel() {
        UserDefaults.standard.set(selectedModel.id.uuidString, forKey: selectedModelIDKey)
    }
}

// MARK: - Universal Namespace and Model Definitions

/// Namespace for all universal AI model-related types and static data.
struct Universal {
    // This type is just a namespace for statics.
}

extension Universal {
    /// Represents a single choice of an AI model with id, provider, display name, and description.
    struct ModelChoice: Identifiable, Hashable {
        let id: UUID = UUID()
        let provider: OmniAI.Provider
        let displayName: String
        let description: String
    }

    /// Complete list of all available AI models with their providers and descriptions.
    static let allModels: [ModelChoice] = [
        // OpenAI
        
        .init(provider: .openAI(.gpt5), displayName: "GPT-5", description: "Flagship GPT-5 model with the most advanced reasoning and creativity."),
        .init(provider: .deepSeek(.reasoner), displayName: "DeepSeek Reasoner", description: "Focused on logical reasoning and problem solving."),
        .init(provider: .google(.gemini25Pro), displayName: "Gemini 2.5 Pro", description: "Google's Gemini 2.5 Pro model for advanced AI tasks."),
        .init(provider: .anthropic(.claude4Opus), displayName: "Claude 4 Opus", description: "Claude 4 Opus, Anthropic's powerful model for complex reasoning."),
        .init(provider: .xai(.grok4), displayName: "Grok 4", description: "Grok-4, XAI's advanced reasoning and chat model."),
        .init(provider: .llama(.llama4Maverick), displayName: "Llama 4 Maverick", description: "Llama 4 Maverick with strong multitasking abilities."),
        .init(provider: .qwen(.qwen3_235BA22B), displayName: "Qwen3-235B-A22B", description: "Massive Qwen 3 variant for top-tier performance."),
        .init(provider: .perplexity(.sonarReasoningPro), displayName: "Sonar Reasoning Pro", description: "Pro model optimized for reasoning with Perplexity's Sonar."),
        .init(provider: .appleIntelligence(.foundation), displayName: "Apple Intelligence", description: "Apple Intelligence's foundational Model for Advanced On-Device AI."),
        
        .init(provider: .openAI(.gpt5Mini), displayName: "GPT-5 Mini", description: "Miniature GPT-5 model optimized for efficiency and quick responses."),
        .init(provider: .openAI(.gpt5Nano), displayName: "GPT-5 Nano", description: "Smallest GPT-5 variant for lightweight and fast tasks."),
        .init(provider: .openAI(.gpt41), displayName: "GPT-4.1", description: "Next-gen GPT-4.1 model with improved reasoning and creativity."),
        .init(provider: .openAI(.gpt41Mini), displayName: "GPT-4.1 Mini", description: "Miniature GPT-4.1 offering balanced speed and quality."),
        .init(provider: .openAI(.gpt41Nano), displayName: "GPT-4.1 Nano", description: "Smallest GPT-4.1 model optimized for quick tasks."),
        .init(provider: .openAI(.gpt4o), displayName: "GPT-4o", description: "OpenAI's flagship GPT-4o, most advanced for reasoning, vision, and chat."),
 
        
        // DeepSeek
       
        .init(provider: .deepSeek(.chat), displayName: "DeepSeek Chat", description: "DeepSeek chat model optimized for conversational AI."),
        
        // Google
        
        .init(provider: .google(.gemini25Flash), displayName: "Gemini 2.5 Flash", description: "Fast variant of Gemini 2.5 with reduced latency."),
        .init(provider: .google(.gemini20Flash), displayName: "Gemini 2.0 Flash", description: "Google Gemini 2.0 Flash for quick and efficient responses."),
        .init(provider: .google(.gemini20FlashLite), displayName: "Gemini 2.0 Flash Lite", description: "Lite version of Gemini 2.0 Flash optimized for light tasks."),
        
        // Anthropic
        
        .init(provider: .anthropic(.claude4Sonnet), displayName: "Claude 4 Sonnet", description: "Claude 4 Sonnet optimized for creative text generation."),
        .init(provider: .anthropic(.claude35Haiku), displayName: "Claude 3.5 Haiku", description: "Claude 3.5 Haiku for balanced performance and cost."),
        .init(provider: .anthropic(.claude37Sonnet), displayName: "Claude 3.7 Sonnet", description: "Enhanced Claude 3.7 Sonnet model with improved dialogue."),
        .init(provider: .anthropic(.claude3Opus), displayName: "Claude 3 Opus", description: "Claude 3 Opus designed for reliable assistant tasks."),
        
        // XAI
        
        .init(provider: .xai(.grok3), displayName: "Grok 3", description: "Grok-3 with strong general AI capabilities."),
        .init(provider: .xai(.grok3Mini), displayName: "Grok 3 Mini", description: "Compact Grok-3 model for faster responses."),
        
        // Perplexity
       
        .init(provider: .perplexity(.sonarReasoning), displayName: "Sonar Reasoning", description: "Sonar Reasoning model for complex query handling."),
        .init(provider: .perplexity(.sonarPro), displayName: "Sonar Pro", description: "Pro version with enhanced reasoning speed."),
        .init(provider: .perplexity(.sonar), displayName: "Sonar", description: "Standard Sonar model for general use."),
        
        // Llama
       
        .init(provider: .llama(.llama4Scout), displayName: "Llama 4 Scout", description: "Scout version optimized for agile tasks."),
        .init(provider: .llama(.llama33_70BInstruct), displayName: "Llama 3.3 Instruct", description: "Large Llama instruct model for advanced instructions."),
        .init(provider: .llama(.llama32_3BInstruct), displayName: "Llama: 3 Instruct", description: "Smaller instruct model for efficient task handling."),
        
        // Qwen
       
        .init(provider: .qwen(.qwen25Max), displayName: "Qwen2.5-Max", description: "Qwen 2.5 Max, powerful and versatile."),
        .init(provider: .qwen(.qwen3_32B), displayName: "Qwen3-32B", description: "Qwen 3 with 32 billion parameters for complex tasks."),
        .init(provider: .qwen(.qwen3_30BA3B), displayName: "Qwen3-30B-A3B", description: "Qwen 3 model optimized for balanced speed and accuracy."),
        
        // Apple Intelligence
      
    ]

    /// Returns a human-readable display name for a given AI model provider.
    /// - Parameter provider: The model provider.
    /// - Returns: The display name string.
    static func providerDisplayName(for provider: OmniAI.Provider) -> String {
        switch provider {
        case .openAI: return "OpenAI"
        case .deepSeek: return "DeepSeek"
        case .google: return "Google"
        case .anthropic: return "Anthropic"
        case .xai: return "XAI"
        case .perplexity: return "Perplexity"
        case .llama: return "Llama"
        case .qwen: return "Qwen"
        case .appleIntelligence: return "Apple Intelligence"
        }
    }

    /// Returns the image asset name associated with a given AI model provider.
    /// - Parameter provider: The model provider.
    /// - Returns: The image asset name string.
    static func imageName(for provider: OmniAI.Provider) -> String {
        switch provider {
        case .openAI: return "OpenAI"
        case .deepSeek: return "Deepseek"
        case .google: return "Gemini"
        case .anthropic: return "Claude"
        case .xai: return "Grok"
        case .perplexity: return "Perplexity"
        case .llama: return "Llama"
        case .qwen: return "Qwen"
        case .appleIntelligence: return "AppleIntelligence"
        }
    }
}

// MARK: - Apple Intelligence Availability Check

/// Indicates whether the Apple Intelligence model is available on the current device,
/// based on OS version and system language model availability.
var hasAppleIntelligence: Bool {
    if #available(iOS 26, macOS 26, *) {
        // Only available on iOS 26+/macOS 26+ and if the system language model is available.
        return SystemLanguageModel.default.availability == .available
    } else {
        return false
    }
}

// MARK: - Geographic Region Detection

/// Determines if the user is located in China, Russia, or a restricted region where OpenAI API is blocked.
/// Uses a combination of locale region code, time zone identifiers, and a fallback list of country codes.
/// - Returns: `true` if the user is in China, Russia, or restricted region; otherwise `false`.
func isChinaRussia() -> Bool {
    
    var IsChina = false
    
    // Current device region identifier (e.g. "CN" for China)
    let regionCode = Locale.current.region?.identifier ?? ""
    
    // Current device time zone identifier (e.g. "Asia/Shanghai")
    let timeZoneID = TimeZone.current.identifier
    
    // Placeholder for country code that could be obtained from reverse geocoding (not implemented here)
    let countryCode: String? = nil
    // …later after reverse geocoding:
    // countryCode = placemark.isoCountryCode

    // Time zones commonly used in China mainland
    let chinaTimeZones = ["Shanghai","Beijing"]
    
    // Time zones across Russian territory
    let russiaTimeZones = [
        "Europe/Moscow","Europe/Kaliningrad","Europe/Samara",
        "Asia/Yekaterinburg","Asia/Omsk","Asia/Novosibirsk",
        "Asia/Irkutsk","Asia/Yakutsk","Asia/Vladivostok",
        "Asia/Magadan","Asia/Sakhalin","Asia/Chita",
        "Asia/Krasnoyarsk","Asia/Kamchatka"
    ]

    // Countries where OpenAI API is known to be blocked,
    // requiring fallback to DeepSeek or other providers.
    let deepseekFallbackCountries = [
        "CN","HK","MO", // China Mainland, Hong Kong, Macau
        "RU","IR","KP"  // Russia, Iran, North Korea
    ]

    // Determine if region/time zone/country code suggests user is in China
    let isInChina = countryCode == "CN"
        || regionCode == "CN"
        || chinaTimeZones.contains(where: timeZoneID.contains)

    // Determine if region/time zone/country code suggests user is in Russia
    let isInRussia = countryCode == "RU"
        || regionCode == "RU"
        || russiaTimeZones.contains(where: timeZoneID.contains)

    // Determine if user is in any country where fallback to DeepSeek should be used
    let isDeepSeekRegion = deepseekFallbackCountries.contains(countryCode ?? "")
        || (regionCode != "" && deepseekFallbackCountries.contains(regionCode))

    // 👇 Final usage:
    if isInChina || isInRussia || isDeepSeekRegion {
        // User is in restricted region, configure for DeepSeek usage.
        IsChina = true
        return IsChina
    } else {
        // User not in restricted region, use OpenAI GPT API.
        print("💡 Use OpenAI GPT API")
        IsChina = false
        return IsChina
    }
}

