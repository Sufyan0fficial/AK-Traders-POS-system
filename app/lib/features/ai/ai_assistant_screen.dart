import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/state/app_state.dart";
import "../../core/theme/app_theme.dart";
import "../../shared/widgets/widgets.dart";

class _ChatMessage {
  final String text;
  final bool fromUser;
  final bool isError;
  const _ChatMessage(this.text, {required this.fromUser, this.isError = false});
}

/// AI assistant: chat-style questions about this business, answered by
/// the backend (POST /ai/query). Quick-question chips for common asks.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      "Assalam-o-Alaikum! Ask me about your business — sales, stock, "
      "dues or top products.",
      fromUser: false,
    ),
  ];
  bool _asking = false;

  static const _quickQuestions = [
    "Today's sales",
    "Low stock",
    "Total due",
    "Top products",
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _ask(String raw) async {
    final question = raw.trim();
    if (question.isEmpty || _asking) return;
    setState(() {
      _messages.add(_ChatMessage(question, fromUser: true));
      _asking = true;
    });
    _input.clear();
    _scrollToBottom();
    try {
      final answer = await context.read<AppState>().ai.query(question);
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(answer.answer, fromUser: false));
        _asking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(
          "Sorry, I could not answer that: $e",
          fromUser: false,
          isError: true,
        ));
        _asking = false;
      });
    }
    _scrollToBottom();
  }

  Widget _bubble(_ChatMessage m) {
    final align =
        m.fromUser ? Alignment.centerRight : Alignment.centerLeft;
    final bg = m.fromUser
        ? AppColors.primary
        : m.isError
            ? AppColors.error.withValues(alpha: 0.10)
            : AppColors.surface;
    final fg = m.fromUser
        ? Colors.white
        : m.isError
            ? AppColors.error
            : AppColors.onSurface;
    return Align(
      alignment: align,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: m.fromUser
              ? null
              : Border.all(color: AppColors.border),
        ),
        child: Text(m.text, style: TextStyle(color: fg, height: 1.35)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("AI assistant")),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                ..._messages.map(_bubble),
                if (_asking)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: AppSpacing.sm),
                          Text("Thinking…",
                              style: TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickQuestions
                    .map((q) => Padding(
                          padding:
                              const EdgeInsets.only(right: AppSpacing.sm),
                          child: ActionChip(
                            label: Text(q),
                            onPressed: _asking ? null : () => _ask(q),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      decoration: const InputDecoration(
                        hintText: "Ask about your business…",
                        prefixIcon: Icon(Icons.smart_toy_outlined, size: 20),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: _asking ? null : () => _ask(_input.text),
                    child: const Icon(Icons.send, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
