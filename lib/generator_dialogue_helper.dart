import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'undinian_generator.dart';

class GeneratorDialogHelper {
  static void showGeneratorDialog({
    required BuildContext context,
    required Function(String eng, String und, String type, String notes, String examples) onSave,
  }) {
    final TextEditingController latinCtrl = TextEditingController();
    final TextEditingController engCtrl = TextEditingController();
    final TextEditingController undinianTweakCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    final TextEditingController examplesCtrl = TextEditingController();

    String typeChoice = 'Noun';
    String generatedResult = '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Deterministic Phoneme Generator'),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // --- STEP 1 FIELDS ---
                      TextField(
                        controller: latinCtrl,
                        enabled: generatedResult.isEmpty,
                        decoration: const InputDecoration(
                          labelText: 'Latin Root Term',
                          hintText: 'e.g., aqua, amica, currere',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: engCtrl,
                        enabled: generatedResult.isEmpty,
                        decoration: const InputDecoration(
                          labelText: 'English Meaning Context',
                          hintText: 'e.g., water, friend, run',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // --- WORD TYPE DROPDOWN ---
                      DropdownButtonFormField<String>(
                        value: typeChoice,
                        items: const [
                          DropdownMenuItem(value: 'Noun', child: Text('Noun')),
                          DropdownMenuItem(value: 'Verb', child: Text('Verb')),
                          DropdownMenuItem(
                            value: 'Adjective',
                            child: Text('Adjective'),
                          ),
                          DropdownMenuItem(
                            value: 'Adverb',
                            child: Text('Adverb'),
                          ),
                          DropdownMenuItem(
                            value: 'Pronoun',
                            child: Text('Pronoun'),
                          ),
                          DropdownMenuItem(
                            value: 'Preposition',
                            child: Text('Preposition'),
                          ),
                        ],
                        onChanged: (v) {
                          setDialogState(() => typeChoice = v ?? 'Noun');
                        },
                        decoration: const InputDecoration(
                          labelText: 'Target Inflection Class',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      // --- STEP 2 FIELDS (Expands once word is generated) ---
                      if (generatedResult.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(
                            thickness: 2,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const Text(
                          'Tweak & Add Metadata:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: undinianTweakCtrl,
                          style: const TextStyle(
                            fontFamily: 'IPAFont',
                            fontSize: 18,
                          ),
                          decoration: const InputDecoration(
                            labelText:
                                'Undinian Phonetic Word (Tweak if needed)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Grammar / Usage Notes',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: examplesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Example Sentences',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Close'),
                ),

                if (generatedResult.isEmpty)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final lat = latinCtrl.text.trim();
                      final eng = engCtrl.text.trim();
                      if (lat.isEmpty || eng.isEmpty) return;

                      final result = UndinianGenerator.convertToUndinian(
                        latin: lat,
                        english: eng,
                        wordType: typeChoice,
                      );

                      setDialogState(() {
                        generatedResult = result;
                        undinianTweakCtrl.text = result;
                      });
                    },
                    child: const Text('Generate Word'),
                  )
                else ...[
                  TextButton(
                    onPressed: () {
                      setDialogState(() {
                        latinCtrl.clear();
                        engCtrl.clear();
                        undinianTweakCtrl.clear();
                        notesCtrl.clear();
                        examplesCtrl.clear();
                        generatedResult = '';
                        typeChoice = 'Noun';
                      });
                    },
                    child: const Text('Start Fresh / New Root'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final eng = engCtrl.text.trim();
                      final tweakedUnd = undinianTweakCtrl.text.trim();
                      final notes = notesCtrl.text.trim();
                      final examples = examplesCtrl.text.trim();

                      if (eng.isEmpty || tweakedUnd.isEmpty) return;

                      // Call the provided callback function
                      onSave(eng, tweakedUnd, typeChoice, notes, examples);

                      Navigator.pop(dialogCtx);
                    },
                    child: const Text('Save to Dictionary'),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}