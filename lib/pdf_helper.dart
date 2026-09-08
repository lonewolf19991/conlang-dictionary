import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static void _log(String message) {
    debugPrint('[PdfHelper] $message');
  }

  // Rasterizes Undinian font text into PNG bytes using ui.ParagraphBuilder 
  // to ensure ligatures render 100% identically to the app UI in glossing views.
  static Future<Uint8List> _renderUndinianToImage(String text, {double fontSize = 48.0}) async {
    try {
      final builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left,
          textDirection: ui.TextDirection.ltr,
        ),
      )
        ..pushStyle(ui.TextStyle(
          fontFamily: 'Undinian',
          fontSize: fontSize,
          color: const ui.Color(0xFF000000),
        ))
        ..addText(text);

      final paragraph = builder.build();
      paragraph.layout(const ui.ParagraphConstraints(width: 2000));

      final width = paragraph.maxIntrinsicWidth.ceil();
      final height = paragraph.height.ceil();

      if (width <= 0 || height <= 0) {
        return Uint8List(0);
      }

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(width + 10, height + 10);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      _log('Error rendering Undinian image: $e');
      return Uint8List(0);
    }
  }

  /// Dictionary View PDF Export (Table format with filtered/full selection support)[cite: 11]
  static Future<void> generateDictionaryPdf({
    required List<Map<String, dynamic>> entries,
    required bool printAll,
  }) async {
    _log('generateDictionaryPdf called with ${entries.length} entries (printAll: $printAll).');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    pdf.addPage(
      pw.MultiPage(
        maxPages: 500,
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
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
                    font: charisFont,
                  ),
                ),
                pw.Text(
                  'Total Entries: ${entries.length}',
                  style: pw.TextStyle(fontSize: 12, font: charisFont),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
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
              font: charisFont,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.deepPurple,
            ),
            cellStyle: pw.TextStyle(font: charisFont, fontSize: 11),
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

  /// Text Editor Workspace PDF Export[cite: 11]
  static Future<void> generateDocumentPdf({
    required String documentTitle,
    required String plainTextContent,
  }) async {
    _log('generateDocumentPdf called for: $documentTitle');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final List<String> paragraphs = plainTextContent.split('\n');
    final title = documentTitle.isEmpty ? 'Untitled Document' : documentTitle;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(54),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: charisFont,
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
                  font: charisFont,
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
      name: '${title.replaceAll(' ', '_')}.pdf',
    );
  }

  /// Linguistic Glossing Tool PDF Export (with rasterized script ligatures)[cite: 10]
  static Future<void> generateGlossingPdf({
    List<Map<String, String>>? glossingEntries,
    dynamic glossingRows,
    String? documentTitle,
    String? title,
  }) async {
    _log('generateGlossingPdf called.');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final docTitle = documentTitle ?? title ?? 'Linguistic Glossing Analysis';

    List<Map<String, String>> normalizedEntries = [];
    List<Uint8List?> undinianImages = [];

    if (glossingRows != null) {
      for (var row in glossingRows) {
        try {
          final uText = row.undinian.text ?? '';
          final iText = row.ipa.text ?? '';
          final lText = row.leipzig.text ?? '';
          final eText = row.english.text ?? '';

          normalizedEntries.add({
            'undinian': uText,
            'ipa': iText,
            'leipzig': lText,
            'english': eText,
          });

          if (uText.isNotEmpty) {
            final imgBytes = await _renderUndinianToImage(uText);
            undinianImages.add(imgBytes);
          } else {
            undinianImages.add(null);
          }
        } catch (_) {}
      }
    } else if (glossingEntries != null) {
      for (var entry in glossingEntries) {
        final uText = entry['undinian'] ?? '';
        normalizedEntries.add(entry);
        if (uText.isNotEmpty) {
          final imgBytes = await _renderUndinianToImage(uText);
          undinianImages.add(imgBytes);
        } else {
          undinianImages.add(null);
        }
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            docTitle,
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              font: charisFont,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 1.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),
          ...normalizedEntries.asMap().entries.map((mapEntry) {
            final index = mapEntry.key;
            final entry = mapEntry.value;

            final undinianText = entry['undinian'] ?? '';
            final ipaText = entry['ipa'] ?? '';
            final leipzigText = entry['leipzig'] ?? '';
            final englishText = entry['english'] ?? '';
            final uImage = (index < undinianImages.length) ? undinianImages[index] : null;

            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 20),
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300, width: 1),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Translation Set ${index + 1}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                      font: charisFont,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  if (uImage != null && uImage.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            'Undinian Text:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Image(
                            pw.MemoryImage(uImage),
                            height: 24,
                            alignment: pw.Alignment.centerLeft,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ] else if (undinianText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            'Undinian Text:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            undinianText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (ipaText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            'IPA Pronunciation:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            ipaText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                              fontStyle: pw.FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (leipzigText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            'Leipzig Notation:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            leipzigText,
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  if (englishText.isNotEmpty) ...[
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.SizedBox(
                          width: 90,
                          child: pw.Text(
                            'English Translation:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              font: charisFont,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            '‘$englishText’',
                            style: pw.TextStyle(
                              font: charisFont,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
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