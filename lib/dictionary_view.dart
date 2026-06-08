import 'dart:async';
import 'package:flutter/material.dart';
import 'database_helper.dart';

class DictionaryView extends StatefulWidget {
  const DictionaryView({super.key});

  @override
  State<DictionaryView> createState() => _DictionaryViewState();
}

class _DictionaryViewState extends State<DictionaryView> {
  List<Map<String, dynamic>> _entriesList = [];
  bool _isLoading = true;

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  // Form Field text input controllers
  final TextEditingController _englishController = TextEditingController();
  final TextEditingController _undinianController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _examplesController = TextEditingController();
  final TextEditingController _customWordTypeController =
      TextEditingController(); // <-- HERE IT IS
  String _selectedWordType = 'Noun';
  final List<String> _selectedFilters = [];

  List<String> _wordTypes = [
    'Noun',
    'Verb',
    'Adjective',
    'Adverb',
    'Pronoun',
    'Preposition',
    'Other...',
  ];

  // Global Text Style wrapper pointing out to your custom IPA Font asset mapping
  final TextStyle _ipaStyle = const TextStyle(
    fontFamily: 'IPAFont',
    fontSize: 18,
    color: Colors.blueAccent,
  );

  @override
  void initState() {
    super.initState();
    _refreshList();
  }

  // 2. UPDATED: Fetches entries AND dynamically merges unique database word types
  Future<void> _refreshList({String filter = ''}) async {
    setState(() => _isLoading = true);

    // Fetch raw entry rows
    final data = await DatabaseHelper.instance.getEntries(searchVal: filter);

    // Fetch unique custom word types from SQLite
    final dbWordTypes = await DatabaseHelper.instance.getUniqueWordTypes();

    // Baseline predefined array configuration
    final Set<String> mergedTypes = {
      'Noun',
      'Verb',
      'Adjective',
      'Adverb',
      'Pronoun',
      'Preposition',
    };

    // Inject any new distinct types harvested from the database
    mergedTypes.addAll(dbWordTypes);

    // Keep "Other..." strictly appended to the very end of our selectable options
    final List<String> finalizedList = mergedTypes.toList()..sort();
    finalizedList.add('Other...');

    // FILTER STEP: If filter chips are toggled, filter out anything that doesn't match
    final List<Map<String, dynamic>> filteredData = data.where((item) {
      if (_selectedFilters.isEmpty)
        return true; // Show everything if no chips are selected
      final String itemType = item['word_type'] ?? 'Unknown';
      return _selectedFilters.contains(itemType);
    }).toList();

    setState(() {
      _entriesList = filteredData;
      _wordTypes = finalizedList;
      _isLoading = false;
    });
  }

  void _onSearchChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _refreshList(filter: value);
    });
  }

  // DIALOG 1: NEW ENTRY ENTRY SUBMISSION FORM
  void _showAddEntryDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Dictionary Definition'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _englishController,
                      decoration: const InputDecoration(
                        labelText: 'English Word',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _undinianController,
                      style: const TextStyle(fontFamily: 'IPAFont'),
                      decoration: const InputDecoration(
                        labelText: 'Undinian Phonemes (IPA)',
                        hintText: 'e.g., /əˈloʊ.hɑː/',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // The Updated Dropdown
                    DropdownButtonFormField<String>(
                      value: _selectedWordType,
                      items: _wordTypes
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() {
                          _selectedWordType = val ?? 'Noun';
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: 'Word Type',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    // DYNAMIC FIELD: Appears only when "Other..." is chosen from the combo box
                    if (_selectedWordType == 'Other...') ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _customWordTypeController,
                        decoration: const InputDecoration(
                          labelText: 'Enter Custom Word Type',
                          hintText: 'e.g., Interjection, Particle, Conjunction',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      decoration: const InputDecoration(
                        labelText: 'Grammar / Usage Notes',
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _examplesController,
                      decoration: const InputDecoration(
                        labelText: 'Example Sentences',
                      ),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _clearForm();
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => _evaluateConstraints(dialogContext),
                  child: const Text('Save Entry'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _evaluateConstraints(BuildContext formCtx) async {
    final eng = _englishController.text.trim();
    final und = _undinianController.text.trim();
    String type = _selectedWordType;
    final notes = _notesController.text.trim();
    final examples = _examplesController.text.trim();

    if (type == 'Other...') {
      final customInput = _customWordTypeController.text.trim();

      if (customInput.isEmpty) {
        type = 'Unknown'; // Fallback if they left the custom field blank
      } else {
        // AUTOMATIC CAPITALIZATION: Forces 'particle' or 'PARTICLE' -> 'Particle'
        type =
            customInput[0].toUpperCase() +
            customInput.substring(1).toLowerCase();
      }
    }

    if (eng.isEmpty || und.isEmpty) return;

    final existingRow = await DatabaseHelper.instance.checkDuplicateEntry(
      eng,
      und,
    );

    if (existingRow != null) {
      if (!mounted) return;
      _triggerOverwriteWarning(
        existingRow['id'],
        eng,
        und,
        type,
        notes,
        examples,
        formCtx,
      );
    } else {
      await DatabaseHelper.instance.insertEntry(
        eng,
        und,
        type,
        notes,
        examples,
      );
      _clearForm();
      if (formCtx.mounted) Navigator.pop(formCtx);
      _refreshList(filter: _searchController.text);
    }
  }

  // DIALOG 2: COMPLETE SYSTEM PROPERTY OVERWRITE CONFIRMATION MODAL
  void _triggerOverwriteWarning(
    int existingId,
    String eng,
    String und,
    String type,
    String notes,
    String examples,
    BuildContext formCtx,
  ) {
    showDialog(
      context: context,
      builder: (warnCtx) {
        return AlertDialog(
          title: const Text('Constraint Match Found'),
          content: Text(
            'The vocabulary term "$eng" or phone configuration "$und" already exists. Would you like to overwrite all properties for this mapping?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(warnCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await DatabaseHelper.instance.updateEntry(
                  existingId,
                  eng,
                  und,
                  type,
                  notes,
                  examples,
                );
                _clearForm();
                if (warnCtx.mounted) Navigator.pop(warnCtx);
                if (formCtx.mounted) Navigator.pop(formCtx);
                _refreshList(filter: _searchController.text);
              },
              child: const Text('Yes, Overwrite Everything'),
            ),
          ],
        );
      },
    );
  }

  // DIALOG 3: DETAILED READ-ONLY PROFILE POPUP SCREEN DISPLAY
  // DIALOG: READ-ONLY DETAILS DISPLAY FEATURING EDIT AND DELETE ACTIONS
  void _showDetailsPopup(Map<String, dynamic> item) {
    final docId = item['id'] as int;
    final docTitle = item['english'] ?? 'Definition';

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  docTitle,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  // 1. EDIT BUTTON ACTION HOOK
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    tooltip: 'Edit Entry',
                    onPressed: () {
                      Navigator.pop(dialogContext); // Close details sheet panel
                      _showEditFormDialog(item); // Open edit preset form layout
                    },
                  ),
                  // 2. DELETE BUTTON ACTION HOOK
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    tooltip: 'Delete Entry',
                    onPressed: () {
                      Navigator.pop(dialogContext); // Close details sheet panel
                      _showDeleteConfirmationDialog(
                        docId,
                        docTitle,
                      ); // Trigger confirmation modal
                    },
                  ),
                ],
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Undinian Phonetic Render:',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                Text(item['undinian'] ?? '', style: _ipaStyle),
                const Divider(),
                Text(
                  'Grammatical Classification: ${item['word_type']}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Notes:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  item['notes']?.isEmpty ?? true
                      ? 'No notes available.'
                      : item['notes'],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Example Sentences:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  item['example_sentences']?.isEmpty ?? true
                      ? 'No example sentences logged.'
                      : item['example_sentences'],
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Dismiss'),
            ),
          ],
        );
      },
    );
  }

  void _clearForm() {
    _englishController.clear();
    _undinianController.clear();
    _notesController.clear();
    _examplesController.clear();
    _selectedWordType = 'Noun';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Undinian Lexicon Browser')),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddEntryDialog,
        child: const Icon(Icons.playlist_add),
      ),
      body: Column(
        children: [
          // 1. SEARCH INPUT BLOCK
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 4.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: const InputDecoration(
                labelText: 'Search English / Undinian terms...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),

          // 2. NEW DYNAMIC MULTI-SELECT CHIPS FILTER BAR
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: _wordTypes.map((type) {
                // Skip the "Other..." utility entry from being a standalone filter chip toggle
                if (type == 'Other...') return const SizedBox.shrink();

                final isSelected = _selectedFilters.contains(type);

                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: FilterChip(
                    label: Text(type),
                    selected: isSelected,
                    selectedColor: Colors.deepPurple.withOpacity(0.25),
                    checkmarkColor: Colors.deepPurple,
                    onSelected: (bool selected) {
                      setState(() {
                        if (selected) {
                          _selectedFilters.add(
                            type,
                          ); // Append filter restriction
                        } else {
                          _selectedFilters.remove(
                            type,
                          ); // Drop filter restriction
                        }
                      });
                      // Re-trigger refresh loop using the current text query value
                      _refreshList(filter: _searchController.text);
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1),

          // 3. RESULT SET RENDERING ENGINE
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _entriesList.isEmpty
                ? const Center(child: Text('No dictionary coordinates found.'))
                : ListView.builder(
                    itemCount: _entriesList.length,
                    itemBuilder: (context, index) {
                      final item = _entriesList[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: ListTile(
                          title: Text(
                            item['english'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            item['undinian'] ?? '',
                            style: _ipaStyle,
                          ),
                          trailing: Chip(label: Text(item['word_type'] ?? '')),
                          onTap: () => _showDetailsPopup(item),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _englishController.dispose();
    _undinianController.dispose();
    _notesController.dispose();
    _examplesController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  // ASYNC SAFE DELETE MODAL PROMPT WINDOW
  void _showDeleteConfirmationDialog(int id, String title) {
    showDialog(
      context: context,
      builder: (confirmCtx) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text(
            'Are you sure you want to permanently delete "$title" from the lexicon?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(confirmCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final navigator = Navigator.of(confirmCtx);
                final scaffoldMessenger = ScaffoldMessenger.of(context);

                // Erase row execution query execution transaction loop
                await DatabaseHelper.instance.deleteEntry(id);
                _refreshList(filter: _searchController.text);

                navigator.pop(); // Close out prompt panel display sheets
                scaffoldMessenger.showSnackBar(
                  SnackBar(
                    content: Text('"$title" has been successfully removed.'),
                  ),
                );
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  // EDITS AN EXISTING ENTRY BY PRE-FILLING THE ENTRY FORM DIALOGUE
  void _showEditFormDialog(Map<String, dynamic> item) {
    // 1. Assign existing string values into text input fields
    _englishController.text = item['english'] ?? '';
    _undinianController.text = item['undinian'] ?? '';
    _notesController.text = item['notes'] ?? '';
    _examplesController.text = item['example_sentences'] ?? '';

    final existingType = item['word_type'] ?? 'Noun';

    // Check if the current saved database word type lives inside our preset list bounds
    if (_wordTypes.contains(existingType) && existingType != 'Other...') {
      _selectedWordType = existingType;
    } else {
      // If it was a custom type, set dropdown to 'Other...' and load text fields
      _selectedWordType = 'Other...';
      _customWordTypeController.text = existingType;
    }

    // 2. Launch the standard submission dialog window (Using the exact same view build fields)
    showDialog(
      context: context,
      builder: (editCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Edit "${item['english']}"'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _englishController,
                      decoration: const InputDecoration(
                        labelText: 'English Word',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _undinianController,
                      style: const TextStyle(fontFamily: 'IPAFont'),
                      decoration: const InputDecoration(
                        labelText: 'Undinian Phonemes (IPA)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _selectedWordType,
                      items: _wordTypes
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() {
                          _selectedWordType = val ?? 'Noun';
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: 'Word Type',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (_selectedWordType == 'Other...') ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _customWordTypeController,
                        decoration: const InputDecoration(
                          labelText: 'Enter Custom Word Type',
                          hintText: 'e.g., Interjection, Particle',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      decoration: const InputDecoration(
                        labelText: 'Grammar / Usage Notes',
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _examplesController,
                      decoration: const InputDecoration(
                        labelText: 'Example Sentences',
                      ),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _clearForm();
                    Navigator.pop(editCtx);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final eng = _englishController.text.trim();
                    final und = _undinianController.text.trim();
                    final notes = _notesController.text.trim();
                    final examples = _examplesController.text.trim();

                    String type = _selectedWordType;
                    if (type == 'Other...') {
                      final customInput = _customWordTypeController.text.trim();
                      type = customInput.isEmpty
                          ? 'Unknown'
                          : customInput.toUpperCase() +
                                customInput.substring(1).toLowerCase();
                    }

                    if (eng.isEmpty || und.isEmpty) return;

                    // Direct system overwrite bypass call since we are explicitly editing this precise entry ID row
                    await DatabaseHelper.instance.updateEntry(
                      item['id'] as int,
                      eng,
                      und,
                      type,
                      notes,
                      examples,
                    );

                    _clearForm();
                    if (editCtx.mounted) Navigator.pop(editCtx);
                    _refreshList(filter: _searchController.text);
                  },
                  child: const Text('Update Entry'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
