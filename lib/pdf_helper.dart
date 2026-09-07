import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:flutter/material.dart';

class PdfHelper {
  static Future<void> generateDictionaryPdf({
    required List<Map<String, dynamic>> entries,
    required bool printAll,
  }) async {
    final pdf = pw.Document();

    // 1. Load the system IPA font asset into memory for the PDF canvas
    final fontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
    final ipaFont = pw.Font.ttf(fontData);

    // 2. Build multi-page structured document layouts
    pdf.addPage(
      pw.MultiPage(
        maxPages: 500,
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          // Header Banner
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  printAll
                      ? 'Undinian Lexicon - Full Edition'
                      : 'Undinian Lexicon - Filtered Selection',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Total Entries: ${entries.length}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Core Data Layout Table
          pw.TableHelper.fromTextArray(
            headers: [
              'English Definition',
              'Undinian Phonetics',
              'Type',
              'Notes & Examples',
            ],
            data: entries.map((item) {
              final notes = item['notes'] ?? '';
              final examples = item['example_sentences'] ?? '';

              String details = notes;
              if (examples.isNotEmpty) {
                details += (details.isNotEmpty ? '\n' : '') + 'Ex: $examples';
              }
              if (details.isEmpty) details = '---';

              return [
                item['english'] ?? '---',
                item['undinian'] ?? '---',
                item['word_type'] ?? '---',
                details,
              ];
            }).toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.deepPurple,
            ),
            cellStyle: pw.TextStyle(font: ipaFont, fontSize: 11),
            cellAlignment: pw.Alignment.topLeft,
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1.5),
              3: const pw.FlexColumnWidth(3.5),
            },
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: printAll ? 'Full_Dictionary.pdf' : 'Filtered_Dictionary.pdf',
    );
  }

  static Future<void> generateDocumentPdf({
    required String documentTitle,
    required String plainTextContent,
  }) async {
    final pdf = pw.Document();

    final fontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
    final ipaFont = pw.Font.ttf(fontData);

    final List<String> paragraphs = plainTextContent.split('\n');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(54),
        build: (context) => [
          pw.Text(
            documentTitle.isEmpty ? 'Untitled Document' : documentTitle,
            style: pw.TextStyle(
              font: ipaFont,
              fontSize: 26,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 2, color: PdfColors.grey300),
          pw.SizedBox(height: 18),

          ...paragraphs.map((text) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8.0),
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  font: ipaFont,
                  fontSize: 12,
                  lineSpacing: 4,
                ),
              ),
            );
          }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${documentTitle.replaceAll(' ', '_')}.pdf',
    );
  }

  /// Generate a PDF for linguistic glossing with color-coded words and Undinian font support
  static Future<void> generateGlossingPdf({
    required dynamic glossingRows, // List<_GlossingRow> from glossing_view.dart
  }) async {
    final pdf = pw.Document();

    // Load Undinian font for PDF rendering
    late pw.Font undianianFont;
    try {
      final undianianFontData = await rootBundle.load('assets/fonts/undinian.ttf');
      undianianFont = pw.Font.ttf(undianianFontData);
    } catch (e) {
      debugPrint('WARNING: Could not load Undinian font for PDF: $e');
      debugPrint('Using default font instead. Undinian text may not render correctly.');
      // Fallback to default font
      undianianFont = pw.Font.helvetica();
    }

    // Load Charis font
    late pw.Font charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (e) {
      debugPrint('WARNING: Could not load Charis font for PDF: $e');
      charisFont = pw.Font.helvetica();
    }

    // Convert Flutter Colors to PDF colors
    PdfColor _colorToPdfColor(Color color) {
      return PdfColor.fromInt(color.value);
    }

    // Helper to build colored text rows
    List<pw.Widget> _buildColoredRow(
      String label,
      String text,
      Map<int, Color> wordColors,
      pw.Font font,
    ) {
      final words = text.split(' ').where((w) => w.isNotEmpty).toList();

      return [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey700,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Wrap(
          spacing: 4,
          runSpacing: 4,
          children: List.generate(
            words.length,
            (index) {
              final word = words[index];
              final color = wordColors[index];

              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3,
                ),
                decoration: color != null
                    ? pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(
                            color: _colorToPdfColor(color),
                            width: 2,
                          ),
                        ),
                      )
                    : null,
                child: pw.Text(
                  word,
                  style: pw.TextStyle(
                    font: font,
                    fontSize: 12,
                    color: color != null
                        ? _colorToPdfColor(color)
                        : PdfColors.black,
                    fontWeight: color != null ? pw.FontWeight.bold : null,
                  ),
                ),
              );
            },
          ),
        ),
        pw.SizedBox(height: 12),
      ];
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(50),
        build: (context) => [
          // Title
          pw.Text(
            'Linguistic Glossing Analysis',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              font: charisFont,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 1.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),

          // Build content for all glossing rows
          ...List.generate(glossingRows.length, (rowIndex) {
            final row = glossingRows[rowIndex];
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Row header
                pw.Text(
                  'Translation Set ${rowIndex + 1}',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                    font: charisFont,
                  ),
                ),
                pw.SizedBox(height: 10),

                // Undinian Row
                if (row.undinian.text.isNotEmpty)
                  ..._buildColoredRow(
                    'Undinian Text',
                    row.undinian.text,
                    row.undianianWordColors,
                    undianianFont,
                  ),

                // IPA Row
                if (row.ipa.text.isNotEmpty)
                  ..._buildColoredRow(
                    'IPA Pronunciation',
                    row.ipa.text,
                    row.ipaWordColors,
                    charisFont,
                  ),

                // Leipzig Row
                if (row.leipzig.text.isNotEmpty)
                  ..._buildColoredRow(
                    'Leipzig Notation',
                    row.leipzig.text,
                    row.leipzigWordColors,
                    charisFont,
                  ),

                // English Row
                if (row.english.text.isNotEmpty)
                  ..._buildColoredRow(
                    'English Translation',
                    row.english.text,
                    row.englishWordColors,
                    charisFont,
                  ),

                pw.SizedBox(height: 16),
              ],
            );
          }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Undinian_Glossing.pdf',
    );
  }
}
