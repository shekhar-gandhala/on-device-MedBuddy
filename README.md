# MedBuddy

**MedBuddy** is a Flutter-based application powered by the Gemma model. It provides health-related insights, wellness tips, and conversational responses based on user queries — all running **on-device**.

---

## Overview

MedGemma leverages the Gemma model for local inference to:

- Answer health-related questions  
- Provide general wellness guidance  
- Deliver contextual, conversational responses  

---

## Setup & Initialization

Initialize the Gemma environment before using the model:

```dart
await FlutterGemma.initialize();
```

📥 Downloading the Model

Download the required Gemma model from a remote source:
```
await FlutterGemma.installModel(
  modelType: ModelType.gemmaIt,
  fileType: ModelFileType.task,
)
.fromNetwork(_modelUrl)
.withProgress((progress) {
  if (!mounted) return;
  setState(() => _downloadProgress = progress.toDouble() / 100);
})
.install();
```

Key Points
modelType → Specifies the Gemma variant
fileType → Defines the model file format
withProgress → Tracks download progress for UI updates


Loading the Model

Initialize the model manager and load the active model:
```
final manager = MobileModelManager();
await manager.initialize();

_inferenceModel = await FlutterGemma.getActiveModel(
  maxTokens: 1024,
  preferredBackend: PreferredBackend.cpu,
);

```
⚙️ Configuration
maxTokens → Maximum tokens generated per response
preferredBackend → Choose execution backend (CPU/GPU)
💬 Creating a Chat Session

Start a chat session with the loaded model:
```
_chatSession = await _inferenceModel!.createChat();
🗨️ Interacting with the Model

Send user input and generate a response:

await _chatSession!.addQueryChunk(
  Message.text(text: fullPrompt, isUser: true),
);

final response = await _chatSession!.generateChatResponse();
```
🔄 Interaction Flow
Add user query using addQueryChunk
Generate response using generateChatResponse
🧩 Summary Workflow
```
Initialize Gemma
        ↓
Download Model
        ↓
Load Model
        ↓
Create Chat Session
        ↓
Send Query → Get Response
```

⚠️ Important Notes
Ensure the model is fully downloaded before loading
Handle widget lifecycle (mounted) during async updates
Optimize performance by selecting the appropriate backend
This app provides general health information only and is not a substitute for professional medical advice
