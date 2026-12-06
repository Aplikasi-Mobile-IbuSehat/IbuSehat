const List<Map<String, Object?>> defaultChatbotFaqs = [
  {
    'id': 1,
    'slug': 'menu-harian-ibu-menyusui',
    'category': 'nutrisi',
    'canonical_question':
        'Buatkan contoh menu makan harian yang bergizi dan aman untuk ibu menyusui',
    'question_variants': [
      'Buatkan contoh menu makan harian yang bergizi dan aman untuk ibu menyusui',
      'Contoh menu makanan sehari-hari untuk busui',
      'Menu makan pagi siang malam ibu habis melahirkan',
      'Makan apa aja biar gizi ibu menyusui tercukupi?',
      'Rekomendasi menu harian sehat pasca persalinan',
    ],
    'keywords':
        'menu harian, makan sehari, gizi seimbang, sarapan, makan siang, makan malam, busui',
    'answer':
        'Berikut contoh menu harian sederhana yang bergizi untuk Bunda:\n'
        '- **Sarapan:** Oatmeal dengan potongan pisang dan telur rebus, atau nasi hangat dengan pepes tahu dan sayur bening bayam.\n'
        '- **Makan siang:** Nasi merah atau nasi putih, ikan kembung atau ayam panggang, tumis daun katuk/brokoli, dan buah pepaya.\n'
        '- **Makan malam:** Sup ayam bening berisi wortel dan kentang, tempe bacem tanpa digoreng kering, serta buah jeruk.\n'
        '- **Selingan:** Kacang hijau hangat, yoghurt plain, atau potongan apel.\n\n'
        'Jangan lupa minum air putih setiap habis menyusui ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 2,
    'slug': 'kebutuhan-kalori-harian-nifas',
    'category': 'nutrisi',
    'canonical_question': 'Berapa kebutuhan kalori harian ibu pasca melahirkan?',
    'question_variants': [
      'Berapa kebutuhan kalori harian ibu pasca melahirkan?',
      'Berapa kkal yang dibutuhkan ibu menyusui setiap hari?',
      'Jumlah kalori makan ibu habis melahirkan',
      'Apakah ibu menyusui butuh tambahan kalori?',
      'Target kalori harian saat masa nifas dan menyusui',
    ],
    'keywords': 'kalori harian, kkal, tambahan energi, porsi makan, kebutuhan energi',
    'answer':
        'Secara umum, ibu menyusui membutuhkan sekitar **2.200 sampai 2.500 kkal per hari** (sekitar 330 sampai 500 kkal lebih banyak dibanding sebelum hamil), tergantung berat badan, usia, dan aktivitas harianmu.\n\n'
        'Sebaiknya jangan melakukan diet ketat atau memangkas kalori secara drastis ya, Bunda, supaya tubuhmu pulih optimal dan produksi ASI tetap terjaga. Untuk angka yang paling pas dengan kondisimu, kamu bisa berdiskusi dengan dokter atau ahli gizi.',
    'is_active': true,
  },
  {
    'id': 3,
    'slug': 'makanan-pemulihan-luka-melahirkan',
    'category': 'nutrisi',
    'canonical_question':
        'Makanan apa saja yang membantu mempercepat pemulihan luka melahirkan?',
    'question_variants': [
      'Makanan apa saja yang membantu mempercepat pemulihan luka melahirkan?',
      'Makanan biar jahitan cepat kering dan sembuh',
      'Makan apa supaya luka sesar atau luka jahitan normal cepat pulih?',
      'Apakah makan telur dan ikan gabus bikin luka operasi gatal atau justru bagus?',
      'Nutrisi untuk penyembuhan luka pasca persalinan',
    ],
    'keywords':
        'pemulihan luka, jahitan cepat kering, ikan gabus, telur, protein tinggi, luka operasi, episiotomi',
    'answer':
        'Untuk membantu pemulihan luka jahitan maupun luka sesar, tubuhmu butuh asupan tinggi protein dan vitamin:\n'
        '- **Sumber protein (pembentuk jaringan baru):** Telur, ikan gabus, ikan salmon/kembung, dada ayam, tahu, dan tempe. Mitos bahwa makan telur atau ikan bikin luka gatal/basah itu tidak benar selama kamu tidak alergi.\n'
        '- **Vitamin C (membantu kolagen):** Jeruk, jambu biji, pepaya, dan brokoli.\n'
        '- **Zat besi & seng:** Daging tanpa lemak, bayam, dan kacang-kacangan.\n\n'
        'Bila luka terasa makin nyeri, kemerahan, atau keluar cairan berbau, segera periksakan ke bidan atau dokter ya.',
    'is_active': true,
  },
  {
    'id': 4,
    'slug': 'camilan-sehat-ibu-menyusui',
    'category': 'nutrisi',
    'canonical_question':
        'Rekomendasi camilan sehat rendah gula untuk ibu menyusui',
    'question_variants': [
      'Rekomendasi camilan sehat rendah gula untuk ibu menyusui',
      'Snack sehat buat busui yang gampang lapar',
      'Ngemil apa yang aman dan nggak bikin gemuk saat menyusui?',
      'Cemilan bergizi malam hari habis menyusui',
      'Ide kudapan sehat rendah gula ibu pasca melahirkan',
    ],
    'keywords': 'camilan, cemilan, snack, kudapan, rendah gula, lapar tengah malam',
    'answer':
        'Wajar banget kalau Bunda sering lapar setelah menyusui. Beberapa pilihan camilan sehat dan rendah gula tambahan yang praktis:\n'
        '- Potongan buah segar seperti pepaya, apel, pir, atau alpukat.\n'
        '- Telur rebus atau edamame rebus.\n'
        '- Kacang almond atau kacang tanah sangrai tanpa banyak garam.\n'
        '- Yoghurt plain ditambah potongan buah atau chia seed.\n'
        '- Bubur kacang hijau dengan sedikit gula.\n\n'
        'Usahakan batasi gorengan tepung, keripik asin kemasan, dan minuman manis kemasan ya.',
    'is_active': true,
  },
  {
    'id': 5,
    'slug': 'meningkatkan-produksi-asi',
    'category': 'menyusui',
    'canonical_question':
        'Bagaimana cara meningkatkan produksi ASI secara alami?',
    'question_variants': [
      'Bagaimana cara meningkatkan produksi ASI secara alami?',
      'ASI aku sedikit gimana cara memperbanyak ASI?',
      'Tips supaya ASI lancar dan deras',
      'Cara mengatasi ASI seret pada ibu baru melahirkan',
      'Makanan dan kebiasaan pelancar ASI alami',
    ],
    'keywords':
        'produksi asi, asi seret, asi sedikit, pelancar asi, asi booster, menyusui lancar, daun katuk',
    'answer':
        'Kunci utama produksi ASI adalah prinsip **semakin sering dikeluarkan, semakin banyak diproduksi**. Langkah yang bisa Bunda lakukan:\n'
        '- **Susui sesering mungkin** sesuai keinginan bayi (setiap 2 sampai 3 jam, termasuk malam hari) dan pastikan pelekatan mulut bayi sudah pas di areola.\n'
        '- **Kosongkan payudara** dengan memerah atau memompa setelah menyusui bila payudara masih terasa penuh.\n'
        '- **Cukupi cairan dan gizi:** Minum air putih tiap kali selesai menyusui, makan sumber protein, sayur daun katuk, bayam, atau kacang-kacangan.\n'
        '- **Istirahat dan kelola stres:** Minta bantuan pasangan bergantian menjaga bayi agar kamu sempat tidur.\n\n'
        'Kalau bayi tampak jarang buang air kecil atau beratnya sulit naik, konsultasikan ke konselor laktasi, bidan, atau dokter ya.',
    'is_active': true,
  },
  {
    'id': 6,
    'slug': 'puting-lecet-dan-pelekatan',
    'category': 'menyusui',
    'canonical_question':
        'Bagaimana cara mengatasi puting lecet atau nyeri saat menyusui?',
    'question_variants': [
      'Bagaimana cara mengatasi puting lecet atau nyeri saat menyusui?',
      'Puting sakit dan perih waktu menyusui bayi',
      'Cara memperbaiki pelekatan menyusui yang benar',
      'Payudara bengkak dan keras saat menyusui harus gimana?',
      'Tips merawat puting luka karena menyusui',
    ],
    'keywords':
        'puting lecet, puting perih, pelekatan, payudara bengkak, bendungan asi, mastitis',
    'answer':
        'Puting lecet paling sering disebabkan oleh posisi pelekatan yang belum masuk penuh ke areola. Coba langkah ini ya, Bunda:\n'
        '- Pastikan mulut bayi terbuka lebar, dagu menempel ke payudara, dan sebagian besar bagian hitam (areola) bawah masuk ke mulut bayi, bukan hanya ujung puting.\n'
        '- Oleskan sedikit **ASI perah** di area puting setelah menyusui, lalu biarkan kering kena angin sebentar.\n'
        '- Mulai menyusui dari sisi payudara yang tidak terlalu nyeri terlebih dulu.\n\n'
        'Kalau payudara terasa bengkak panas disertai demam tinggi atau menggigil, segera periksakan ke dokter atau bidan karena perlu dievaluasi lebih lanjut.',
    'is_active': true,
  },
  {
    'id': 7,
    'slug': 'minum-kopi-saat-menyusui',
    'category': 'nutrisi',
    'canonical_question': 'Apakah ibu menyusui boleh minum kopi atau teh?',
    'question_variants': [
      'Apakah ibu menyusui boleh minum kopi atau teh?',
      'Bolehkah busui minum kopi setiap hari?',
      'Batas aman kafein untuk ibu pasca melahirkan',
      'Efek minum kopi ke bayi yang menyusu',
      'Kapan waktu aman minum kopi saat menyusui?',
    ],
    'keywords': 'kopi, kafein, teh, matcha, coklat, minum kopi',
    'answer':
        'Boleh kok, Bunda, asalkan jumlahnya dibatasi. Batas kafein yang umumnya aman untuk ibu menyusui adalah **maksimal sekitar 200 mg per hari** (setara 1 cangkir kopi seduh ukuran sedang atau 2 cangkir teh).\n\n'
        'Tips supaya lebih nyaman untuk bayi:\n'
        '- Minum kopi **sesudah selesai menyusui**, sehingga jeda ke jadwal menyusui berikutnya cukup panjang.\n'
        '- Hindari tambahan gula berlebih atau krimer kental manis.\n'
        '- Perhatikan respons bayi; kalau bayi tampak lebih rewel atau susah tidur, kurangi porsinya ya.',
    'is_active': true,
  },
  {
    'id': 8,
    'slug': 'makanan-pedas-saat-menyusui',
    'category': 'nutrisi',
    'canonical_question': 'Apakah ibu menyusui boleh makan makanan pedas?',
    'question_variants': [
      'Apakah ibu menyusui boleh makan makanan pedas?',
      'Mitos atau fakta makan sambal bikin bayi mencret?',
      'Boleh nggak makan pedas habis melahirkan?',
      'Pengaruh makanan pedas terhadap ASI',
      'Aman tidak makan cabai waktu menyusui?',
    ],
    'keywords': 'pedas, sambal, cabai, cabe, mencret, diare',
    'answer':
        'Ibu menyusui **boleh makan pedas dalam batas wajar**, selama perut Bunda sendiri nyaman dan tidak memicu maag atau diare pada dirimu. Rasa pedas dari cabai tidak langsung membuat ASI menjadi pedas.\n\n'
        'Namun, tiap bayi punya sensitivitas berbeda. Kalau setelah kamu makan pedas lambungmu terasa perih, atau bayi tampak tidak nyaman/kembung, sebaiknya kurangi dulu tingkat kepedasannya ya.',
    'is_active': true,
  },
  {
    'id': 9,
    'slug': 'olahraga-ringan-6-minggu-nifas',
    'category': 'olahraga',
    'canonical_question':
        'Olahraga ringan apa yang aman dilakukan 6 minggu pasca melahirkan?',
    'question_variants': [
      'Olahraga ringan apa yang aman dilakukan 6 minggu pasca melahirkan?',
      'Kapan boleh mulai olahraga setelah melahirkan normal?',
      'Gerakan senam nifas ringan yang aman untuk pemula',
      'Aktivitas fisik aman setelah masa nifas 40 hari',
      'Olahraga pertama setelah melahirkan',
    ],
    'keywords':
        'olahraga ringan, 6 minggu, senam nifas, jalan kaki, kegel, pasca melahirkan',
    'answer':
        'Sebelum kontrol nifas (sekitar 6 minggu pasca melahirkan normal, atau lebih lama bila operasi sesar), fokuskan pada aktivitas ringan dulu dan pastikan sudah mendapat lampu hijau dari dokter atau bidan:\n'
        '- **Jalan kaki santai** 10 sampai 20 menit per hari.\n'
        '- **Latihan napas diafragma** (tarik napas dalam sambil merilekskan bahu dan mengaktifkan otot inti lembut).\n'
        '- **Senam Kegel** untuk membantu memulihkan otot dasar panggul.\n'
        '- **Peregangan leher, bahu, dan punggung atas.**\n\n'
        'Hentikan latihan bila muncul nyeri perut bawah, pusing, atau darah nifas kembali keluar deras ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 10,
    'slug': 'latihan-otot-perut-pasca-sesar',
    'category': 'olahraga',
    'canonical_question':
        'Bagaimana cara aman melatih otot perut setelah operasi sesar?',
    'question_variants': [
      'Bagaimana cara aman melatih otot perut setelah operasi sesar?',
      'Kapan boleh sit up atau plank habis operasi caesar?',
      'Cara mengecilkan perut buncit setelah melahirkan sc dengan aman',
      'Olahraga perut aman untuk diastasis recti pasca melahirkan',
      'Boleh latihan otot perut berapa bulan setelah sesar?',
    ],
    'keywords':
        'otot perut, operasi sesar, caesar, sc, sit up, plank, diastasis recti, perut buncit',
    'answer':
        'Setelah operasi sesar, jaringan dalam perut butuh waktu lebih panjang untuk pulih. Sebaiknya **tunggu minimal 8 sampai 12 minggu dan minta izin dokter kandungan** sebelum mulai latihan otot inti.\n\n'
        'Saat sudah diizinkan dokter:\n'
        '- Mulai dari **pernapasan perut dalam (deep core breathing)**, **pelvic tilt** berbaring, dan **heel slides** perlahan.\n'
        '- **Hindari langsung sit-up, crunch, atau plank berat**, terutama bila ada pemisahan otot perut (*diastasis recti*), karena bisa memberi tekanan berlebih pada bekas jahitan.\n'
        '- Kalau bekas operasi terasa tertarik atau nyeri, segera istirahat ya.',
    'is_active': true,
  },
  {
    'id': 11,
    'slug': 'peregangan-pegal-menyusui',
    'category': 'olahraga',
    'canonical_question':
        'Berikan rutinitas peregangan 10 menit untuk meredakan pegal saat menyusui',
    'question_variants': [
      'Berikan rutinitas peregangan 10 menit untuk meredakan pegal saat menyusui',
      'Badan pegal-pegal punggung dan leher sakit karena menggendong dan menyusui',
      'Stretching ringan untuk bahu dan pinggang ibu menyusui',
      'Cara mengatasi sakit punggung setelah melahirkan',
      'Gerakan peregangan 10 menit di rumah buat busui',
    ],
    'keywords':
        'peregangan, stretching, pegal, sakit punggung, nyeri bahu, leher kaku, menggendong',
    'answer':
        'Posisi membungkuk saat menyusui dan menggendong memang sering bikin leher serta punggung kaku. Bunda bisa coba peregangan lembut 10 menit ini:\n'
        '- **Putar bahu ke belakang** perlahan 10 kali untuk membuka dada.\n'
        '- **Peregangan leher:** Miringkan kepala ke kanan dan kiri masing-masing 15 sampai 20 detik tanpa menarik keras.\n'
        '- **Peregangan dada di pintu (doorway stretch):** Tempelkan lengan di kusen pintu, condongkan dada sedikit ke depan selama 20 detik.\n'
        '- **Cat-cow lembut** di kasur atau matras untuk melemaskan punggung.\n\n'
        'Saat menyusui, ganjal punggung dan lenganmu dengan bantal supaya bahu tidak terus menegang ya.',
    'is_active': true,
  },
  {
    'id': 12,
    'slug': 'waktu-aman-mulai-kardio',
    'category': 'olahraga',
    'canonical_question':
        'Kapan waktu yang aman untuk mulai olahraga kardio pasca persalinan?',
    'question_variants': [
      'Kapan waktu yang aman untuk mulai olahraga kardio pasca persalinan?',
      'Kapan boleh lari jogging atau senam aerobik setelah melahirkan?',
      'Berapa lama habis melahirkan boleh olahraga intensitas sedang?',
      'Aturan olahraga kardio untuk ibu menyusui',
      'Apakah olahraga kardio mengurangi ASI?',
    ],
    'keywords':
        'kardio, jogging, lari, sepeda, aerobik, berenang, intensitas sedang',
    'answer':
        'Untuk kardio ringan *low-impact* seperti **jalan cepat atau sepeda statis santai**, umumnya bisa dimulai bertahap setelah kontrol nifas **6 minggu** (persalinan normal) atau **8 sampai 12 minggu** (sesar) bila dokter atau bidan sudah menyatakan pulih.\n\n'
        'Untuk kardio *high-impact* seperti lari atau lompat, biasanya disarankan menunggu minimal **12 minggu ke atas** saat otot dasar panggul sudah kuat. Olahraga intensitas ringan-sedang tidak mengurangi ASI kok, Bunda. Pastikan pakai bra yang menopang dengan baik dan minum air putih sebelum serta sesudah latihan ya.',
    'is_active': true,
  },
  {
    'id': 13,
    'slug': 'skincare-aman-ibu-menyusui',
    'category': 'skincare',
    'canonical_question':
        'Kandungan skincare apa saja yang aman dan sebaiknya dihindari saat menyusui?',
    'question_variants': [
      'Kandungan skincare apa saja yang aman dan sebaiknya dihindari saat menyusui?',
      'Skincare yang boleh dan dilarang untuk busui',
      'Apakah ibu menyusui boleh pakai retinol atau niacinamide?',
      'Bahan aktif skincare yang aman untuk ibu pasca melahirkan',
      'Bolehkah pakai serum pencerah wajah saat menyusui?',
    ],
    'keywords':
        'skincare, bahan aktif, retinol, tretinoin, hydroquinone, niacinamide, hyaluronic acid, vitamin c, azelaic acid, busui',
    'answer':
        'Saat menyusui, pilih kandungan skincare yang lembut dan minim penyerapan sistemik:\n'
        '- **Umumnya aman dipakai:** *Hyaluronic acid*, *ceramide*, *glycerin*, *niacinamide*, *vitamin C*, *azelaic acid*, serta *sunscreen* (terutama *physical/mineral sunscreen* dengan zinc oxide atau titanium dioxide).\n'
        '- **Sebaiknya dihindari dulu:** **Retinoid/retinol/tretinoin**, **hydroquinone**, dan krim pemutih tanpa izin BPOM (berisiko mengandung merkuri).\n\n'
        'Hindari mengoleskan produk aktif di area payudara/puting agar tidak tertelan bayi. Kalau kamu ingin memakai obat jerawat resep, konsultasikan dulu ke dokter kulit ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 14,
    'slug': 'perawatan-stretch-marks',
    'category': 'skincare',
    'canonical_question':
        'Bagaimana cara merawat dan menyamarkan stretch marks secara aman?',
    'question_variants': [
      'Bagaimana cara merawat dan menyamarkan stretch marks secara aman?',
      'Cara menghilangkan gurat peregangan di perut paha habis melahirkan',
      'Pelembap yang aman untuk stretch mark ibu menyusui',
      'Perut belang dan banyak stretch mark setelah hamil',
      'Tips memudarkan stretch marks secara alami',
    ],
    'keywords':
        'stretch marks, stretch mark, gurat perut, selulit, minyak zaitun, centella, pelembap perut',
    'answer':
        'Stretch marks sangat wajar dialami setelah kehamilan dan warnanya akan memudar bertahap seiring waktu. Untuk membantu merawat elastilitas kulit dengan aman saat menyusui:\n'
        '- Rutin oleskan **pelembap kental, body butter, minyak zaitun, almond oil, shea butter, atau krim dengan hyaluronic acid dan centella asiatica** sehabis mandi saat kulit masih lembap.\n'
        '- Minum air putih yang cukup dan konsumsi makanan kaya protein serta vitamin C.\n'
        '- Hindari krim stretch marks yang mengandung **retinol/tretinoin** selama masih menyusui.\n\n'
        'Kalau gurat terasa sangat gatal, usahakan kompres dingin atau oles pelembap daripada digaruk ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 15,
    'slug': 'kulit-kering-kusam-nifas',
    'category': 'skincare',
    'canonical_question': 'Tips mengatasi kulit kering dan kusam pasca melahirkan',
    'question_variants': [
      'Tips mengatasi kulit kering dan kusam pasca melahirkan',
      'Kenapa wajah kusam dan kering banget waktu menyusui?',
      'Cara merawat kulit wajah dehidrasi pada ibu baru',
      'Rutinitas skincare simpel buat ibu menyusui yang sibuk',
      'Mengatasi jerawat hormonal dan kulit kering habis lahiran',
    ],
    'keywords':
        'kulit kering, wajah kusam, dehidrasi, jerawat hormonal, pelembap wajah, sunscreen',
    'answer':
        'Perubahan hormon, kurang tidur, dan kebutuhan cairan saat menyusui memang sering membuat kulit terasa lebih kering dan tampak kusam. Bunda cukup pakai rutinitas singkat 3 langkah yang konsisten:\n'
        '- **Pembersih wajah lembut** (*gentle cleanser* tanpa busa berlebih yang membuat kulit tertarik).\n'
        '- **Pelembap dengan ceramide atau hyaluronic acid** pagi dan malam, ditambah serum *niacinamide* atau *vitamin C* bila ingin membantu mencerahkan.\n'
        '- **Sunscreen minimal SPF 30** setiap pagi.\n\n'
        'Pastikan asupan air putih harianmu tercukupi juga ya, karena hidrasi dari dalam sangat berpengaruh ke kulit.',
    'is_active': true,
  },
  {
    'id': 16,
    'slug': 'merawat-bekas-luka-sesar',
    'category': 'skincare',
    'canonical_question':
        'Bagaimana cara merawat area bekas luka sesar agar tetap bersih dan nyaman?',
    'question_variants': [
      'Bagaimana cara merawat area bekas luka sesar agar tetap bersih dan nyaman?',
      'Perawatan jahitan operasi caesar di rumah supaya tidak infeksi',
      'Kapan boleh pakai gel silikon di bekas luka sc?',
      'Cara membersihkan bekas operasi sesar setelah pulang dari RS',
      'Tips agar bekas jahitan caesar tidak lembap dan perih',
    ],
    'keywords':
        'bekas luka sesar, jahitan caesar, luka operasi, perawatan sc, gel silikon, keloid',
    'answer':
        'Agar area bekas operasi sesar tetap bersih dan nyaman selama masa pemulihan:\n'
        '- Jaga area luka tetap **bersih dan kering**. Setelah mandi (sesuai instruksi dokter), tepuk-tepuk lembut dengan handuk bersih atau tisu bersih, jangan digosok.\n'
        '- Gunakan **celana dalam berbahan katun longgar dan berpinggang tinggi** supaya karetnya tidak menekan tepat di garis jahitan.\n'
        '- Jangan mengoleskan ramuan, minyak, atau krim pemudar bekas luka sebelum luka benar-benar menutup rapat dan diizinkan dokter saat kontrol.\n\n'
        'Segera ke dokter atau faskes bila bekas jahitan tampak membuka, bengkak kemerahan, keluar nanah, atau disertai demam ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 17,
    'slug': 'vitamin-suplemen-ibu-menyusui',
    'category': 'suplemen',
    'canonical_question':
        'Vitamin dan suplemen apa saja yang penting untuk ibu menyusui?',
    'question_variants': [
      'Vitamin dan suplemen apa saja yang penting untuk ibu menyusui?',
      'Suplemen wajib pasca melahirkan apa aja?',
      'Apakah vitamin hamil masih boleh dilanjut saat menyusui?',
      'Rekomendasi nutrisi tambahan vitamin untuk busui',
      'Perlukah minum multivitamin selama masa menyusui?',
    ],
    'keywords':
        'vitamin menyusui, multivitamin, zat besi, kalsium, vitamin d, asam folat, yodium',
    'answer':
        'Kebutuhan nutrisi utama tetap berasal dari makanan bergizi, namun beberapa vitamin dan mineral yang sering dibutuhkan ibu menyusui antara lain:\n'
        '- **Zat besi:** membantu memulihkan cadangan darah setelah persalinan.\n'
        '- **Kalsium & Vitamin D:** menjaga kepadatan tulang ibu dan mendukung tumbuh kembang bayi.\n'
        '- **DHA / Omega-3, Asam Folat, dan Yodium:** mendukung kualitas nutrisi ASI.\n\n'
        'Untuk jenis produk dan takaran yang sesuai dengan kondisimu, sebaiknya ikuti arahan dokter, bidan, atau apoteker ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 18,
    'slug': 'waktu-minum-zat-besi-kalsium',
    'category': 'suplemen',
    'canonical_question':
        'Kapan waktu terbaik minum suplemen zat besi dan kalsium agar penyerapannya optimal?',
    'question_variants': [
      'Kapan waktu terbaik minum suplemen zat besi dan kalsium agar penyerapannya optimal?',
      'Bolehkah minum tablet tambah darah bareng susu atau kalsium?',
      'Jeda waktu minum zat besi dan kalsium yang benar',
      'Aturan minum suplemen fe dan kalsium biar nggak mual',
      'Kenapa zat besi tidak boleh diminum bersamaan dengan teh atau kopi?',
    ],
    'keywords':
        'zat besi, tablet tambah darah, fe, kalsium, jeda waktu, penyerapan optimal, teh kopi susu',
    'answer':
        'Zat besi dan kalsium sebaiknya **tidak diminum bersamaan** karena kalsium dapat menghambat penyerapan zat besi di usus. Bunda bisa mengatur jedanya seperti ini:\n'
        '- **Zat besi:** diminum dengan air putih atau buah kaya vitamin C (misalnya jeruk), dan beri **jeda minimal 2 jam** dari susu, suplemen kalsium, teh, atau kopi. Kalau perut terasa mual, boleh diminum setelah makan atau malam sebelum tidur.\n'
        '- **Kalsium:** bisa diminum di waktu berbeda (misalnya pagi atau siang sesudah makan).\n\n'
        'Selalu ikuti petunjuk pakai pada kemasan atau arahan dokter/bidanmu ya.',
    'is_active': true,
  },
  {
    'id': 19,
    'slug': 'suplemen-dha-omega3-menyusui',
    'category': 'suplemen',
    'canonical_question':
        'Apakah ibu menyusui perlu mengonsumsi suplemen DHA atau Omega-3?',
    'question_variants': [
      'Apakah ibu menyusui perlu mengonsumsi suplemen DHA atau Omega-3?',
      'Manfaat minyak ikan DHA untuk ibu menyusui dan bayi',
      'Sumber omega 3 alami selain suplemen untuk busui',
      'Pentingkah DHA buat perkembangan otak bayi lewat ASI?',
      'Makanan kaya DHA untuk ibu pasca melahirkan',
    ],
    'keywords':
        'dha, omega 3, omega-3, minyak ikan, perkembangan otak, salmon, kembung',
    'answer':
        'DHA (salah satu jenis Omega-3) bermanfaat mendukung perkembangan otak dan penglihatan bayi yang disalurkan lewat ASI. Bunda bisa memenuhinya dari makanan sehari-hari terlebih dulu:\n'
        '- **Ikan laut rendah merkuri** seperti ikan kembung, sarden, tongkol segar, atau salmon (dimasak matang sempurna, 2 sampai 3 porsi per minggu).\n'
        '- **Telur dan biji-bijian** (seperti chia seed).\n\n'
        'Kalau asupan ikan harianmu jarang terpenuhi dan kamu ingin menambah suplemen DHA/Omega-3, konsultasikan dulu pilihannya ke dokter, bidan, atau apoteker ya.',
    'is_active': true,
  },
  {
    'id': 20,
    'slug': 'jadwal-minum-suplemen-harian',
    'category': 'suplemen',
    'canonical_question':
        'Bantu saya menyusun jadwal minum suplemen harian yang mudah diingat',
    'question_variants': [
      'Bantu saya menyusun jadwal minum suplemen harian yang mudah diingat',
      'Contoh jadwal minum vitamin pagi siang malam buat ibu menyusui',
      'Tips biar nggak lupa minum vitamin tiap hari',
      'Cara mengatur jam pengingat minum suplemen busui',
      'Urutan waktu minum multivitamin kalsium dan zat besi',
    ],
    'keywords':
        'jadwal suplemen, pengingat minum vitamin, lupa minum vitamin, urutan minum',
    'answer':
        'Supaya mudah diingat dan penyerapannya tidak saling mengganggu, Bunda bisa mengaitkan jam minum suplemen dengan waktu makan:\n'
        '- **Pagi sesudah sarapan (misal 08.00):** Kalsium atau Vitamin D.\n'
        '- **Siang sesudah makan (misal 13.00):** Multivitamin atau DHA/Omega-3.\n'
        '- **Malam sebelum tidur (misal 20.00 atau 21.00):** Zat besi bersama air putih (beri jeda minimal 2 jam dari susu/teh).\n\n'
        'Bunda juga bisa mengaktifkan **Pengingat Harian** di daftar suplemen pada menu Diet (tetap berbunyi walaupun HP sedang offline!). Sesuaikan kembali dengan aturan pakai dari dokter atau bidanmu ya.',
    'is_active': true,
  },
  {
    'id': 21,
    'slug': 'kualitas-tidur-ibu-baru',
    'category': 'tidur_mental',
    'canonical_question':
        'Tips menjaga kualitas tidur ibu baru agar tidak mudah kelelahan',
    'question_variants': [
      'Tips menjaga kualitas tidur ibu baru agar tidak mudah kelelahan',
      'Kurang tidur terus karena begadang menyusui bayi malam hari',
      'Cara mengatasi capek berat dan ngantuk pada ibu pasca melahirkan',
      'Gimana cara curi waktu tidur saat mengurus bayi baru lahir?',
      'Susah tidur lagi habis menyusui tengah malam',
    ],
    'keywords':
        'tidur, begadang, kelelahan, kurang tidur, capek, ngantuk, istirahat',
    'answer':
        'Begadang mengurus bayi memang sangat menguras tenaga, Bunda. Beberapa langkah praktis yang bisa membantu tubuhmu tetap pulih:\n'
        '- **Ikut rebahan atau tidur singkat (power nap 20 sampai 30 menit)** saat bayi sedang tidur siang; urusan rumah yang tidak mendesak boleh ditunda dulu.\n'
        '- **Bagi sif dengan pasangan atau keluarga** (misalnya pasangan membantu menyendawakan atau mengganti popok bayi).\n'
        '- **Redupkan lampu kamar dan jauhkan layar HP** saat menyusui malam hari agar kamu lebih mudah tidur kembali.\n'
        '- **Batasi kopi atau teh** sejak sore hari.\n\n'
        'Kalau kelelahan terasa ekstrem sampai pusing berat atau sedih berkepanjangan, jangan ragu bercerita ke dokter atau bidan ya.',
    'is_active': true,
  },
  {
    'id': 22,
    'slug': 'baby-blues-dan-kesehatan-emosi',
    'category': 'tidur_mental',
    'canonical_question':
        'Kenapa aku mudah menangis, sedih, atau cemas setelah melahirkan?',
    'question_variants': [
      'Kenapa aku mudah menangis, sedih, atau cemas setelah melahirkan?',
      'Cara menghadapi baby blues pada ibu baru melahirkan',
      'Aku merasa kewalahan dan gampang marah mengurus bayi',
      'Bedanya baby blues dan depresi pasca melahirkan',
      'Tips menenangkan pikiran saat stres habis lahiran',
    ],
    'keywords':
        'baby blues, sedih, menangis, cemas, kewalahan, stres, mood naik turun, depresi pasca melahirkan',
    'answer':
        'Perasaan mudah menangis, cemas, atau kewalahan di minggu-minggu awal setelah melahirkan itu sangat manusiawi kok, Bunda, jadi jangan menyalahkan dirimu ya. Perubahan hormon yang drastis ditambah kurang tidur memang memengaruhi emosi.\n\n'
        'Yang bisa Bunda lakukan sekarang:\n'
        '- Ceritakan apa yang kamu rasakan ke pasangan atau orang terdekat, dan minta bantuan konkret untuk bergantian menjaga bayi.\n'
        '- Luangkan 15 menit sehari untuk mandi air hangat, makan dengan tenang, atau bernapas pelan.\n\n'
        'Kalau rasa sedih, hampa, atau cemas ini **berlangsung lebih dari 2 minggu** atau sampai mengganggu keseharianmu, sebaiknya ngobrol dengan dokter, bidan, atau psikolog agar kamu mendapat pendampingan yang tepat ya.',
    'is_active': true,
  },
  {
    'id': 23,
    'slug': 'tanda-bahaya-masa-nifas',
    'category': 'keselamatan',
    'canonical_question':
        'Tanda bahaya pasca melahirkan apa saja yang perlu segera diperiksakan?',
    'question_variants': [
      'Tanda bahaya pasca melahirkan apa saja yang perlu segera diperiksakan?',
      'Gejala bahaya masa nifas yang harus dibawa ke IGD',
      'Ciri-ciri komplikasi setelah melahirkan pada ibu',
      'Kapan ibu nifas harus segera ke dokter atau rumah sakit?',
      'Apa saja tanda darurat setelah persalinan?',
    ],
    'keywords':
        'tanda bahaya, masa nifas, gejala darurat, komplikasi melahirkan, kapan ke igd',
    'answer':
        'Bunda perlu **segera ke IGD atau fasilitas kesehatan terdekat** (jangan menunggu jadwal kontrol) apabila mengalami salah satu tanda bahaya berikut:\n'
        '- **Perdarahan banyak** (pembalut penuh dalam 1 jam atau keluar gumpalan darah besar).\n'
        '- **Demam tinggi** (38,5°C ke atas) atau menggigil.\n'
        '- **Sakit kepala hebat, pandangan kabur,** atau kejang.\n'
        '- **Sesak napas** atau nyeri dada.\n'
        '- **Luka jahitan/operasi bernanah,** terbuka, atau cairan nifas berbau busuk.\n'
        '- **Betis bengkak, merah, dan nyeri** sebelah.\n'
        '- **Pingsan** atau muncul pikiran menyakiti diri sendiri maupun bayi.\n\n'
        'Simpan nomor darurat **119** atau **112** dan pastikan keluarga di rumah juga mengetahui tanda-tanda ini ya.',
    'is_active': true,
  },
  {
    'id': 24,
    'slug': 'sembelit-wasir-pasca-melahirkan',
    'category': 'pemulihan',
    'canonical_question':
        'Bagaimana cara mengatasi susah BAB atau sembelit setelah melahirkan?',
    'question_variants': [
      'Bagaimana cara mengatasi susah BAB atau sembelit setelah melahirkan?',
      'Takut BAB karena ada jahitan melahirkan',
      'Cara meredakan sembelit dan ambeien wasir saat nifas',
      'Makanan pelancar BAB untuk ibu habis melahirkan',
      'Kenapa susah buang air besar pasca persalinan?',
    ],
    'keywords':
        'sembelit, susah bab, buang air besar, wasir, ambeien, serat, pepaya',
    'answer':
        'Sembelit setelah melahirkan sangat sering terjadi karena perubahan hormon, kurang cairan, atau rasa khawatir pada jahitan. Untuk membantu melancarkan BAB tanpa mengejan keras:\n'
        '- **Perbanyak minum air putih hangat** sepanjang hari.\n'
        '- **Konsumsi serat harian:** buah pepaya, buah naga, pir, sayur bayam, dan oatmeal.\n'
        '- **Jangan menahan keinginan BAB,** dan gunakan pijakan kecil di bawah kaki saat duduk di kloset agar posisi usus lebih rileks.\n'
        '- Jalan kaki ringan di dalam rumah untuk membantu gerak usus.\n\n'
        'Kalau sembelit berlangsung berhari-hari disertai nyeri hebat atau keluar darah segar, konsultasikan ke bidan atau dokter agar diberikan pelunak tinja yang aman untuk ibu menyusui ya.',
    'is_active': true,
  },
  {
    'id': 25,
    'slug': 'masa-nifas-dan-darah-lokia',
    'category': 'pemulihan',
    'canonical_question':
        'Berapa lama darah nifas keluar dan seperti apa perubahan warnanya?',
    'question_variants': [
      'Berapa lama darah nifas keluar dan seperti apa perubahan warnanya?',
      'Tahapan warna darah nifas lokia yang normal',
      'Darah nifas berhenti kapan setelah melahirkan?',
      'Apakah normal darah nifas keluar sekitar 40 hari?',
      'Perbedaan darah nifas dan haid setelah melahirkan',
    ],
    'keywords': 'darah nifas, lokia, masa nifas, 40 hari, warna darah nifas',
    'answer':
        'Masa nifas umumnya berlangsung sekitar **4 sampai 6 minggu (sekitar 40 hari)**, dengan perubahan warna cairan nifas (*lokia*) secara bertahap:\n'
        '- **Hari 1 sampai 4:** merah segar dan agak banyak seperti haid awal.\n'
        '- **Hari 5 sampai 10:** merah muda atau kecokelatan dan jumlahnya mulai berkurang.\n'
        '- **Minggu ke-2 sampai ke-6:** kekuningan hingga putih bening sampai akhirnya berhenti.\n\n'
        'Bila darah tiba-tiba kembali merah segar dan sangat deras (memenuhi pembalut tiap jam), berbau menyengat/busuk, atau disertai demam, segera periksakan ke dokter atau faskes terdekat ya, Bunda.',
    'is_active': true,
  },
  {
    'id': 26,
    'slug': 'pola-makan-kolesterol-hipertensi-diabetes-busui',
    'category': 'kondisi_medis',
    'canonical_question':
        'Bagaimana pengaturan makan ibu menyusui dengan kolesterol, tekanan darah tinggi, atau gula darah tinggi?',
    'question_variants': [
      'Bagaimana pengaturan makan ibu menyusui dengan kolesterol, tekanan darah tinggi, atau gula darah tinggi?',
      'Menu aman untuk busui yang punya kolesterol tinggi',
      'Pola makan ibu pasca melahirkan dengan hipertensi darah tinggi',
      'Diet sehat diabetes gula darah tinggi saat menyusui',
      'Makanan yang harus dibatasi kalau asam urat atau kolesterol naik waktu menyusui',
    ],
    'keywords':
        'kolesterol, hipertensi, darah tinggi, diabetes, gula darah, asam urat, jeroan, gorengan, rendah garam',
    'answer':
        'Untuk Bunda yang memiliki kolesterol, tekanan darah tinggi, atau gula darah tinggi saat menyusui, pengaturan makan tetap harus mencukupi energi tanpa diet ekstrem:\n'
        '- **Pilih lemak & protein baik:** ikan kukus/panggang, ayam tanpa kulit, tahu, tempe, alpukat, serta sayur dan buah utuh.\n'
        '- **Batasi:** gorengan, santan kental berulang, jeroan, makanan kemasan tinggi garam/natrium, serta minuman manis.\n'
        '- **Ganti karbohidrat sederhana** dengan nasi merah, oatmeal, atau kentang rebus bertahap.\n\n'
        'Jangan menghentikan atau mengganti obat rutin dari dokter sendiri ya, Bunda. Konsultasikan ke dokter atau ahli gizi agar target makan dan obatmu tetap aman selama menyusui.',
    'is_active': true,
  },
  {
    'id': 27,
    'slug': 'maag-asam-lambung-ibu-menyusui',
    'category': 'kondisi_medis',
    'canonical_question':
        'Bagaimana cara meredakan maag atau asam lambung naik saat menyusui?',
    'question_variants': [
      'Bagaimana cara meredakan maag atau asam lambung naik saat menyusui?',
      'Perut perih mual kembung karena telat makan waktu mengurus bayi',
      'Tips aman mengatasi gerd asam lambung pada busui',
      'Boleh minum obat maag nggak saat menyusui?',
      'Pola makan untuk ibu menyusui yang punya sakit lambung',
    ],
    'keywords':
        'maag, asam lambung, gerd, ulu hati perih, kembung, mual, telat makan',
    'answer':
        'Jadwal makan yang sering tertunda saat mengurus bayi memang mudah memicu maag atau asam lambung naik. Langkah awal yang aman dilakukan Bunda:\n'
        '- **Makan porsi kecil tapi lebih sering** (setiap 3 jam); siapkan camilan aman seperti pisang matang, roti gandum, atau oatmeal di dekat tempat menyusui.\n'
        '- **Hindari pemicu sementara waktu:** makanan terlalu pedas, asam, bersantan pekat, gorengan berminyak, dan kopi saat perut kosong.\n'
        '- **Jangan langsung berbaring** setelah makan (beri jeda sekitar 2 jam).\n\n'
        'Untuk pilihan obat maag yang aman saat menyusui, tanyakan dulu ke dokter, bidan, atau apoteker ya. Bila nyeri ulu hati menjalar ke dada atau disertai sesak napas, segera ke faskes terdekat.',
    'is_active': true,
  },
  {
    'id': 28,
    'slug': 'anemia-kurang-darah-nifas',
    'category': 'kondisi_medis',
    'canonical_question':
        'Bagaimana cara mengatasi lemas dan anemia ringan setelah melahirkan?',
    'question_variants': [
      'Bagaimana cara mengatasi lemas dan anemia ringan setelah melahirkan?',
      'Kepala kliyengan pucat kurang darah habis persalinan',
      'Makanan penambah darah untuk ibu masa nifas dan menyusui',
      'Hb rendah setelah melahirkan harus makan apa?',
      'Cara menaikkan hemoglobin hb pada ibu menyusui',
    ],
    'keywords':
        'anemia, kurang darah, hb rendah, hemoglobin, pucat, kliyengan, penambah darah',
    'answer':
        'Kehilangan darah saat persalinan memang bisa membuat kadar Hb turun sehingga Bunda mudah terasa lemas. Untuk membantu memulihkan cadangan zat besi dari pola makan:\n'
        '- **Utamakan sumber zat besi hewani** (mudah diserap tubuh): daging sapi tanpa lemak, hati ayam matang dalam porsi wajar, ikan, dan telur.\n'
        '- **Padukan dengan sayur hijau & vitamin C:** bayam, brokoli, jeruk, atau jambu biji agar penyerapan zat besi lebih maksimal.\n'
        '- **Hindari minum teh atau kopi** berdekatan dengan jam makan utama.\n\n'
        'Sebaiknya periksakan kadar Hb ke bidan atau dokter untuk memastikan apakah kamu memerlukan suplemen zat besi dengan takaran khusus. Kalau sampai mau pingsan, sesak napas, atau jantung berdebar kencang, segera ke IGD ya.',
    'is_active': true,
  },
];
