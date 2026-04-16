import 'package:flutter/material.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma/mobile/flutter_gemma_mobile.dart';

class LocalAIPage extends StatefulWidget {
  const LocalAIPage({super.key});

  @override
  State<LocalAIPage> createState() => _LocalAIPageState();
}

class UIChatMessage {
  final String text;
  final bool isUser;

  const UIChatMessage({required this.text, required this.isUser});
}

class _LocalAIPageState extends State<LocalAIPage> {
  // --- Constants ---
  static const String _modelUrl = 'https://huggingface.co/0x3/gemma3-1b-it-int4.task/resolve/main/gemma3-1b-it-int4.task';

  static const String _medicalPromptContext = '''
You are a medical information assistant.
Answer only health or medical-related questions.
Provide clear, concise, factual information.
Do not diagnose or prescribe treatments.
No explanations about your role.

STRICT FORMATTING RULES:
- Output in plain text ONLY.
- Do NOT use Markdown formatting.
- Do NOT use bold text (**), italics (*), or bullet points.
- Use standard sentences and normal paragraphs separated by new lines.

User:
''';

  // --- State Variables ---
  double _downloadProgress = 0.0;
  bool _isDownloading = false;
  bool _isModelReady = false;
  bool _isGenerating = false;
  String _statusText = "Model not loaded. Please download.";

  // --- Controllers ---
  late final TextEditingController _textController;
  late final ScrollController _scrollController;

  // --- Gemma Instances ---
  InferenceModel? _inferenceModel;
  InferenceChat? _chatSession;

  // --- Chat History ---
  final List<UIChatMessage> _messages =[
    const UIChatMessage(
      text: "Hi! Please download and load the model so we can chat.",
      isUser: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    // CRITICAL: Always dispose controllers to prevent memory leaks
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // --- Core Logic ---

  Future<void> _setupModel() async {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _statusText = "Downloading Model (~1.5GB)... Please wait.";
    });

    try {
      await FlutterGemma.installModel(
        modelType: ModelType.gemmaIt,
        fileType: ModelFileType.task,
      ).fromNetwork(
        _modelUrl,
      ).withProgress((progress) {
        if (!mounted) return;
        setState(() => _downloadProgress = progress.toDouble() / 100);
      }).install();

      if (!mounted) return;
      setState(() => _statusText = "Initializing Engine...");

      final manager = MobileModelManager();
      await manager.initialize();

      _inferenceModel = await FlutterGemma.getActiveModel(
        maxTokens: 1024,
        preferredBackend: PreferredBackend.cpu,
      );

      _chatSession = await _inferenceModel!.createChat();

      if (!mounted) return;
      setState(() {
        _isModelReady = true;
        _isDownloading = false;
        _messages.add(
          const UIChatMessage(
            text: "✅ Model loaded successfully! How can I help you today?",
            isUser: false,
          ),
        );
      });

      _scrollToBottom();
    } catch (e) {
      debugPrint("Model Setup Error: $e");
      if (!mounted) return;

      setState(() {
        _isDownloading = false;
        _statusText = "Error: Failed to load model.";
      });
      _showSnackBar("Failed to setup model. Please check logs or reinstall the app.");
    }
  }

  Future<void> _sendMessage() async {
    final userText = _textController.text.trim();
    if (userText.isEmpty || !_isModelReady || _chatSession == null) return;

    setState(() {
      _messages.add(UIChatMessage(text: userText, isUser: true));
      _isGenerating = true;
    });

    _textController.clear();
    _scrollToBottom();

    // Construct the strict medical prompt
    final fullPrompt = '$_medicalPromptContext$userText';

    try {
      await _chatSession!.addQueryChunk(
        Message.text(text: fullPrompt, isUser: true),
      );

      final response = await _chatSession!.generateChatResponse();

      if (!mounted) return;

      final aiText = response is TextResponse
          ? response.token
          : "Received non-text response: $response";

      setState(() {
        _messages.add(UIChatMessage(text: aiText, isUser: false));
      });
    } catch (e) {
      debugPrint("Inference Error: $e");
      if (!mounted) return;
      _showSnackBar("Inference Error: $e");
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
        _scrollToBottom();
      }
    }
  }

  // --- Helpers ---

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- UI Build Methods ---

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Gemma Medical AI"),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        elevation: 2,
        actions:[
          if (_isModelReady)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Icon(Icons.memory, color: theme.colorScheme.onPrimary),
            ),
        ],
      ),
      body: Column(
        children:[
          if (!_isModelReady) _buildSetupCard(theme),
          _buildChatArea(),
          if (_isGenerating) _buildTypingIndicator(theme),
          _buildInputField(theme),
        ],
      ),
    );
  }

  Widget _buildSetupCard(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const[BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Column(
        children:[
          Icon(Icons.cloud_download, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            _statusText,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          if (_isDownloading) ...[
            LinearProgressIndicator(
              value: _downloadProgress,
              borderRadius: BorderRadius.circular(10),
              minHeight: 10,
            ),
            const SizedBox(height: 8),
            Text("${(_downloadProgress * 100).toStringAsFixed(1)}%"),
          ] else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.download),
                label: const Text("Download & Load Model"),
                onPressed: _setupModel,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChatArea() {
    return Expanded(
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: _messages.length,
        itemBuilder: (context, index) {
          final msg = _messages[index];
          return ChatBubble(message: msg);
        },
      ),
    );
  }

  Widget _buildTypingIndicator(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children:[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 8),
          const Text("Gemma is thinking...", style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildInputField(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        boxShadow: const[BoxShadow(color: Colors.black12, blurRadius: 5, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        child: Row(
          children:[
            Expanded(
              child: TextField(
                controller: _textController,
                enabled: _isModelReady && !_isGenerating,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText: _isModelReady ? "Ask a medical question..." : "Waiting for model...",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: (_isModelReady && !_isGenerating)
                  ? theme.colorScheme.primary
                  : theme.disabledColor,
              child: IconButton(
                icon: Icon(Icons.send, color: theme.colorScheme.onPrimary),
                onPressed: (_isModelReady && !_isGenerating) ? _sendMessage : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Extracted Stateless Widget for Chat Bubbles ---
class ChatBubble extends StatelessWidget {
  final UIChatMessage message;

  const ChatBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isUser ? theme.colorScheme.primary : theme.cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 0),
            bottomRight: Radius.circular(isUser ? 0 : 16),
          ),
          boxShadow: const[BoxShadow(color: Colors.black12, blurRadius: 4)],
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontSize: 15,
            color: isUser ? theme.colorScheme.onPrimary : theme.textTheme.bodyLarge?.color,
          ),
        ),
      ),
    );
  }
}