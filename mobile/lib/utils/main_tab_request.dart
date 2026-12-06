import 'package:flutter/foundation.dart';

/// Permintaan pindah tab di halaman utama dari halaman lain, mis. tombol
/// "Ke Beranda" di layar Latihan Tersimpan. Isi dengan indeks tab
/// (0 Beranda, 1 Progress, 2 Diet, 3 Workout, 4 Setting); MainPage yang
/// memprosesnya lalu mengosongkannya lagi.
final ValueNotifier<int?> mainTabRequest = ValueNotifier<int?>(null);
