## OmniAI Professional

OmniAI Professional একটি মাল্টিপ্ল্যাটফর্ম Apple অ্যাপ, যা ব্যবহারকারীদের এক জায়গা থেকে একাধিক AI মডেল ব্যবহার করে চ্যাট করার সুবিধা দেয়। SwiftUI এবং Swift 6-এর ওপর তৈরি এই প্রজেক্টটি iPhone/iPad, macOS, visionOS এবং watchOS-এর জন্য পৃথক অ্যাপ টার্গেট ও শেয়ার্ড AI লজিক রাখে।

### প্রধান বৈশিষ্ট্য

- OpenAI GPT-5, GPT-4.1 ও GPT-4o
- DeepSeek Chat ও DeepSeek Reasoner
- Google Gemini 2.5 ও Gemini 2.0
- Anthropic Claude 
- xAI Grok
- Perplexity Sonar
- Meta Llama
- Alibaba Qwen
- Apple Intelligence, যেখানে ডিভাইসে সমর্থিত

### কীভাবে কাজ করে

১. ব্যবহারকারী মডেল পিকার থেকে একটি AI মডেল নির্বাচন করেন।
২. নির্বাচিত মডেলের তথ্য `OmniAI.Provider`-এর মাধ্যমে সংরক্ষিত হয়।
৩. প্রয়োজনে ইউজারের দেশ বা টাইমজোন যাচাই করে সীমাবদ্ধ অঞ্চলে DeepSeek বা Qwen ব্যবহার করা হয়।
৪. API প্রয়োজনমতো OpenAI Responses API, DeepSeek Chat API অথবা OpenRouter Chat Completions API-তে পাঠানো হয়।
৫. প্রাপ্ত উত্তর স্ট্রিমিং বা ব্যাচ রেসপন্স আকারে মেসেজ তালিকায় দেখানো হয়।
৬. Apple Intelligence সমর্থিত হলে সেটি Device-এর `LanguageModelSession` ব্যবহার করে।

### Chat সুবিধা

- রিয়েল-টাইম streaming response
- ইউজার ও assistant আলাদা bubble
- Response generation time
- কপি এবং শেয়ার
- Copy/Share/Retry/Delete/Report action
- ডার্ক ও লাইট মোড
- নির্বাচিত মডেল `UserDefaults`-এ সংরক্ষণ
- চ্যাটে loading ও error handling
- Apple Intelligence-এর জন্য on-device response

### Monetization ও Ads

প্রজেক্টে StoreKit 2 এবং Google Mobile Ads আছে।

- Weekly subscription
- Monthly subscription
- Yearly subscription
- Lifetime purchase
- Restore Purchases
- Banner ad
- Interstitial ad
- Rewarded ad
- Rewarded credit system
- প্রতিদিন ১০ credit automatic refill
- সর্বোচ্চ ১০০ credit

### প্রজেক্ট কাঠামো

```text
Omni-Professional/
  Omni_ProfessionalApp.swift
  ContentView.swift
  AdmobAds.swift
  Assets.xcassets
  Info.plist

Omni-Professional-macOS/
  macOS SwiftUI interface
  macOS app entry point
  macOS model picker

Omni-Professional-visionOS/
  visionOS SwiftUI interface
  visionOS app entry point
  visionOS StoreKit integration

Omni-Professional-watchOS Watch App/
  Apple Watch interface
  watchOS app entry point
  compact model picker
  purchase interface

OmniModels.swift
  মডেল এবং provider definitions
  API request
  Streaming
  Response parsing
  Error handling
  fallback logic

ModelPicker.swift
  AI model list
  Region filtering
  Apple Intelligence availability
  persistent model selection

AppStore.swift
  StoreKit 2 product loading
  entitlement checking
  purchase handling
  error handling

In-App Purchases.swift
  Premium/paywall interface
  Buy ও restore purchase UI
```

### মূল সোর্স ফাইল

#### OmniModels.swift

এখানেই AI API integration আছে:

- OpenAI Responses API
- DeepSeek Chat Completions
- OpenRouter Chat Completions
- Server-sent event (SSE) parsing
- Batch ও streaming request
- Authorization header
- Network fallback
- HTTP error decoding

অটোডিফাইন করা API key placeholder:

```swift
OPENAI_APIKEY
DEEPSEEK_APIKEY
OPENROUTER_APIKEY
```

বাস্তব release build-এর আগে এই placeholderগুলো নিরাপদ কনফিগারেশন সিস্টেমে পরিবর্তন করা প্রয়োজন।

#### ModelPicker.swift

মডেল নির্বাচন, filtering এবং persisted selection নিয়ন্ত্রণ করে। ইউজারের region China/Russia বা নির্দিষ্ট নিষিদ্ধ region হলে DeepSeek ও Qwen মডেল সীমাবদ্ধভাবে দেখায়।

Apple Intelligence কেবল iOS 26/macOS 26 বা সাম্প্রতিক OS-এ এবং device দ্বারা support থাকলেই দেখানো হবে।

#### ContentView.swift

এটাই মূল chat interface। এখানে:

- Prompt input
- Message list
- Streaming UI update
- Model selection sheet
- Paywall sheet
- Copy/share/retry/action menu
- Interstitial ad
- Apple Intelligence streaming

#### AppStore.swift

StoreKit 2 ব্যবহার করে:

- Product load
- Verified transaction check
- Purchased entitlement update
- Purchase result handling
- Error alert

#### AdmobAds.swift

Google Mobile Ads SDK দিয়ে:

- Banner ads
- Interstitial ads
- Rewarded ads
- Credit management
- Daily reward refill

### Technology Stack

- **Language:** Swift
- **UI:** SwiftUI
- **Minimum platforms:** iOS 26, macOS 26, visionOS 26, watchOS 26
- **Networking:** Foundation `URLSession`
- **Streaming:** Server-Sent Events
- **Purchases:** StoreKit 2
- **Ads:** Google Mobile Ads SDK
- **Local state:** `@State`, `@StateObject`, `@Published`, `UserDefaults`
- **AI:** FoundationModels ও বহিরাগত provider APIs
- **Build system:** Xcode project
- **Package:** local Swift `RealityKitContent` package
- **Remote package:** Google Mobile Ads 12.7.0+

### Supported platforms

| Platform | Status |
|---|---|
| iPhone/iPad | Implemented |
| macOS | Implemented |
| visionOS | Implemented |
| watchOS | Implemented |
| tvOS | Package metadata mentions tvOS, but no app target exists |

### Build requirements

- macOS
- Xcode 26 বা নতুন
- Apple Developer account
- StoreKit product setup
- Google Mobile Ads SDK
- OpenAI, DeepSeek বা OpenRouter API key
- Apple Intelligence support for device-based model

### Run করার ধাপ

1. Repository ক্লোন করুন:

```bash
git clone https://github.com/jeyaulhoquebd/omniai-professional.git
cd omniai-professional
open Omni-Professional.xcodeproj
```

2. Xcode থেকে Team ও Signing সেট করুন।

3. API key placeholderগুলো production-safe কনফিগারেশনে বসান:

```text
OPENAI_APIKEY
DEEPSEEK_APIKEY
OPENROUTER_APIKEY
```

4. App Store Connect-এ product IDs তৈরি করুন:

```text
Omni.Weekly
Omni.Monthly
Omni.Annual
Omni.Lifetime
```

5. Google Mobile Ads App ID ও ad unit ID কনফিগার করুন।

6. Xcode-এ iOS, macOS, visionOS অথবা watchOS target নির্বাচন করে Run চাপুন।


