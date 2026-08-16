import 'database_helper.dart';

class UndinionStatistics {
  final List<Map<String, dynamic>> _entries;

  UndinionStatistics(this._entries);

  /// Factory to load statistics from database
  static Future<UndinionStatistics> loadFromDatabase() async {
    final entries = await DatabaseHelper.instance.getEntries();
    return UndinionStatistics(entries);
  }

  /// Total number of words in dictionary
  int getTotalWords() => _entries.length;

  /// Get word count by type
  Map<String, int> getWordsByType() {
    final counts = <String, int>{};
    for (var entry in _entries) {
      final type = entry['word_type'] ?? 'Unknown';
      counts[type] = (counts[type] ?? 0) + 1;
    }
    return counts;
  }

  /// Count usage of each IPA character in Undinian words
  Map<String, int> getIpaCharacterUsage() {
    final charCounts = <String, int>{};

    for (var entry in _entries) {
      final undinian = (entry['undinian'] ?? '').toString();
      
      // Count each character (excluding spaces and common punctuation)
      for (int i = 0; i < undinian.length; i++) {
        final char = undinian[i];
        
        // Skip spaces and punctuation
        if (char.trim().isEmpty || RegExp(r'[.,!?;:\-\(\)\[\]]').hasMatch(char)) {
          continue;
        }
        
        charCounts[char] = (charCounts[char] ?? 0) + 1;
      }
    }

    return charCounts;
  }

  /// Calculate average number of syllables per word
  double getAverageSyllables() {
    if (_entries.isEmpty) return 0.0;

    int totalSyllables = 0;
    
    for (var entry in _entries) {
      final undinian = (entry['undinian'] ?? '').toString();
      totalSyllables += _countSyllables(undinian);
    }

    return totalSyllables / _entries.length;
  }

  /// Count syllables in a word (approximation using vowel groups)
  static int _countSyllables(String word) {
    if (word.isEmpty) return 0;
    
    // Simple syllable counter: count vowel groups
    // Vowels in IPA and common romanization
    final vowelPattern = RegExp(r'[aeiouæøåɑɒɔɨɪʊʉəɐɞᶦᶧᶭᶻ]', caseSensitive: false);
    
    int syllableCount = 0;
    bool inVowelGroup = false;

    for (int i = 0; i < word.length; i++) {
      final char = word[i];
      
      if (vowelPattern.hasMatch(char)) {
        if (!inVowelGroup) {
          syllableCount++;
          inVowelGroup = true;
        }
      } else {
        inVowelGroup = false;
      }
    }

    // Words with no vowels get at least 1 syllable
    return syllableCount > 0 ? syllableCount : 1;
  }

  /// Get the most frequently used IPA character
  String getMostUsedCharacter() {
    final charUsage = getIpaCharacterUsage();
    if (charUsage.isEmpty) return 'N/A';

    String mostUsed = '';
    int maxCount = 0;

    charUsage.forEach((char, count) {
      if (count > maxCount) {
        maxCount = count;
        mostUsed = char;
      }
    });

    return mostUsed.isEmpty ? 'N/A' : mostUsed;
  }

  /// Get the least frequently used IPA character
  String getLeastUsedCharacter() {
    final charUsage = getIpaCharacterUsage();
    if (charUsage.isEmpty) return 'N/A';

    String leastUsed = '';
    int minCount = double.maxFinite.toInt();

    charUsage.forEach((char, count) {
      if (count < minCount) {
        minCount = count;
        leastUsed = char;
      }
    });

    return leastUsed.isEmpty ? 'N/A' : leastUsed;
  }

  /// Get top N characters by usage
  List<MapEntry<String, int>> getTopCharacters({int limit = 15}) {
    final charUsage = getIpaCharacterUsage();
    final sorted = charUsage.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sorted.take(limit).toList();
  }
}