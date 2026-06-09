import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'database_helper.dart';

class ImportView extends StatefulWidget {
  const ImportView({super.key});

  @override
  State<ImportView> createState() => _ImportViewState();
}

class _ImportViewState extends State<ImportView> {
  bool _isProcessing = false;

  final List<List<String>> _validRowsToImport = [];
  final List<String> _skippedMalformedRows = [];
  final List<String> _skippedDuplicateRows = [];

  Future<void> _pickAndProcessCsv() async {
    setState(() {
      _isProcessing = true;
      _validRowsToImport.clear();
      _skippedMalformedRows.clear();
      _skippedDuplicateRows.clear();
    });

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (result == null || result.files.single.path == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final file = File(result.files.single.path!);
      final csvContent = await file.readAsString();

      List<List<dynamic>> parsedRows;
      try {
        parsedRows =  Csv().decode(csvContent);
      } catch (e) {
        _showCriticalError(
          'Invalid CSV Format',
          'The file structure is corrupted and cannot be read.',
        );
        return;
      }

      if (parsedRows.isEmpty || parsedRows.length <= 1) {
        _showCriticalError(
          'Empty File',
          'The selected file contains no data rows to process.',
        );
        return;
      }

      // --- STEP 1: DYNAMIC HEADER VALIDATION & INDEX MAPPING ---
      // Read the very first row and normalize text to lowercase for comparison
      final List<String> headers = parsedRows[0]
          .map((h) => h.toString().toLowerCase().trim())
          .toList();

      // Dynamically locate where columns live based on their literal names
      final int engIdx = headers.indexOf('english');
      final int undIdx = headers.indexOf('undinian');
      int typeIdx = headers.indexOf('word type');
      if (typeIdx == -1)
        typeIdx = headers.indexOf('type'); // Fallback alternative

      final int notesIdx = headers.indexOf('notes');
      int examplesIdx = headers.indexOf('example sentences');
      if (examplesIdx == -1) examplesIdx = headers.indexOf('examples');
      if (examplesIdx == -1) examplesIdx = headers.indexOf('example');

      // HEAVIER RESTRICTION: Reject file completely if required names are missing
      if (engIdx == -1 || undIdx == -1 || typeIdx == -1) {
        _showCriticalError(
          'Missing Required Columns',
          'The CSV is missing required column headers.\n'
              'Ensure your file has: "English", "Undinian", and "Word Type" at the top.',
        );
        return;
      }

      // --- STEP 2: ROW DATA PARSING VIA DYNAMIC INDICES ---
      final dataRows = parsedRows.skip(1);
      int positionCounter = 2;

      for (var row in dataRows) {
        // Ensure row has enough columns to cover the highest required index found
        final int requiredBound = [
          engIdx,
          undIdx,
          typeIdx,
        ].reduce((a, b) => a > b ? a : b);

        if (row.length <= requiredBound) {
          _skippedMalformedRows.add(
            'Line $positionCounter: Mismatched row width (Shorter than headers expects).',
          );
          positionCounter++;
          continue;
        }

        // Dynamically extract values based on our mapped header locations
        final String eng = row[engIdx]?.toString().trim() ?? '';
        final String und = row[undIdx]?.toString().trim() ?? '';
        final String type = row[typeIdx]?.toString().trim() ?? '';

        final String notes = (notesIdx != -1 && notesIdx < row.length)
            ? row[notesIdx]?.toString().trim() ?? ''
            : '';
        final String examples = (examplesIdx != -1 && examplesIdx < row.length)
            ? row[examplesIdx]?.toString().trim() ?? ''
            : '';

        // HARD DATA CHECK: Reject if essential cells evaluate to blank values
        if (eng.isEmpty ||
            und.isEmpty ||
            type.isEmpty ||
            eng == '""' ||
            und == '""') {
          _skippedMalformedRows.add(
            'Line $positionCounter: Empty value found inside a required column.',
          );
          positionCounter++;
          continue;
        }

        final cleanType = type[0].toUpperCase() + type.substring(1).toLowerCase();

        // Cross-reference SQLite unique constraints
        final isDuplicate = await DatabaseHelper.instance.doesWordExist(
          eng,
          und,
        );

        if (isDuplicate) {
          _skippedDuplicateRows.add(
            'Line $positionCounter: "$eng" or "$und" already matches a record.',
          );
        } else {
          _validRowsToImport.add([eng, und, cleanType, notes, examples]);
        }

        positionCounter++;
      }

      if (_validRowsToImport.isEmpty) {
        _showCriticalError(
          'File Rejected',
          'Every record in this file is invalid or already exists in the database.',
        );
        return;
      }

      if (mounted) {
        _showReportDialog();
      }
    } catch (e) {
      _showCriticalError('Verification Failed', e.toString());
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  void _showCriticalError(String title, String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(color: Colors.red)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showReportDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('CSV Import Audit Report'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ready to Import: ${_validRowsToImport.length} records.',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                  const Divider(),

                  if (_skippedDuplicateRows.isNotEmpty) ...[
                    Text(
                      'Skipped Duplicates (${_skippedDuplicateRows.length}):',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 120,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.orange.shade200),
                        color: Colors.orange.shade50,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _skippedDuplicateRows.length,
                        itemBuilder: (c, i) => Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Text(
                            _skippedDuplicateRows[i],
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (_skippedMalformedRows.isNotEmpty) ...[
                    Text(
                      'Skipped Malformed Rows (${_skippedMalformedRows.length}):',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 120,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.red.shade200),
                        color: Colors.red.shade50,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _skippedMalformedRows.length,
                        itemBuilder: (c, i) => Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Text(
                            _skippedMalformedRows[i],
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel Import'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                _executeDatabaseInsertion();
              },
              child: const Text('Confirm & Continue'),
            ),
          ],
        );
      },
    );
  }

  void _executeDatabaseInsertion() async {
    setState(() => _isProcessing = true);
    int successfullyInserted = 0;

    try {
      for (var row in _validRowsToImport) {
        await DatabaseHelper.instance.insertEntry(
          row[0], // Dynamic text extracted English literal
          row[1], // Dynamic text extracted Undinian phonetic literal
          row[2], // Word Type string literal
          row[3], // Notes string literal
          row[4], // Example Sentences string literal
        );
        successfullyInserted++;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully imported $successfullyInserted vocabulary rows.',
            ),
          ),
        );
      }
    } catch (dbError) {
      _showCriticalError(
        'Database Write Interrupted',
        'An error occurred while writing to SQLite: ${dbError.toString()}',
      );
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bulk CSV Loader Pipeline')),
      body: Center(
        child: _isProcessing
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Processing transaction data safely...'),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.upload_file_rounded,
                    size: 80,
                    color: Colors.deepPurple,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select a .csv file containing headers for:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    '"English", "Undinian", and "Word Type" (Order does not matter)',
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.file_open_rounded),
                    label: const Text('Select CSV File'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                    ),
                    onPressed: _pickAndProcessCsv,
                  ),
                ],
              ),
      ),
    );
  }
}
