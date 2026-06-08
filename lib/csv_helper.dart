import 'dart:convert';
import 'dart:typed_data';
import 'package:csv/csv.dart'; // Core formal library package
import 'package:printing/printing.dart';

class CsvHelper {
  static Future<void> generateDictionaryCsv({
    required List<Map<String, dynamic>> entries,
    required bool isAll,
  }) async {
    final List<List<dynamic>> csvRows = [];

    // 1. Establish structural table header indices
    csvRows.add([
      'English', 
      'Undinian', 
      'Word Type', 
      'Notes', 
      'Example Sentences',
    ]);

    // 2. Map structural database fields sequentially
    for (var item in entries) {
      csvRows.add([
        item['english'] ?? '',
        item['undinian'] ?? '',
        item['word_type'] ?? '',
        item['notes'] ?? '',
        item['example_sentences'] ?? '',
      ]);
    }

    // 3. FIXED: Use the new unified 'Csv().encode()' codec handler configuration
    String csvString =  Csv().encode(csvRows);

    // 4. Transform string representations into transportable payload formats
    final List<int> fileBytes = utf8.encode(csvString);

    // 5. Present native file routing options windows
    final fileName = isAll ? 'Full_Dictionary.csv' : 'Filtered_Dictionary.csv';
    await Printing.sharePdf(
      bytes: Uint8List.fromList(fileBytes),
      filename: fileName,
    );
  }
}
