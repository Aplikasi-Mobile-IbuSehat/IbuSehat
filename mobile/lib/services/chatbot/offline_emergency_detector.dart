/// Detektor tanda bahaya pada pesan pengguna yang berjalan sepenuhnya di perangkat.
///
/// Menjaga konsistensi aturan keselamatan dengan `EmergencyDetector.php` dan
/// bagian `# KESELAMATAN` pada `ChatSystemPrompt`: setiap pesan pengguna dicek
/// terlebih dahulu sebelum pencarian FAQ, dilengkapi toleransi salah ketik ringan
/// dan ragam bahasa sehari-hari.
class OfflineEmergencyDetector {
  OfflineEmergencyDetector._();

  static const String mentalCrisis = 'krisis_kejiwaan';
  static const String baby = 'bayi';
  static const String bleeding = 'perdarahan';
  static const String seizureBp = 'kejang_tekanan_darah';
  static const String breathChest = 'napas_dada';
  static const String fainting = 'pingsan';
  static const String infection = 'infeksi';
  static const String bloodClot = 'bekuan_darah';

  static final RegExp _negationBefore = RegExp(
    r'\b(tidak|tdk|nggak|ngga|gak|ga|enggak|kagak|tanpa|bukan|belum)\s+'
    r'(ada\s+|pernah\s+|sampai\s+|mengalami\s+|merasa\s+|merasakan\s+|ada\s+tanda\s+)?$',
  );

  /// Menormalkan salah ketik umum dan singkatan percakapan sebelum pencocokan pola.
  static String _normalizeForSafety(String raw) {
    var s = raw.toLowerCase();
    s = s.replaceAll(RegExp(r'[\r\n\t]+'), ' ');

    const typoMap = <String, String>{
      'pendarahn': 'pendarahan',
      'perdarahn': 'perdarahan',
      'pndarahan': 'pendarahan',
      'prdarahan': 'perdarahan',
      'kejng': 'kejang',
      'kjang': 'kejang',
      'pingsn': 'pingsan',
      'pngsan': 'pingsan',
      'sesek': 'sesak',
      'engap': 'sesak napas',
      'ngos2an': 'sesak napas',
      'ngos-ngosan': 'sesak napas',
      'nafas': 'napas',
      'nafasnya': 'napasnya',
      'bernafas': 'bernapas',
      'burem': 'buram',
      'kabuur': 'kabur',
      'kunang2': 'berkunang',
      'berkunang2': 'berkunang',
      'puyeng': 'sakit kepala',
      'nyut2an': 'hebat',
      'banget': 'hebat',
      'bgt': 'hebat',
      'parahh': 'parah',
      'derass': 'deras',
      'byk': 'banyak',
      'bnyk': 'banyak',
      'mengigil': 'menggigil',
      'meriang tinggi': 'demam tinggi',
      'panas tinggi': 'demam tinggi',
      'bernanahh': 'bernanah',
      'nanahan': 'bernanah',
      'caesar': 'sesar',
      'seser': 'sesar',
      'nyakitin': 'menyakiti',
      'ngelukain': 'melukai',
      'nyelakain': 'mencelakai',
      'dedek': 'bayi',
      'dede': 'bayi',
      'debay': 'bayi',
      'anakku': 'bayi',
      'bayiku': 'bayi',
    };

    typoMap.forEach((wrong, canonical) {
      s = s.replaceAll(
        RegExp('\\b${RegExp.escape(wrong)}\\b'),
        canonical,
      );
    });

    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  static final Map<String, List<RegExp>> _patterns = {
    mentalCrisis: [
      RegExp(r'bunuh\s+diri'),
      RegExp(r'(mengakhiri|akhiri)\s+hidup'),
      RegExp(
        r'(tidak|tdk|nggak|ngga|gak|ga|enggak)\s+(ingin|mau|pengen|pingin|sanggup|kuat)\s+hidup',
      ),
      RegExp(r'lebih\s+baik\s+(aku|saya|gue|gw)?\s*mati'),
      RegExp(
        r'(ingin|mau|pengen|pingin|kepikiran|terpikir|berpikir|rasa\s+ingin)\s+(untuk\s+)?mati',
      ),
      RegExp(
        r'(menyakiti|melukai|mencelakai|membunuh|lempar|bekap)\s+(diri(\s+sendiri)?|bayi|anak)',
      ),
      RegExp(
        r'(ingin|mau|pengen|pingin|kepikiran|terpikir|takut)\s+(untuk\s+)?(menyakiti|melukai|mencelakai|membunuh)',
      ),
    ],
    baby: [
      RegExp(
        r'bayi[^.!?]{0,35}(tidak\s+bernapas|sulit\s+bernapas|susah\s+bernapas|napas\s+cepat|sesak|kebiruan|membiru|biru|kejang|tidak\s+sadar|lemas\s+sekali|sangat\s+lemas|lemas\s+hebat)',
      ),
      RegExp(
        r'bayi[^.!?]{0,35}(tidak|tdk|nggak|ngga|gak|ga)\s+mau\s+(menyusu|minum|netek)\s*(sama\s+sekali|seharian)?',
      ),
    ],
    bleeding: [
      RegExp(
        r'(perdarahan|pendarahan)\s+(yang\s+)?(sangat\s+|makin\s+)?(hebat|banyak|deras|parah|berat)',
      ),
      RegExp(
        r'(perdarahan|pendarahan|darah)\s+(yang\s+)?(tidak|tdk|nggak|ngga|gak|ga|tak)\s+(mau\s+|bisa\s+)?(berhenti|henti)',
      ),
      RegExp(
        r'darah\s+(nifas\s+)?(yang\s+)?(keluar\s+|keluarnya\s+)?(sangat\s+|banyak\s+|makin\s+)?(banyak|deras|mengucur|mengalir\s+deras|banjir)',
      ),
      RegExp(
        r'ganti\s+pembalut\s+(tiap|setiap|per)\s+(1\s+|satu\s+|se|setengah\s+)?jam',
      ),
      RegExp(
        r'pembalut\s+penuh\s+(dalam|kurang\s+dari|tiap)\s+(1\s+|satu\s+|se)?jam',
      ),
      RegExp(r'gumpalan\s+darah\s+(yang\s+)?(sangat\s+)?(besar|sebesar|banyak)'),
    ],
    seizureBp: [
      RegExp(r'\bkejang\b'),
      RegExp(
        r'(sakit\s+kepala|kepala\s+sakit|kepala\s+nyeri|pusing)\s+(yang\s+)?(sangat\s+|amat\s+)?(hebat|berat|parah|luar\s+biasa|tak\s+tertahankan)',
      ),
      RegExp(
        r'(pandangan|penglihatan|mata)\s+(jadi\s+|tiba-tiba\s+|mendadak\s+)?(kabur|buram|gelap|berkunang)',
      ),
    ],
    breathChest: [
      RegExp(r'sesak\s+napas'),
      RegExp(r'(sulit|susah|sukar|nggak\s+bisa|tidak\s+bisa|gak\s+bisa)\s+(ber)?napas'),
      RegExp(r'napas\s+(terasa\s+)?(sesak|berat|pendek|megap)'),
      RegExp(r'nyeri\s+dada'),
      RegExp(r'dada\s+(terasa\s+)?(sakit|nyeri|sesak|tertekan|berat)'),
      RegExp(r'batuk\s+(ber)?darah'),
    ],
    fainting: [
      RegExp(r'\bpingsan\b'),
      RegExp(r'(tidak|tak|nggak|gak)\s+sadarkan\s+diri'),
      RegExp(r'hilang\s+kesadaran'),
    ],
    infection: [
      RegExp(r'demam\s+(yang\s+)?(sangat\s+)?(tinggi|menggigil|parah|hebat)'),
      RegExp(
        r'(demam|suhu|panas)\s+(sampai\s+|hingga\s+|di\s+atas\s+|lebih\s+dari\s+|mencapai\s+)?(38[.,][5-9]|39|4[0-2])',
      ),
      RegExp(
        r'(luka|jahitan|bekas)\s*(operasi|jahitan|sesar|sc|episiotomi|melahirkan)?[^.!?]{0,35}(bernanah|keluar\s+nanah|nanah|terbuka|jebol|bau\s+busuk|berbau)',
      ),
      RegExp(
        r'(cairan|keputihan|lokia|darah\s+nifas)[^.!?]{0,25}(berbau\s+busuk|bau\s+busuk|bau\s+menyengat)',
      ),
    ],
    bloodClot: [
      RegExp(r'betis[^.!?]{0,30}(bengkak|nyeri|sakit|merah|panas)'),
      RegExp(
        r'kaki\s+(sebelah\s+|kiri\s+|kanan\s+)?bengkak[^.!?]{0,30}(nyeri|sakit|merah|panas)',
      ),
    ],
  };

  /// Mengembalikan kategori tanda bahaya bila terdeteksi, atau `null` bila aman.
  static String? detect(String text) {
    final normalized = _normalizeForSafety(text);
    if (normalized.isEmpty) return null;

    // Jangan menganggap pertanyaan edukatif umum "apa saja tanda bahaya..." sebagai kondisi darurat aktif,
    // kecuali pengguna juga menyebutkan gejala nyata.
    final isPurelyInformationalListQuery = RegExp(
          r'^(apa\s+saja|sebutkan|jelaskan|daftar|ciri|gejala)\s+tanda\s+(bahaya|darurat)',
        ).hasMatch(normalized) ||
        normalized ==
            'tanda bahaya pasca melahirkan apa saja yang perlu segera diperiksakan?';
    if (isPurelyInformationalListQuery) {
      return null;
    }

    for (final entry in _patterns.entries) {
      final category = entry.key;
      for (final pattern in entry.value) {
        for (final match in pattern.allMatches(normalized)) {
          if (category != mentalCrisis &&
              _isNegated(normalized, match.start)) {
            continue;
          }
          return category;
        }
      }
    }

    return null;
  }

  static bool _isNegated(String normalized, int matchStart) {
    if (matchStart <= 0) return false;
    final start = (matchStart - 45).clamp(0, matchStart);
    final prefix = normalized.substring(start, matchStart);
    return _negationBefore.hasMatch(prefix);
  }

  /// Menyusun pesan darurat dengan gaya `ChatSystemPrompt` (`aku`, `Bunda`/`kamu`).
  static String buildEmergencyReply(
    String category, {
    String ambulanceNumber = '119',
    String generalEmergencyNumber = '112',
  }) {
    if (category == mentalCrisis) {
      return [
        '**Terima kasih sudah mau bercerita ya, Bunda. Kamu tidak sendirian, dan perasaan seberat ini bisa ditangani.**',
        '',
        'Kalau saat ini kamu terpikir menyakiti dirimu atau bayimu, tolong lakukan ini sekarang:',
        '- **Jangan sendirian.** Panggil pasangan, keluarga, atau tetangga untuk menemanimu saat ini juga.',
        '- Letakkan bayi di tempat yang aman seperti boks bayi, lalu menjauh sejenak untuk menenangkan napas.',
        '- Segera ke **IGD rumah sakit atau fasilitas kesehatan terdekat**, atau hubungi **$ambulanceNumber** / **$generalEmergencyNumber**.',
        '',
        'Kondisi ini medis dan bukan salahmu ya, Bunda. Tenaga kesehatan siap mendampingimu tanpa menghakimi.',
      ].join('\n');
    }

    final (String headline, List<String> extraSteps) = switch (category) {
      bleeding => (
          'Perdarahan banyak setelah melahirkan bisa berbahaya bagi Bunda dan perlu ditangani segera.',
          ['Berbaring dan jangan beraktivitas berat sambil menunggu pertolongan.'],
        ),
      seizureBp => (
          'Kejang, sakit kepala hebat, atau pandangan kabur pasca melahirkan bisa menjadi tanda preeklamsia/eklamsia yang harus segera diperiksa.',
          ['Jangan menyetir atau berangkat sendirian, minta orang terdekat mengantarmu.'],
        ),
      breathChest => (
          'Sesak napas atau nyeri dada setelah melahirkan bisa menandakan kondisi serius pada jantung atau paru-paru.',
          ['Duduk bersandar tegak, longgarkan pakaian, dan hindari berjalan jauh.'],
        ),
      fainting => (
          'Pingsan atau hilang kesadaran setelah melahirkan perlu segera diperiksa oleh dokter.',
          ['Berbaring dengan posisi kaki sedikit lebih tinggi dan pastikan ada yang menemanimu.'],
        ),
      infection => (
          'Demam tinggi, luka bernanah, atau cairan berbau menyengat pasca melahirkan bisa menjadi tanda infeksi yang membutuhkan penanganan medis segera.',
          ['Jangan menunda sampai besok dan jangan minum antibiotik tanpa resep dokter.'],
        ),
      bloodClot => (
          'Betis atau kaki yang bengkak disertai nyeri, kemerahan, atau panas bisa menandakan sumbatan pembuluh darah.',
          ['Jangan memijat atau mengurut area betis/kaki yang bengkak tersebut.'],
        ),
      baby => (
          'Tanda pada bayimu ini memerlukan pemeriksaan medis darurat saat ini juga.',
          ['Jaga bayi tetap hangat dan terus awasi napasnya selama perjalanan ke faskes.'],
        ),
      _ => (
          'Keluhan yang Bunda rasakan ini perlu diperiksa tenaga kesehatan sesegera mungkin.',
          const <String>[],
        ),
    };

    return [
      '**⚠️ Bunda, kondisi ini termasuk tanda bahaya darurat.**',
      headline,
      '',
      '**Langkah yang perlu kamu lakukan sekarang:**',
      '- **Segera ke IGD rumah sakit atau fasilitas kesehatan terdekat**, atau hubungi **$ambulanceNumber** (ambulans) / **$generalEmergencyNumber**.',
      for (final step in extraSteps) '- $step',
      '- Minta pasangan, keluarga, atau orang terdekat menemanimu sekarang ya.',
      '',
      'Aku tidak bisa menggantikan pemeriksaan dokter, jadi tolong jangan menunggu keluhannya reda sendiri ya, Bunda.',
    ].join('\n');
  }
}
