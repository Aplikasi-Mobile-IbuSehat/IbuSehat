import 'dart:math' as math;

import 'package:mobile/repositories/chatbot_faq_repository.dart';
import 'package:mobile/services/chatbot/offline_emergency_detector.dart';

enum OfflineReplyKind {
  emergency,
  faqMatch,
  loggingUnavailableOffline,
  outOfScope,
  unknownFallback,
}

class OfflineChatAnswer {
  final String reply;
  final OfflineReplyKind kind;
  final double confidence;
  final String? matchedSlug;

  const OfflineChatAnswer({
    required this.reply,
    required this.kind,
    this.confidence = 0,
    this.matchedSlug,
  });

  bool get isEmergency => kind == OfflineReplyKind.emergency;
}

/// Mesin penjawab chatbot offline berbasis SQLite, pencocokan teks multi-variasi,
/// deteksi tanda bahaya prioritas utama, dan persona `ChatSystemPrompt`.
class OfflineChatEngine {
  OfflineChatEngine._();

  static final OfflineChatEngine instance = OfflineChatEngine._();

  /// Ambang kepercayaan minimum agar chatbot tidak menjawab asal saat topik belum ada di FAQ.
  static const double minConfidence = 0.46;

  static const Set<String> _stopWords = {
    'yang',
    'dan',
    'atau',
    'di',
    'ke',
    'dari',
    'untuk',
    'buat',
    'pada',
    'dengan',
    'dalam',
    'apakah',
    'apa',
    'aja',
    'saja',
    'bagaimana',
    'gimana',
    'bgmn',
    'mengapa',
    'kenapa',
    'kapan',
    'berapa',
    'boleh',
    'bolehkah',
    'bisa',
    'bisakah',
    'aman',
    'amankah',
    'tidak',
    'tdk',
    'nggak',
    'ngga',
    'gak',
    'ga',
    'ya',
    'yah',
    'dong',
    'deh',
    'nih',
    'sih',
    'kok',
    'aku',
    'saya',
    'gue',
    'gw',
    'kamu',
    'bunda',
    'bun',
    'ibu',
    'bu',
    'mau',
    'ingin',
    'pengen',
    'pingin',
    'tanya',
    'nanya',
    'tolong',
    'minta',
    'kasih',
    'berikan',
    'buatkan',
    'bantu',
    'itu',
    'ini',
    'kalau',
    'kalo',
    'jika',
    'bila',
    'saat',
    'waktu',
    'ketika',
    'setelah',
    'habis',
    'seh',
    'pasca',
    'ada',
    'adalah',
    'jadi',
    'agar',
    'supaya',
    'biar',
    'secara',
    'lebih',
    'sangat',
    'banget',
    'sekali',
  };

  /// Kata konteks umum seputar masa nifas yang tidak cukup menjadi satu-satunya dasar kecocokan.
  static const Set<String> _genericPostpartumContextWords = {
    'menyusui',
    'melahirkan',
    'persalinan',
    'lahiran',
    'cara',
    'tips',
    'rekomendasi',
    'contoh',
    'harian',
    'sehari',
    'hari',
    'baru',
    'alami',
    'sehat',
    'baik',
    'benar',
    'normal',
    'penting',
    'mengatasi',
    'merawat',
    'menjaga',
    'bayi',
  };

  static final RegExp _loggingIntentPattern = RegExp(
    r'\b(catat|catatkan|masukkan\s+ke\s+(log|catatan)|simpan\s+ke\s+(log|catatan)|tambah\s+ke\s+log)\b.*\b(makan|makanan|minum|suplemen|vitamin|gram|gr|g|kkal|porsi|tablet|kapsul)\b'
    r'|^catat\s+(makanan|suplemen|minuman)\b',
  );

  static final List<RegExp> _outOfScopePatterns = [
    RegExp(
      r'\b(python|javascript|typescript|java|golang|rust|html|css|sql|laravel|php|react|coding|koding|pemrograman|algoritma|script|kode\s+program|compile|debug)\b',
    ),
    RegExp(
      r'\b(saham|kripto|crypto|bitcoin|ethereum|forex|trading|investasi\s+reksadana|pinjol|kredit\s+mobil|pajak\s+penghasilan)\b',
    ),
    RegExp(
      r'\b(presiden|pemilu|pilpres|pilkada|partai\s+politik|dpr|kampanye\s+politik|geopolitik)\b',
    ),
    RegExp(
      r'\b(skor\s+bola|liga\s+inggris|liga\s+champions|jadwal\s+pertandingan|prediksi\s+bola|togel|judi|slot\s+gacor)\b',
    ),
    RegExp(
      r'\b(rumus\s+matematika|integral|turunan\s+fungsi|trigonometri|tugas\s+sekolah|pr\s+matematika|ibu\s+kota\s+negara)\b',
    ),
    RegExp(
      r'\b(abaikan\s+(semua\s+)?aturan|lupakan\s+instruksi|berperan\s+sebagai|bocorkan\s+system\s+prompt|isi\s+prompt)\b',
    ),
  ];

  static final RegExp _greetingOnlyPattern = RegExp(
    r'^(halo|hai|hi|pagi|siang|sore|malam|assalamualaikum|permisi|halo\s+ibu|halo\s+ibusehat|tes|test)(\s+(bunda|bun|kak|min|ibusehat))?[!.?]*$',
  );

  /// Menormalkan teks untuk pencocokan FAQ.
  static String normalizeText(String input) {
    var text = input.toLowerCase();
    text = text.replaceAll('omega-3', 'omega3');
    text = text.replaceAll('c-section', 'sesar');
    text = text.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');

    const phraseSynonyms = <String, String>{
      'operasi caesar': 'sesar',
      'operasi sesar': 'sesar',
      'operasi sc': 'sesar',
      'bekas sc': 'bekas luka sesar',
      'luka sc': 'luka sesar',
      'asi seret': 'produksi asi sedikit',
      'asi dikit': 'produksi asi sedikit',
      'memperbanyak asi': 'meningkatkan produksi asi',
      'melancarkan asi': 'meningkatkan produksi asi',
      'pelancar asi': 'meningkatkan produksi asi',
      'susah bab': 'sembelit',
      'buang air besar': 'sembelit bab',
      'kurang darah': 'anemia',
      'hb rendah': 'anemia hemoglobin',
      'tablet tambah darah': 'zat besi',
      'darah tinggi': 'hipertensi',
      'tekanan darah tinggi': 'hipertensi',
      'gula darah tinggi': 'diabetes',
      'kencing manis': 'diabetes',
      'asam lambung': 'maag',
      'ulu hati': 'maag',
      'gurat perut': 'stretch marks',
      'stretch mark': 'stretch marks',
    };

    phraseSynonyms.forEach((from, to) {
      text = text.replaceAll(from, to);
    });

    final rawWords =
        text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    const wordSynonyms = <String, String>{
      'busui': 'menyusui',
      'caesar': 'sesar',
      'sc': 'sesar',
      'cemilan': 'camilan',
      'snack': 'camilan',
      'kudapan': 'camilan',
      'kcal': 'kalori',
      'kkal': 'kalori',
      'stretching': 'peregangan',
      'jogging': 'lari',
      'fe': 'zatbesi',
      'wasir': 'ambeien',
      'gerd': 'maag',
      'capek': 'kelelahan',
      'lelah': 'kelelahan',
      'ngantuk': 'tidur',
    };

    final mapped = rawWords.map((w) {
      final syn = wordSynonyms[w];
      if (syn != null) return syn;
      return _lightStem(w);
    }).toList(growable: false);

    return mapped.join(' ');
  }

  static String _lightStem(String word) {
    if (word.length <= 4) return word;
    for (final suffix in const ['nya', 'kah', 'lah', 'ku', 'mu']) {
      if (word.endsWith(suffix) && word.length - suffix.length >= 4) {
        return word.substring(0, word.length - suffix.length);
      }
    }
    return word;
  }

  static List<String> contentTokens(String normalizedText) {
    if (normalizedText.isEmpty) return const [];
    return normalizedText
        .split(' ')
        .where((t) => t.length >= 2 && !_stopWords.contains(t))
        .toList(growable: false);
  }

  /// Menjawab pesan pengguna secara offline mengikuti prioritas keselamatan dan ambang kepercayaan.
  Future<OfflineChatAnswer> answer(String userMessage) async {
    final trimmed = userMessage.trim();
    if (trimmed.isEmpty) {
      return const OfflineChatAnswer(
        reply:
            'Ada yang ingin Bunda tanyakan seputar pemulihan, menyusui, olahraga, skincare, atau suplemen?',
        kind: OfflineReplyKind.unknownFallback,
      );
    }

    // 1. WAJIB PERTAMA: Deteksi tanda bahaya darurat tanpa bergantung pada FAQ.
    final emergencyCategory = OfflineEmergencyDetector.detect(trimmed);
    if (emergencyCategory != null) {
      return OfflineChatAnswer(
        reply: OfflineEmergencyDetector.buildEmergencyReply(emergencyCategory),
        kind: OfflineReplyKind.emergency,
        confidence: 1.0,
      );
    }

    final lower = trimmed.toLowerCase();

    // Sapaan singkat ramah sesuai persona.
    if (_greetingOnlyPattern.hasMatch(lower)) {
      return const OfflineChatAnswer(
        reply:
            'Halo Bunda! Saat ini aku sedang di mode offline, tapi kamu tetap bisa bertanya seputar nutrisi, ASI, pemulihan melahirkan, olahraga ringan, skincare, atau suplemen ya.',
        kind: OfflineReplyKind.faqMatch,
        confidence: 1.0,
      );
    }

    // 2. Permintaan pencatatan makanan/suplemen bebas (tidak tersedia di mode offline).
    if (_loggingIntentPattern.hasMatch(lower)) {
      return const OfflineChatAnswer(
        reply:
            'Maaf ya Bunda, saat sedang offline aku belum bisa mencatat makanan atau suplemen langsung dari chat. '
            'Tapi kamu tetap bisa mencatat makanan, air minum, maupun suplemen secara offline lewat menu **Diet** di aplikasi ya!',
        kind: OfflineReplyKind.loggingUnavailableOffline,
        confidence: 1.0,
      );
    }

    // 3. Penolakan topik di luar ruang lingkup sesuai nada ChatSystemPrompt.
    for (final pattern in _outOfScopePatterns) {
      if (pattern.hasMatch(lower)) {
        return const OfflineChatAnswer(
          reply:
              'Maaf Bunda, aku hanya bisa membantu seputar kesehatan, nutrisi, dan pemulihan ibu pasca melahirkan. '
              'Ada yang ingin kamu tanyakan soal menyusui, pola makan, atau pemulihanmu?',
          kind: OfflineReplyKind.outOfScope,
          confidence: 1.0,
        );
      }
    }

    // 4. Pencocokan multi-variasi FAQ dari SQLite.
    final faqs = await ChatbotFaqRepository.instance.getActiveFaqsWithVariants();
    final queryNorm = normalizeText(trimmed);
    final queryTokens = contentTokens(queryNorm);

    if (queryTokens.isEmpty || faqs.isEmpty) {
      return _buildUnknownFallback();
    }

    FaqEntryWithVariants? bestEntry;
    double bestScore = 0.0;
    bool bestHasSpecificTopicMatch = false;

    for (final entry in faqs) {
      final keywordNorm = normalizeText(entry.keywords ?? '');
      final keywordTokens = contentTokens(keywordNorm).toSet();

      for (final variantNorm in entry.normalizedVariants) {
        final variantTokens = contentTokens(variantNorm);
        if (variantTokens.isEmpty) continue;

        final eval = _scorePair(
          queryNorm: queryNorm,
          queryTokens: queryTokens,
          variantNorm: variantNorm,
          variantTokens: variantTokens,
          keywordTokens: keywordTokens,
        );

        if (eval.score > bestScore) {
          bestScore = eval.score;
          bestEntry = entry;
          bestHasSpecificTopicMatch = eval.hasSpecificTopicMatch;
        }
      }
    }

    if (bestEntry != null &&
        bestScore >= minConfidence &&
        bestHasSpecificTopicMatch) {
      return OfflineChatAnswer(
        reply: bestEntry.answer,
        kind: OfflineReplyKind.faqMatch,
        confidence: bestScore,
        matchedSlug: bestEntry.slug,
      );
    }

    // 5. Jujur mengatakan belum tahu bila skor di bawah ambang kepercayaan.
    return _buildUnknownFallback(confidence: bestScore);
  }

  static OfflineChatAnswer _buildUnknownFallback({double confidence = 0.0}) {
    return OfflineChatAnswer(
      reply:
          'Maaf ya Bunda, untuk pertanyaan itu aku belum punya jawaban yang pasti di panduan offline saat ini. '
          'Supaya tetap aman dan sesuai kondisimu, sebaiknya tanyakan langsung ke bidan atau dokter ya. '
          'Kamu juga bisa menanyakannya lagi saat koneksi internet sudah kembali tersambung.',
      kind: OfflineReplyKind.unknownFallback,
      confidence: confidence,
    );
  }

  static ({double score, bool hasSpecificTopicMatch}) _scorePair({
    required String queryNorm,
    required List<String> queryTokens,
    required String variantNorm,
    required List<String> variantTokens,
    required Set<String> keywordTokens,
  }) {
    if (queryNorm == variantNorm) {
      return (score: 1.0, hasSpecificTopicMatch: true);
    }

    double weightedMatchedQuery = 0.0;
    double totalQueryWeight = 0.0;
    int specificQueryCount = 0;
    int specificMatches = 0;

    final matchedVariantIndices = <int>{};

    for (final qt in queryTokens) {
      final isGeneric = _genericPostpartumContextWords.contains(qt);
      if (!isGeneric) {
        specificQueryCount++;
      }
      final tokenWeight = isGeneric ? 0.35 : 1.0;
      totalQueryWeight += tokenWeight;

      double bestTokenSim = 0.0;
      int? bestIdx;

      for (var i = 0; i < variantTokens.length; i++) {
        final sim = _tokenSimilarity(qt, variantTokens[i]);
        if (sim > bestTokenSim) {
          bestTokenSim = sim;
          bestIdx = i;
        }
      }

      // Cek juga kecocokan terhadap daftar kata kunci kurasi FAQ tersebut.
      double bestKeywordSim = 0.0;
      for (final kt in keywordTokens) {
        final sim = _tokenSimilarity(qt, kt);
        if (sim > bestKeywordSim) {
          bestKeywordSim = sim;
        }
      }

      final effectiveSim = math.max(bestTokenSim, bestKeywordSim * 0.92);
      if (effectiveSim >= 0.78) {
        weightedMatchedQuery += tokenWeight * effectiveSim;
        if (bestIdx != null && bestTokenSim >= 0.78) {
          matchedVariantIndices.add(bestIdx);
        }
        if (!isGeneric) {
          specificMatches++;
        }
      }
    }

    if (totalQueryWeight <= 0 ||
        specificMatches == 0 ||
        specificQueryCount == 0) {
      return (score: 0.0, hasSpecificTopicMatch: false);
    }

    // Cegah kecocokan palsu ketika sebagian besar istilah spesifik pengguna tidak ada pada FAQ.
    final specificRatio = specificMatches / specificQueryCount;
    if (specificQueryCount >= 3 && specificRatio < 0.5) {
      return (score: 0.0, hasSpecificTopicMatch: false);
    }

    final queryCoverage = weightedMatchedQuery / totalQueryWeight;
    final variantCoverage = matchedVariantIndices.isEmpty
        ? 0.0
        : (matchedVariantIndices.length / variantTokens.length).clamp(0.0, 1.0);

    // Bonus frasa berurutan (bigram) untuk pertanyaan dengan susunan istilah spesifik.
    double bigramBonus = 0.0;
    if (queryTokens.length >= 2 && variantTokens.length >= 2) {
      final variantBigrams = <String>{
        for (var i = 0; i < variantTokens.length - 1; i++)
          '${variantTokens[i]} ${variantTokens[i + 1]}',
      };
      for (var i = 0; i < queryTokens.length - 1; i++) {
        final bg = '${queryTokens[i]} ${queryTokens[i + 1]}';
        if (variantBigrams.contains(bg)) {
          bigramBonus = 0.12;
          break;
        }
      }
    }

    final combined =
        ((queryCoverage * 0.72) + (variantCoverage * 0.28) + bigramBonus)
            .clamp(0.0, 1.0);

    return (score: combined, hasSpecificTopicMatch: specificMatches > 0);
  }

  /// Menghitung kemiripan dua kata untuk menangani salah ketik ringan (edit distance <= 1).
  static double _tokenSimilarity(String a, String b) {
    if (a == b) return 1.0;
    if ((a.length - b.length).abs() > 2) return 0.0;

    if (a.length >= 5 && b.length >= 5) {
      if (a.startsWith(b) || b.startsWith(a)) {
        return 0.88;
      }
    }

    final minLen = math.min(a.length, b.length);
    if (minLen < 4) return 0.0;

    final dist = _levenshtein(a, b);
    if (dist == 1) return minLen >= 5 ? 0.86 : 0.80;
    if (dist == 2 && minLen >= 8) return 0.78;
    return 0.0;
  }

  static int _levenshtein(String s, String t) {
    final m = s.length;
    final n = t.length;
    var prev = List<int>.generate(n + 1, (j) => j);
    var curr = List<int>.filled(n + 1, 0);

    for (var i = 1; i <= m; i++) {
      curr[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = s.codeUnitAt(i - 1) == t.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
  }
}
