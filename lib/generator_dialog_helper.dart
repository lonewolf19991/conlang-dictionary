import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'undinian_generator.dart';

class GeneratorDialogHelper {
  static Future<void> showGeneratorDialog({
    required BuildContext context,
    required Function(String eng, String und, String type, String notes, String examples, bool protected) onSave,
  }) async {
    // Load word types from database
    final List<String> dbWordTypes = await DatabaseHelper.instance.getUniqueWordTypes();
    final List<String> wordTypes = dbWordTypes.isEmpty ? ['Noun', 'Verb', 'Adjective', 'Adverb', 'Pronoun', 'Preposition'] : dbWordTypes;

    if (!context.mounted) return;

    final TextEditingController latinCtrl = TextEditingController();
    final TextEditingController engCtrl = TextEditingController();
    final TextEditingController undinianTweakCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();
    final TextEditingController examplesCtrl = TextEditingController();
    final TextEditingController newTypeCtrl = TextEditingController();

    String typeChoice = wordTypes.first;
    String generatedResult = '';
    bool isProtected = false;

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

                      // --- WORD TYPE DROPDOWN (FROM DATABASE) ---
                      DropdownButtonFormField<String>(
                        value: typeChoice,
                        items: wordTypes.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                        onChanged: (v) {
                          setDialogState(() => typeChoice = v ?? wordTypes.first);
                        },
                        decoration: const InputDecoration(
                          labelText: 'Target Inflection Class',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      // --- ADD NEW WORD TYPE SECTION ---
                      const SizedBox(height: 12),
                      ExpansionTile(
                        title: const Text(
                          'Add New Word Type',
                          style: TextStyle(fontSize: 14, color: Colors.deepPurple),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextField(
                                  controller: newTypeCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'New Word Type',
                                    hintText: 'e.g., Conjunction, Participle',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add Type'),
                                    onPressed: () {
                                      final newType = newTypeCtrl.text.trim();
                                      if (newType.isNotEmpty && !wordTypes.contains(newType)) {
                                        setDialogState(() {
                                          wordTypes.add(newType);
                                          typeChoice = newType;
                                          newTypeCtrl.clear();
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'This will add the type to your dictionary for future use.',
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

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
                        const SizedBox(height: 12),
                        // --- PROTECTED CHECKBOX ---
                        Row(
                          children: [
                            Checkbox(
                              value: isProtected,
                              onChanged: (value) {
                                setDialogState(() {
                                  isProtected = value ?? false;
                                });
                              },
                              activeColor: Colors.deepPurple,
                            ),
                            const Expanded(
                              child: Text(
                                'Mark as protected (used in text already)',
                                style: TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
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
                        typeChoice = wordTypes.first;
                        isProtected = false;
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

                      // Call the provided callback function with protected status
                      onSave(eng, tweakedUnd, typeChoice, notes, examples, isProtected);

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