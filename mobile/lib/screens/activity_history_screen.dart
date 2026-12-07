import 'package:flutter/material.dart';
import 'package:mobile/widgets/shimmer_skeleton.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/activity_model.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/screens/activity_detail_screen.dart';
import 'package:mobile/screens/tracking_screen.dart';
import 'package:mobile/services/activity_service.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/prefetch_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_page_background.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.skyStrong;
const _blueSoft = AppPalette.skySoft;

const _monthShort = [
  '',
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

const _monthFull = [
  '',
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Jenis aktivitas: label filter, label kartu, ikon, dan warna aksen.
typedef _Kind = ({
  String api,
  String filter,
  IconData icon,
  Color color,
  Color soft,
  double stride,
});

const List<_Kind> _kinds = [
  (
    api: 'running',
    filter: 'Lari',
    icon: Icons.directions_run_rounded,
    color: _blue,
    soft: _blueSoft,
    stride: 1.0,
  ),
  (
    api: 'walking',
    filter: 'Jalan Santai',
    icon: Icons.directions_walk_rounded,
    color: _pink,
    soft: _pinkSoft,
    stride: 0.72,
  ),
  (
    api: 'cycling',
    filter: 'Bersepeda',
    icon: Icons.directions_bike_rounded,
    color: _blue,
    soft: _blueSoft,
    stride: 0,
  ),
];

_Kind _kindOf(String api) =>
    _kinds.firstWhere((k) => k.api == api, orElse: () => _kinds.first);

/// Riwayat lari / jalan / sepeda per bulan, dengan filter jenis aktivitas.
class ActivityHistoryScreen extends StatefulWidget {
  const ActivityHistoryScreen({super.key});

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen> {
  List<ActivityModel> _all = const [];
  bool _loading = true;
  String? _error;

  late DateTime _month; // hari pertama bulan terpilih
  String? _kindFilter; // null = semua jenis

  final _monthScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    // Tampilkan data tersimpan seketika (hasil prefetch / kunjungan lalu),
    // lalu segarkan dari server di belakang layar.
    final cached = ApiCacheManager.instance.getCachedSync(
      Prefetch.activityHistoryKey,
    );
    var hasCache = false;
    if (cached is List && cached.isNotEmpty) {
      _all = List<ActivityModel>.from(cached)
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      _loading = false;
      hasCache = true;
    }
    _fetch(silent: hasCache);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToMonth());
  }

  @override
  void dispose() {
    _monthScroll.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await ActivityService.fetchActivities();
      ApiCacheManager.instance.set(Prefetch.activityHistoryKey, items);
      items.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      if (!mounted) return;
      setState(() {
        _all = items;
        _loading = false;
      });
    } on LangkahSummaryError catch (e) {
      if (!mounted || (silent && _all.isNotEmpty)) return;
      setState(() {
        _all = const [];
        _error = e.userMessage == 'Belum login'
            ? 'Silakan login terlebih dahulu'
            : e.userMessage;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || (silent && _all.isNotEmpty)) return;
      setState(() {
        _all = const [];
        _error = 'Tidak ada koneksi ke server';
        _loading = false;
      });
    }
  }

  /// Bulan yang ditampilkan di deretan pilihan: 5 bulan terakhir s/d sekarang.
  List<DateTime> get _months {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    final list = [
      for (var i = 4; i >= 0; i--) DateTime(now.year, now.month - i),
    ];
    // Bulan dari pemilih kalender yang lebih lama tetap tampil.
    if (!list.contains(_month) && _month.isBefore(current)) {
      list.insert(0, _month);
    }
    return list;
  }

  bool _isCurrentMonth(DateTime m) {
    final now = DateTime.now();
    return m.year == now.year && m.month == now.month;
  }

  List<ActivityModel> get _inMonth => _all.where((a) {
    final d = a.startedAt.toLocal();
    return d.year == _month.year && d.month == _month.month;
  }).toList();

  List<ActivityModel> get _visible {
    final items = _inMonth;
    if (_kindFilter == null) return items;
    return items.where((a) => a.type == _kindFilter).toList();
  }

  void _selectMonth(DateTime m) {
    setState(() {
      _month = m;
      _kindFilter = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToMonth());
  }

  void _scrollToMonth() {
    if (!_monthScroll.hasClients) return;
    final idx = _months.indexOf(_month);
    if (idx < 0) return;
    final target = (idx * 84.0 - 120).clamp(
      0.0,
      _monthScroll.position.maxScrollExtent,
    );
    _monthScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  /// Pemilih bulan dari ikon kalender: 12 bulan terakhir.
  Future<void> _pickMonth() async {
    final s = DashboardStyle.of(context);
    final now = DateTime.now();
    final options = [
      for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i),
    ];
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: s.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pilih Bulan',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.4,
                children: [
                  for (final m in options)
                    _Chip(
                      label: '${_monthShort[m.month]} ${m.year}',
                      selected: m == _month,
                      onTap: () => Navigator.pop(ctx, m),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) _selectMonth(picked);
  }

  Future<void> _startNew() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TrackingScreen()),
    );
    if (mounted) _fetch();
  }

  void _openDetail(ActivityModel a) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ActivityDetailScreen(activity: a)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(s),
              Expanded(
                child: RefreshIndicator(
                  color: _pink,
                  onRefresh: _fetch,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(0, 4, 0, 20),
                    children: [
                      _monthPicker(s),
                      const SizedBox(height: 14),
                      _kindChips(s),
                      const SizedBox(height: 14),
                      ..._body(s),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 14),
                child: _PrimaryButton(
                  icon: Icons.add_rounded,
                  label: 'Mulai Aktivitas Baru',
                  onTap: _startNew,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(DashboardStyle s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          _SquareButton(
            icon: Icons.arrow_back_ios_new_rounded,
            iconSize: 17,
            color: _pink,
            background: s.isDark ? _pink.withValues(alpha: 0.18) : _pinkSoft,
            tooltip: 'Kembali',
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riwayat Aktivitas',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: s.ink,
                  ),
                ),
                Text(
                  'Pemulihan pascamelahirkan Bunda',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: s.muted),
                ),
              ],
            ),
          ),
          _SquareButton(
            icon: Icons.calendar_month_outlined,
            color: _blue,
            background: s.isDark ? _blue.withValues(alpha: 0.18) : _blueSoft,
            tooltip: 'Pilih bulan',
            onTap: _pickMonth,
          ),
        ],
      ),
    );
  }

  Widget _monthPicker(DashboardStyle s) {
    final months = _months;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Pilih Periode Bulan',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: s.ink,
                  ),
                ),
              ),
              Text(
                'Tahun ${_month.year}',
                style: TextStyle(fontSize: 12, color: s.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            controller: _monthScroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: months.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final m = months[i];
              final now = DateTime.now();
              var label = _monthShort[m.month];
              if (m.year != now.year) label = '$label ${m.year}';
              if (_isCurrentMonth(m)) label = '$label (Aktif)';
              return _Chip(
                label: label,
                selected: m == _month,
                onTap: () => _selectMonth(m),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _kindChips(DashboardStyle s) {
    final inMonth = _inMonth;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _Chip(
            label: 'Semua (${inMonth.length})',
            selected: _kindFilter == null,
            onTap: () => setState(() => _kindFilter = null),
          ),
          for (final k in _kinds) ...[
            const SizedBox(width: 8),
            _Chip(
              label: k.filter,
              selected: _kindFilter == k.api,
              outlined: true,
              onTap: () => setState(
                () => _kindFilter = _kindFilter == k.api ? null : k.api,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _body(DashboardStyle s) {
    if (_loading) {
      return const [
        SkeletonList(
          itemCount: 3,
          itemHeight: 132,
          padding: EdgeInsets.only(top: 12),
        ),
      ];
    }
    if (_error != null) {
      return [
        _EmptyState(
          icon: Icons.wifi_off_rounded,
          title: _error!,
          message: 'Tarik ke bawah atau ketuk tombol untuk memuat ulang.',
          actionLabel: 'Muat ulang',
          onAction: _fetch,
        ),
      ];
    }
    final items = _visible;
    if (items.isEmpty) {
      return [
        _EmptyState(
          icon: Icons.directions_run_rounded,
          title: 'Belum ada aktivitas di ${_monthFull[_month.month]}',
          message:
              'Mulai lari, jalan santai, atau bersepeda untuk mencatat '
              'pemulihan Bunda.',
        ),
      ];
    }
    return [
      for (final a in items)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: _ActivityCard(activity: a, onTap: () => _openDetail(a)),
        ),
    ];
  }
}

// ── Kartu aktivitas ───────────────────────────────────────────

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity, required this.onTap});

  final ActivityModel activity;
  final VoidCallback onTap;

  static final _date = DateFormat('d MMM yyyy · HH:mm', 'id');
  static final _num = NumberFormat('0.0#', 'id');

  String _duration(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = (sec % 60).toString().padLeft(2, '0');
    return h > 0 ? '${h}j ${m}m' : '${m}m ${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final a = activity;
    final kind = _kindOf(a.type);
    final hasPace = a.pace != null && a.pace!.isNotEmpty && a.pace != '0:00';
    final hasRoute = a.coordinates.length >= 2;
    final steps = kind.stride > 0
        ? (a.distanceKm * 1000 / kind.stride).round()
        : 0;
    final distance = '${_num.format(a.distanceKm)} km';

    final stats = <(String, String, Color?)>[
      if (hasPace) ...[
        ('Jarak', distance, null),
        ('Pace', '${a.pace} /km', null),
        ('Durasi', _duration(a.durationSeconds), null),
        ('Kalori', '${a.calories} kkal', _pink),
      ] else ...[
        ('Durasi', _duration(a.durationSeconds), null),
        ('Kalori', '${a.calories} kkal', _pink),
        ('Jarak', distance, null),
      ],
    ];

    return Material(
      color: s.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: s.isDark ? s.hairline : AppPalette.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: s.isDark
                          ? kind.color.withValues(alpha: 0.2)
                          : kind.soft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(kind.icon, color: kind.color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                a.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: s.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _Tag(
                              text: 'Luar Ruangan',
                              color: kind.color,
                              background: s.isDark
                                  ? kind.color.withValues(alpha: 0.18)
                                  : kind.soft,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_date.format(a.startedAt.toLocal())} WIB',
                          style: TextStyle(fontSize: 12, color: s.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: s.isDark ? s.track : const Color(0xFFF7F7FA),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    for (final (label, value, color) in stats)
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              label,
                              style: TextStyle(fontSize: 11, color: s.muted),
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                value,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: color ?? s.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (hasRoute) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppPalette.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Rute terekam GPS',
                      style: TextStyle(fontSize: 12, color: s.muted),
                    ),
                  ] else if (steps > 0)
                    Text(
                      '${NumberFormat.decimalPattern('id').format(steps)} '
                      'langkah tercapai',
                      style: TextStyle(fontSize: 12, color: s.muted),
                    )
                  else
                    Text(
                      'Rute tidak terekam',
                      style: TextStyle(fontSize: 12, color: s.muted),
                    ),
                  const Spacer(),
                  Text(
                    hasRoute ? 'Peta Rute' : 'Lihat Detail',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: hasRoute ? _blue : _pink,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: hasRoute ? _blue : _pink,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Komponen kecil ────────────────────────────────────────────

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.color,
    required this.background,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 21,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: iconSize, color: color),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.outlined = false,
  });

  final String label;
  final bool selected;
  final bool outlined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: selected ? _pink : s.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? _pink
              : (s.isDark ? s.hairline : AppPalette.cardBorder),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? Colors.white : s.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: s.isDark ? _pink.withValues(alpha: 0.18) : _pinkSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 30, color: _pink),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: s.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: s.muted, height: 1.4),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(backgroundColor: _pink),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppPalette.buttonGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _pink.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
