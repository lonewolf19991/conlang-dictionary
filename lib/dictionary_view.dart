import 'dart:async';
import 'package:flutter/material.dart';
import 'database_helper.dart';
import 'pdf_helper.dart';
import 'csv_helper.dart';
import 'generator_dialog_helper.dart'; // ADD THIS IMPORT


class DictionaryView extends StatefulWidget {
  final bool isSidebar;

  const DictionaryView({super.key, this.isSidebar = false});

  @override
  State<DictionaryView> createState() => _DictionaryViewState();
}

class _DictionaryViewState extends State<DictionaryView> {
  List<Map<String, dynamic>> _entriesList = [];
  bool _isLoading = true;

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  final TextEditingController _englishController = TextEditingController();
  final TextEditingController _undinianController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _examplesController = TextEditingController();
  final TextEditingController _customWordTypeController =
      TextEditingController();

  String _selectedWordType = 'Noun';
  bool _protected = false;
  List<String> _wordTypes = [
    'Noun',
    'Verb',
    'Adjective',
    'Adverb',
    'Pronoun',
    'Preposition',
    'Other...',
  ];
  final List<String> _selectedFilters = [];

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

  Future<void> _refreshList({String filter = ''}) async {
    setState(() => _isLoading = true);
    final data = await DatabaseHelper.instance.getEntries(searchVal: filter);
    final dbWordTypes = await DatabaseHelper.instance.getUniqueWordTypes();

    final Set<String> mergedTypes = {
      'Noun',
      'Verb',
      'Adjective',
      'Adverb',
      'Pronoun',
      'Preposition',
    };
    mergedTypes.addAll(dbWordTypes);

    final List<String> finalizedList = mergedTypes.toList()..sort();
    finalizedList.add('Other...');

    final List<Map<String, dynamic>> filteredData = data.where((item) {
      if (_selectedFilters.isEmpty) return true;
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

  // NEW METHOD: Handle generator dialog with callback
  void _handleGeneratorDialog() {
    GeneratorDialogHelper.showGeneratorDialog(
      context: context,
      onSave: (eng, und, type, notes, examples, _) {
        DatabaseHelper.instance.insertEntry(
          eng,
          und,
          type,
          notes,
          examples,
        ).then((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Successfully added "$und" ($type)!'),
              ),
            );
            _refreshList(filter: _searchController.text);
          }
        });
      },
    );
  }

  void _showAddEntryDialog() {
    _clearForm();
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
                      decoration: const InputDecoration(labelText: 'English'),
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
                      items: _wordTypes.map((t) {
                        return DropdownMenuItem(value: t, child: Text(t));
                      }).toList(),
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
                          labelText: 'Custom Word Type',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      decoration: const InputDecoration(labelText: 'Notes'),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _examplesController,
                      decoration: const InputDecoration(labelText: 'Examples'),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Protected'),
                      subtitle: const Text(
                        'Warn before this word is changed in the future.',
                      ),
                      value: _protected,
                      onChanged: (value) {
                        setDialogState(() {
                          _protected = value ?? false;
                        });
                      },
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
    final notes = _notesController.text.trim();
    final examples = _examplesController.text.trim();

    String type = _selectedWordType;
    if (type == 'Other...') {
      final customInput = _customWordTypeController.text.trim();
      if (customInput.isEmpty) {
        type = 'Unknown';
      } else {
        type =
            customInput[0].toUpperCase() + customInput.substring(1).toLowerCase();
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
        (existingRow['protected'] as int?) == 1,
      );
    } else {
      await DatabaseHelper.instance.insertEntry(
        eng,
        und,
        type,
        notes,
        examples,
        protected: _protected,
      );
      _clearForm();
      if (formCtx.mounted) Navigator.pop(formCtx);
      _refreshList(filter: _searchController.text);
    }
  }

  void _triggerOverwriteWarning(
    int existingId,
    String eng,
    String und,
    String type,
    String notes,
    String examples,
    BuildContext formCtx,
    bool existingProtected,
  ) {
    showDialog(
      context: context,
      builder: (warnCtx) {
        return AlertDialog(
          title: const Text('Constraint Match Found'),
          content: Text(
            existingProtected
                ? 'This word is protected because it was used in one of the texts. Are you sure you want to change this word, it was used in one of the texts?'
                : 'Word already exists. Overwrite everything?',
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
                  protected: existingProtected ? true : _protected,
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
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _showEditFormDialog(item);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _showDeleteConfirmationDialog(docId, docTitle);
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
                const Text('Phonetic:', style: TextStyle(color: Colors.grey)),
                Text(item['undinian'] ?? '', style: _ipaStyle),
                const Divider(),
                Text('Type: ${item['word_type']}'),
                if ((item['protected'] as int?) == 1) ...[
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Icon(Icons.lock, size: 16, color: Colors.orange),
                      SizedBox(width: 6),
                      Text(
                        'Protected',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Notes:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(item['notes'] ?? ''),
                const SizedBox(height: 12),
                const Text(
                  'Examples:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(item['example_sentences'] ?? ''),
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

  void _showDeleteConfirmationDialog(int id, String title) {
    showDialog(
      context: context,
      builder: (confirmCtx) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text('Permanently delete "$title"?'),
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
                final nav = Navigator.of(confirmCtx);
                await DatabaseHelper.instance.deleteEntry(id);
                _refreshList(filter: _searchController.text);
                nav.pop();
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _showEditFormDialog(Map<String, dynamic> item) {
    _englishController.text = item['english'] ?? '';
    _undinianController.text = item['undinian'] ?? '';
    _notesController.text = item['notes'] ?? '';
    _examplesController.text = item['example_sentences'] ?? '';
    _protected = (item['protected'] as int?) == 1;
    final existingType = item['word_type'] ?? 'Noun';
    if (_wordTypes.contains(existingType) && existingType != 'Other...') {
      _selectedWordType = existingType;
    } else {
      _selectedWordType = 'Other...';
      _customWordTypeController.text = existingType;
    }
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
                      decoration: const InputDecoration(labelText: 'English'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _undinianController,
                      style: const TextStyle(fontFamily: 'IPAFont'),
                      decoration: const InputDecoration(labelText: 'IPA'),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField(
                      value: _selectedWordType,
                      items: _wordTypes.map((t) {
                        return DropdownMenuItem(value: t, child: Text(t));
                      }).toList(),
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
                        decoration: const InputDecoration(labelText: 'Custom'),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      decoration: const InputDecoration(labelText: 'Notes'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _examplesController,
                      decoration: const InputDecoration(labelText: 'Examples'),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Protected'),
                      subtitle: const Text(
                        'Warn before this word is changed in the future.',
                      ),
                      value: _protected,
                      onChanged: (value) {
                        setDialogState(() {
                          _protected = value ?? false;
                        });
                      },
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

                    final wasProtected = (item['protected'] as int?) == 1;

                    // A protected word requires explicit confirmation before
                    // any of its data can be changed.
                    if (wasProtected) {
                      final confirmed = await _showProtectedWordWarning(
                        item['english'] ?? 'this word',
                      );

                      if (!confirmed) return;
                    }

                    await DatabaseHelper.instance.updateEntry(
                      item['id'] as int,
                      eng,
                      und,
                      type,
                      notes,
                      examples,
                      protected: _protected,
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

  Future<bool> _showProtectedWordWarning(String word) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (warningCtx) {
        return AlertDialog(
          title: const Text('Protected Word'),
          content: Text(
            'Are you sure you want to change this word, it was used in one of the texts?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(warningCtx, false),
              child: const Text('No'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(warningCtx, true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  void _clearForm() {
    _englishController.clear();
    _undinianController.clear();
    _notesController.clear();
    _examplesController.clear();
    _customWordTypeController.clear();
    _selectedWordType = 'Noun';
    _protected = false;
  }

  @override
  Widget build(BuildContext context) {
    final Widget mainContentColumn = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Undinian Lexicon Browser', 
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  fontSize: 16,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.psychology_outlined, 
                      color: Colors.deepPurple,
                    ),
                    onPressed: () => _handleGeneratorDialog(),
                    tooltip: 'Generate Undinian Word',
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.playlist_add, 
                      color: Colors.deepPurple,
                    ),
                    onPressed: _showAddEntryDialog,
                    tooltip: 'Add Entry',
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12.0, 
            vertical: 4.0,
          ),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: const InputDecoration(
              labelText: 'Search terms...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        
        // --- FILTER CHIPS ---
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12.0, 
            vertical: 6.0,
          ),
          child: SizedBox(
            width: double.maxFinite,
            child: Wrap(
              spacing: 6.0,
              runSpacing: 4.0,
              children: _wordTypes.map((type) {
                if (type == 'Other...') return const SizedBox.shrink();
                final isSelected = _selectedFilters.contains(type);
                
                return FilterChip(
                  label: Text(type, style: const TextStyle(fontSize: 12)),
                  selected: isSelected,
                  selectedColor: Colors.deepPurple.withOpacity(0.25),
                  checkmarkColor: Colors.deepPurple,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6.0, 
                    vertical: 2.0,
                  ),
                  onSelected: (bool selected) {
                    setState(() {
                      if (selected) { 
                        _selectedFilters.add(type); 
                      } else { 
                        _selectedFilters.remove(type); 
                      }
                    });
                    _refreshList(filter: _searchController.text);
                  },
                );
              }).toList(),
            ),
          ),
        ),
        
        const Divider(height: 1),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _entriesList.isEmpty
                  ? const Center(child: Text('No coordinates found.'))
                  : ListView.builder(
                      itemCount: _entriesList.length,
                      itemBuilder: (context, index) {
                        final item = _entriesList[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 8, 
                            vertical: 4,
                          ),
                          child: ListTile(
                            dense: true,
                            title: Text(
                              item['english'] ?? '', 
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              item['undinian'] ?? '', 
                              style: _ipaStyle,
                            ),
                            trailing: Text(
                              item['word_type'] ?? '', 
                              style: const TextStyle(
                                color: Colors.grey, 
                                fontSize: 11,
                              ),
                            ),
                            onTap: () => _showDetailsPopup(item),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );

    // --- CONDITIONAL WRAPPING ---
    if (widget.isSidebar) {
      return Container(
        color: Theme.of(context).cardColor,
        child: mainContentColumn,
      );
    } else {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Standalone Dictionary Explorer'),
          actions: [
             IconButton(
              icon: const Icon(Icons.grid_on_rounded),
              tooltip: 'Export CSV Spreadsheet',
              onPressed: () => _showCsvOptionsDialog(),
            ),

            // PRINTER ACTION ICON HOOK
            IconButton(
              icon: const Icon(Icons.print_rounded),
              tooltip: 'Export / Print PDF',
              onPressed: () => _showPrintOptionsDialog(),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: mainContentColumn,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _englishController.dispose();
    _undinianController.dispose();
    _notesController.dispose();
    _examplesController.dispose();
    _customWordTypeController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _showPrintOptionsDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('Export Dictionary to PDF'),
          content: const Text(
            'Choose whether you want to print the complete dictionary '
            'or only apply the current filtered search items.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            // CHOICE 1: Print Active Filter State Records Only
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogCtx);
                await PdfHelper.generateDictionaryPdf(
                  entries: _entriesList, 
                  printAll: false,
                );
              },
              child: const Text('Filtered Only'),
            ),
            // CHOICE 2: Print Global Unfiltered Collection Rows
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(dialogCtx);
                final allEntries = await DatabaseHelper.instance.getEntries(
                  searchVal: '',
                );
                await PdfHelper.generateDictionaryPdf(
                  entries: allEntries, 
                  printAll: true,
                );
              },
              child: const Text('Print Whole Dictionary'),
            ),
          ],
        );
      },
    );
  }

  void _showCsvOptionsDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('Export Dictionary to CSV'),
          content: const Text(
            'Choose whether you want to generate a CSV spreadsheet '
            'of the complete dictionary records or only apply the '
            'current filtered active search coordinates.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            // CHOICE 1: Filtered Selection Dataset Only
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogCtx);
                await CsvHelper.generateDictionaryCsv(
                  entries: _entriesList,
                  isAll: false,
                );
              },
              child: const Text('Filtered Only'),
            ),
            // CHOICE 2: Complete Global Data Logs
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(dialogCtx);
                final allEntries = await DatabaseHelper.instance.getEntries(
                  searchVal: '',
                );
                await CsvHelper.generateDictionaryCsv(
                  entries: allEntries,
                  isAll: true,
                );
              },
              child: const Text('Export Whole Dictionary'),
            ),
          ],
        );
      },
    );
  }
}