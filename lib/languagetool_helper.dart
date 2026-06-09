import 'package:dio/dio.dart';

class LanguageToolMatch {
  final String message;
  final String shortMessage;
  final int offset;
  final int length;
  final List<String> replacements;
  final String contextText;

  LanguageToolMatch({
    required this.message,
    required this.shortMessage,
    required this.offset,
    required this.length,
    required this.replacements,
    required this.contextText,
  });

  factory LanguageToolMatch.fromJson(Map<String, dynamic> json) {
    final List<dynamic> reps = json['replacements'] ?? [];
    return LanguageToolMatch(
      message: json['message'] ?? '',
      shortMessage: json['shortMessage'] ?? '',
      offset: json['offset'] ?? 0,
      length: json['length'] ?? 0,
      replacements: reps.map((e) => e['value'].toString()).toList(),
      contextText: json['context']?['text'] ?? '',
    );
  }
}

class LanguageToolHelper {
  static final Dio _dio = Dio();

  static Future<List<LanguageToolMatch>> checkEnglishText(String text) async {
    if (text.trim().isEmpty) return [];

    try {
      // FIXED: Wrap the data map inside Transformer.urlEncodeMap() 
      // This physically encodes the parameters into a true URL form stream,
      // completely satisfying the cloud router and clearing the 405 exception.
      final response = await _dio.post(
        'https://api.languagetool.org/v2/check',
        data: Transformer.urlEncodeMap({
          'text': text,
          'language': 'en-US',
        }),
        options: Options(
          contentType: Headers.formUrlEncodedContentType, // Standard package constant
          responseType: ResponseType.json,
        ),
      );

      // DEBUG: Print the entire response
    print("LanguageTool Response Status: ${response.statusCode}");
    print("LanguageTool Full Response: ${response.data}");

      if (response.statusCode == 200 && response.data != null) {
        final List<dynamic> matches = response.data['matches'] ?? [];
        print("Matches Found: ${matches.length}");
        return matches.map((m) => LanguageToolMatch.fromJson(m)).toList();
      }
    } catch (e) {
      print("LanguageTool Analysis System Error: $e");
      return [];
    }
    return [];
  }
}
