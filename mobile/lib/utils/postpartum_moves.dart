/// Satu gerakan bervideo: nama (mengikuti gerakan aktor di video), video,
/// dan gambar sampulnya.
class ExerciseMove {
  const ExerciseMove(this.name, this.url, this.poster);

  final String name;
  final String url;
  final String poster;
}

/// 30 gerakan bervideo, dipakai oleh 6 program di halaman Workout (lihat
/// `WorkoutTemplateController` di backend).
///
/// Kriteria video: klip gratis Pexels (https://www.pexels.com/license/),
/// portrait, kamera diam, aktor perempuan, gerakan ringan yang umum
/// dianjurkan setelah melahirkan.
///
/// Kunci = nama gerakan dalam huruf kecil (sama dengan nama latihan).
const Map<String, ExerciseMove> exerciseMoves = {
  'tree pose': ExerciseMove(
    'Tree Pose',
    'https://videos.pexels.com/video-files/6153963/6153963-sd_506_960_30fps.mp4',
    'https://images.pexels.com/videos/6153963/pexels-photo-6153963.jpeg',
  ),
  'putar badan duduk': ExerciseMove(
    'Putar Badan Duduk',
    'https://videos.pexels.com/video-files/7590405/7590405-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/7590405/pexels-photo-7590405.jpeg',
  ),
  'napas duduk bersila': ExerciseMove(
    'Napas Duduk Bersila',
    'https://videos.pexels.com/video-files/6446271/6446271-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446271/a-glass-of-water-afro-after-shower-alarm-6446271.jpeg',
  ),
  'squat dengan band': ExerciseMove(
    'Squat dengan Band',
    'https://videos.pexels.com/video-files/8893507/8893507-sd_506_960_24fps.mp4',
    'https://images.pexels.com/videos/8893507/adult-beautiful-brunette-casual-8893507.jpeg',
  ),
  'cat-cow': ExerciseMove(
    'Cat-Cow',
    'https://videos.pexels.com/video-files/7589744/7589744-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/7589744/pexels-photo-7589744.jpeg',
  ),
  'ayun lengan berdiri': ExerciseMove(
    'Ayun Lengan Berdiri',
    'https://videos.pexels.com/video-files/6446265/6446265-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446265/a-glass-of-water-afro-after-shower-alarm-6446265.jpeg',
  ),
  "child's pose": ExerciseMove(
    "Child's Pose",
    'https://videos.pexels.com/video-files/8836756/8836756-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8836756/pexels-photo-8836756.jpeg',
  ),
  'low lunge': ExerciseMove(
    'Low Lunge',
    'https://videos.pexels.com/video-files/6446273/6446273-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446273/pexels-photo-6446273.jpeg',
  ),
  'raih lengan duduk': ExerciseMove(
    'Raih Lengan Duduk',
    'https://videos.pexels.com/video-files/8502424/8502424-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/8502424/pexels-photo-8502424.jpeg',
  ),
  'bicep curl dumbbell': ExerciseMove(
    'Bicep Curl Dumbbell',
    'https://videos.pexels.com/video-files/8836746/8836746-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8836746/pexels-photo-8836746.jpeg',
  ),
  'tekuk samping': ExerciseMove(
    'Tekuk Samping',
    'https://videos.pexels.com/video-files/9001921/9001921-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/9001921/beautiful-body-brunette-exercise-9001921.jpeg',
  ),
  'putar pinggul': ExerciseMove(
    'Putar Pinggul',
    'https://videos.pexels.com/video-files/6446257/6446257-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446257/a-glass-of-water-afro-after-shower-alarm-6446257.jpeg',
  ),
  'napas berdiri namaste': ExerciseMove(
    'Napas Berdiri Namaste',
    'https://videos.pexels.com/video-files/6297130/6297130-sd_540_960_24fps.mp4',
    'https://images.pexels.com/videos/6297130/pexels-photo-6297130.jpeg',
  ),
  'peregangan lengan duduk': ExerciseMove(
    'Peregangan Lengan Duduk',
    'https://videos.pexels.com/video-files/6446270/6446270-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446270/a-glass-of-water-afro-after-shower-alarm-6446270.jpeg',
  ),
  'lunge': ExerciseMove(
    'Lunge',
    'https://videos.pexels.com/video-files/8893516/8893516-sd_506_960_24fps.mp4',
    'https://images.pexels.com/videos/8893516/adult-beautiful-body-brunette-8893516.jpeg',
  ),
  'tabletop ke downward dog': ExerciseMove(
    'Tabletop ke Downward Dog',
    'https://videos.pexels.com/video-files/8502430/8502430-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/8502430/adult-beautiful-bed-bedroom-8502430.jpeg',
  ),
  'glute bridge dengan bola': ExerciseMove(
    'Glute Bridge dengan Bola',
    'https://videos.pexels.com/video-files/8837216/8837216-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8837216/pexels-photo-8837216.jpeg',
  ),
  'goddess pose': ExerciseMove(
    'Goddess Pose',
    'https://videos.pexels.com/video-files/6297132/6297132-sd_540_960_24fps.mp4',
    'https://images.pexels.com/videos/6297132/pexels-photo-6297132.jpeg',
  ),
  'tekuk samping berdiri': ExerciseMove(
    'Tekuk Samping Berdiri',
    'https://videos.pexels.com/video-files/8836748/8836748-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8836748/pexels-photo-8836748.jpeg',
  ),
  'plank lengan berlutut': ExerciseMove(
    'Plank Lengan Berlutut',
    'https://videos.pexels.com/video-files/6153809/6153809-sd_506_960_30fps.mp4',
    'https://images.pexels.com/videos/6153809/pexels-photo-6153809.jpeg',
  ),
  'triangle pose': ExerciseMove(
    'Triangle Pose',
    'https://videos.pexels.com/video-files/9001923/9001923-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/9001923/adult-balance-ballerina-ballet-9001923.jpeg',
  ),
  'peregangan punggung & bahu': ExerciseMove(
    'Peregangan Punggung & Bahu',
    'https://videos.pexels.com/video-files/6446263/6446263-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/6446263/a-glass-of-water-afro-after-shower-alarm-6446263.jpeg',
  ),
  'raih lengan ke atas': ExerciseMove(
    'Raih Lengan ke Atas',
    'https://videos.pexels.com/video-files/7590854/7590854-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/7590854/pexels-photo-7590854.jpeg',
  ),
  'side lunge dengan band': ExerciseMove(
    'Side Lunge dengan Band',
    'https://videos.pexels.com/video-files/8893506/8893506-sd_506_960_24fps.mp4',
    'https://images.pexels.com/videos/8893506/adult-beautiful-body-brunette-8893506.jpeg',
  ),
  'langkah samping dengan band': ExerciseMove(
    'Langkah Samping dengan Band',
    'https://videos.pexels.com/video-files/8836976/8836976-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8836976/pexels-photo-8836976.jpeg',
  ),
  'namaste raih ke atas': ExerciseMove(
    'Namaste Raih ke Atas',
    'https://videos.pexels.com/video-files/6152675/6152675-sd_506_960_30fps.mp4',
    'https://images.pexels.com/videos/6152675/pexels-photo-6152675.jpeg',
  ),
  'squat badan': ExerciseMove(
    'Squat Badan',
    'https://videos.pexels.com/video-files/8837221/8837221-sd_506_960_25fps.mp4',
    'https://images.pexels.com/videos/8837221/pexels-photo-8837221.jpeg',
  ),
  'chest press band duduk': ExerciseMove(
    'Chest Press Band Duduk',
    'https://videos.pexels.com/video-files/6297140/6297140-sd_540_960_24fps.mp4',
    'https://images.pexels.com/videos/6297140/pexels-photo-6297140.jpeg',
  ),
  'angkat kaki samping': ExerciseMove(
    'Angkat Kaki Samping',
    'https://videos.pexels.com/video-files/8502423/8502423-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/8502423/pexels-photo-8502423.jpeg',
  ),
  'squat lebar': ExerciseMove(
    'Squat Lebar',
    'https://videos.pexels.com/video-files/9001924/9001924-sd_540_960_25fps.mp4',
    'https://images.pexels.com/videos/9001924/adult-beautiful-bed-body-9001924.jpeg',
  ),
};

/// Gerakan dikelompokkan per aktor (satu sesi rekaman = satu aktor).
/// Sebuah latihan memutar gerakannya sendiri di set 1, lalu gerakan lain
/// dari aktor yang sama di set berikutnya, jadi tiap set videonya berbeda
/// tetapi aktornya tetap sama.
const List<List<String>> exerciseActorGroups = [
  ['squat badan', 'glute bridge dengan bola', "child's pose"],
  ['bicep curl dumbbell', 'tekuk samping berdiri', 'langkah samping dengan band'],
  ['napas duduk bersila', 'peregangan lengan duduk', 'low lunge'],
  ['ayun lengan berdiri', 'peregangan punggung & bahu', 'putar pinggul'],
  ['squat dengan band', 'side lunge dengan band', 'lunge'],
  ['tekuk samping', 'triangle pose', 'squat lebar'],
  ['cat-cow', 'putar badan duduk', 'raih lengan ke atas'],
  ['raih lengan duduk', 'angkat kaki samping', 'tabletop ke downward dog'],
  ['tree pose', 'namaste raih ke atas', 'plank lengan berlutut'],
  ['napas berdiri namaste', 'goddess pose', 'chest press band duduk'],
];

/// Gerakan untuk latihan bernama [name] (huruf kecil): gerakan itu sendiri
/// lebih dulu, lalu gerakan lain dari aktor yang sama. `null` bila tidak
/// ada video untuk latihan ini.
List<ExerciseMove>? movesForExercise(String name) {
  final key = name.trim().toLowerCase();
  final own = exerciseMoves[key];
  if (own == null) return null;
  final group = exerciseActorGroups.firstWhere(
    (g) => g.contains(key),
    orElse: () => [key],
  );
  return [
    own,
    for (final other in group)
      if (other != key && exerciseMoves[other] != null) exerciseMoves[other]!,
  ];
}

/// Deskripsi singkat tiap gerakan (manfaat utama untuk ibu pasca
/// melahirkan). Kunci = nama gerakan dalam huruf kecil.
const Map<String, String> exerciseDescriptions = {
  'tree pose': 'Melatih keseimbangan dan menguatkan kaki serta otot inti.',
  'putar badan duduk': 'Melenturkan punggung dan meredakan kaku setelah menyusui.',
  'napas duduk bersila': 'Relaksasi pernapasan. Penguatan dasar panggul.',
  'squat dengan band': 'Menguatkan paha dan bokong dengan beban ringan dari band.',
  'cat-cow': 'Melenturkan tulang belakang dan meredakan nyeri punggung bawah.',
  'ayun lengan berdiri': 'Pemanasan ringan untuk bahu dan melancarkan peredaran darah.',
  "child's pose": 'Meregangkan punggung dan pinggul sambil menenangkan napas.',
  'low lunge': 'Meregangkan pinggul depan yang kaku dan menguatkan kaki.',
  'raih lengan duduk': 'Meregangkan sisi tubuh dan bahu dengan posisi duduk yang aman.',
  'bicep curl dumbbell': 'Menguatkan lengan untuk menggendong si kecil lebih nyaman.',
  'tekuk samping': 'Meregangkan pinggang dan sisi tubuh secara perlahan.',
  'putar pinggul': 'Melemaskan sendi pinggul dan otot panggul.',
  'napas berdiri namaste': 'Latihan napas dalam untuk menenangkan pikiran dan tubuh.',
  'peregangan lengan duduk': 'Meredakan tegang di lengan dan bahu setelah menggendong.',
  'lunge': 'Menguatkan paha, bokong, dan keseimbangan tubuh.',
  'tabletop ke downward dog': 'Menguatkan bahu dan otot inti sambil meregangkan kaki belakang.',
  'glute bridge dengan bola': 'Menguatkan bokong dan dasar panggul dengan bantuan bola.',
  'goddess pose': 'Menguatkan paha dalam dan membuka pinggul.',
  'tekuk samping berdiri': 'Meregangkan pinggang dan memperbaiki postur berdiri.',
  'plank lengan berlutut': 'Penguatan otot inti versi ringan dengan lutut di lantai.',
  'triangle pose': 'Meregangkan pinggang dan kaki sekaligus melatih keseimbangan.',
  'peregangan punggung & bahu': 'Meredakan pegal punggung atas dan bahu.',
  'raih lengan ke atas': 'Memanjangkan tubuh dan membuka dada untuk napas lebih lega.',
  'side lunge dengan band': 'Menguatkan paha luar dan dalam dengan band ringan.',
  'langkah samping dengan band': 'Menguatkan pinggul samping untuk menstabilkan panggul.',
  'namaste raih ke atas': 'Meregangkan lengan dan bahu sambil mengatur napas.',
  'squat badan': 'Menguatkan kaki dan bokong tanpa alat.',
  'chest press band duduk': 'Menguatkan dada dan lengan dengan posisi duduk yang stabil.',
  'angkat kaki samping': 'Menguatkan pinggul samping dan bokong secara perlahan.',
  'squat lebar': 'Menguatkan paha dalam dan membuka pinggul.',
};
