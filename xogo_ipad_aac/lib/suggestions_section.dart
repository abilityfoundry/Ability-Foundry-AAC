// A separate widget for dynamic suggestions
import 'package:dart_openai/dart_openai.dart';
import 'package:flutter/material.dart';

class SuggestionsSection extends StatefulWidget {
  final TextEditingController controller;
  final List<String> defaultSuggestions;
  final void Function(String) onSuggestionSelected;

  const SuggestionsSection({
    Key? key,
    required this.controller,
    required this.defaultSuggestions,
    required this.onSuggestionSelected,
  }) : super(key: key);

  @override
  _SuggestionsSectionState createState() => _SuggestionsSectionState();
}

class _SuggestionsSectionState extends State<SuggestionsSection> {
  String currentInput = "";

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    currentInput = widget.controller.text;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {
      currentInput = widget.controller.text;
    });
  }

  // Fetch dynamic suggestions from OpenAI if the input is not empty.
  // Otherwise, return the default suggestions.
  Future<List<String>> _fetchSuggestions(String input) async {
    if (input.isEmpty) return widget.defaultSuggestions;
    try {
      final response = await OpenAI.instance.completion.create(
        model: "gpt-3.5-turbo-instruct",
        prompt:
            "Based on the input: \"$input\", suggest three short phrases that a user might want to say, the user is a kid or disability who can only say simple words:",
        maxTokens: 50,
        temperature: 0.7,
      );

      final suggestionText = response.choices.first.text;
      final suggestions = suggestionText
          .split('\n')
          .map((s) =>
              s.replaceFirst(RegExp(r'^\d+\.\s*'), '')) // remove numbering
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      return suggestions;
    } catch (e) {
      print("Error fetching suggestions: $e");
      return widget.defaultSuggestions;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: FutureBuilder<List<String>>(
          future: _fetchSuggestions(currentInput),
          builder: (context, snapshot) {
            List<String> suggestions;
            if (snapshot.connectionState == ConnectionState.waiting) {
              suggestions = widget.defaultSuggestions;
            } else if (snapshot.hasError) {
              suggestions = widget.defaultSuggestions;
            } else {
              suggestions = snapshot.data ?? widget.defaultSuggestions;
            }
            return Row(
              children: suggestions.map((sugg) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.black26,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => widget.onSuggestionSelected(sugg),
                    child: Text(
                      sugg,
                      style: const TextStyle(fontSize: 23),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}
