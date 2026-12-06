import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/pages/diet/supplement_detail_page.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:skeletonizer/skeletonizer.dart';

class AddSupplementPage extends StatefulWidget {
  final Supplement? supplement;
  const AddSupplementPage({super.key, this.supplement});

  @override
  State<AddSupplementPage> createState() => _AddSupplementPageState();
}

class _AddSupplementPageState extends State<AddSupplementPage>
    with AutomaticKeepAliveClientMixin {
  static const int _pageSize = CatalogRepository.defaultBrowseBatchSize;
  static const double _rowHeight = 64.0;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _listScrollController = ScrollController();
  Timer? _debounce;
  Timer? _syncDelayTimer;

  List<Supplement> _supplements = [];
  bool _isSearching = false;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  bool _hasQuery = false;
  bool _catalogReady = false;
  bool _checkingCatalog = true;
  int _loadToken = 0;
  int _lastSeenRevision =
      CatalogRepository.instance.stateNotifier.value.dataRevision;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _listScrollController.addListener(_onListScroll);
    CatalogRepository.instance.stateNotifier
        .addListener(_onCatalogStateChanged);

    final cached = CatalogRepository.instance.peekInitialSupplementsSync();
    if (cached != null && cached.isNotEmpty) {
      _supplements = List<Supplement>.of(cached);
      _catalogReady = true;
      _checkingCatalog = false;
      _hasMore = cached.length >= _pageSize;
      _scheduleDeferredSync();
    } else {
      _initCatalogCheck();
    }

    if (widget.supplement != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final result = await Navigator.push<Supplement>(
          context,
          MaterialPageRoute(
            builder: (context) =>
                SupplementDetailPage(supplement: widget.supplement!),
          ),
        );
        if (!mounted) return;
        Navigator.pop(context, result);
      });
    }
  }

  void _scheduleDeferredSync() {
    _syncDelayTimer?.cancel();
    _syncDelayTimer = Timer(const Duration(milliseconds: 380), () {
      if (mounted) {
        unawaited(CatalogRepository.instance.syncCatalogs());
      }
    });
  }

  void _onListScroll() {
    if (_isLoadingMore || !_hasMore || _isSearching) return;
    if (!_listScrollController.hasClients) return;
    final pos = _listScrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 380) {
      unawaited(_loadMoreSupplements());
    }
  }

  Future<void> _initCatalogCheck() async {
    final ready =
        await CatalogRepository.instance.isSupplementCatalogAvailable();
    if (!mounted) return;
    setState(() {
      _catalogReady = ready;
      _checkingCatalog = false;
    });
    if (ready) {
      await _loadLocalSupplements(_searchController.text);
      _scheduleDeferredSync();
    } else {
      unawaited(CatalogRepository.instance.syncCatalogs());
    }
  }

  void _onCatalogStateChanged() {
    final snap = CatalogRepository.instance.stateNotifier.value;
    if (!mounted) return;
    final becameReady = !_catalogReady && snap.supplementsReady;
    final revisionChanged = snap.dataRevision != _lastSeenRevision;
    _lastSeenRevision = snap.dataRevision;

    if (_catalogReady != snap.supplementsReady || _checkingCatalog) {
      setState(() {
        _catalogReady = snap.supplementsReady;
        _checkingCatalog = false;
      });
    }
    if (snap.supplementsReady &&
        (becameReady || revisionChanged || _supplements.isEmpty)) {
      unawaited(
        _loadLocalSupplements(_searchController.text, showSpinner: false),
      );
    }
  }

  Future<void> _loadLocalSupplements(
    String? rawQuery, {
    bool showSpinner = true,
  }) async {
    final trimmed = rawQuery?.trim() ?? '';
    final token = ++_loadToken;
    _isLoadingMore = false;

    if (!_catalogReady) {
      final ready =
          await CatalogRepository.instance.isSupplementCatalogAvailable();
      if (!mounted || token != _loadToken) return;
      setState(() => _catalogReady = ready);
      if (!ready) {
        unawaited(CatalogRepository.instance.syncCatalogs());
        return;
      }
    }

    if (trimmed.isEmpty) {
      final syncCached =
          CatalogRepository.instance.peekInitialSupplementsSync();
      if (syncCached != null && syncCached.isNotEmpty) {
        if (!mounted || _searchController.text.trim().isNotEmpty) return;
        setState(() {
          _supplements = List<Supplement>.of(syncCached);
          _hasMore = syncCached.length >= _pageSize;
          _isSearching = false;
        });
        return;
      }
    }

    if (showSpinner && mounted && _supplements.isEmpty) {
      setState(() => _isSearching = true);
    }

    final results = trimmed.isEmpty
        ? await CatalogRepository.instance.getAllSupplements(
            limit: _pageSize,
            offset: 0,
          )
        : await CatalogRepository.instance.searchSupplements(
            trimmed,
            limit: _pageSize,
            offset: 0,
          );
    if (!mounted || token != _loadToken) return;
    if (_searchController.text.trim() != trimmed) return;

    setState(() {
      _supplements = List<Supplement>.of(results);
      _hasMore = results.length >= _pageSize;
      _isSearching = false;
    });
  }

  Future<void> _loadMoreSupplements() async {
    if (_isLoadingMore || !_hasMore || !_catalogReady) return;
    final trimmed = _searchController.text.trim();
    final token = _loadToken;
    final currentOffset = _supplements.length;
    _isLoadingMore = true;

    try {
      final nextBatch = trimmed.isEmpty
          ? await CatalogRepository.instance.getAllSupplements(
              limit: _pageSize,
              offset: currentOffset,
            )
          : await CatalogRepository.instance.searchSupplements(
              trimmed,
              limit: _pageSize,
              offset: currentOffset,
            );
      if (!mounted || token != _loadToken) return;
      if (_searchController.text.trim() != trimmed) return;

      setState(() {
        _supplements.addAll(nextBatch);
        _hasMore = nextBatch.length >= _pageSize;
      });
    } finally {
      _isLoadingMore = false;
    }
  }

  void _onSearchChanged(String value) {
    final hasText = value.trim().isNotEmpty;
    if (_hasQuery != hasText) {
      setState(() => _hasQuery = hasText);
    }

    _debounce?.cancel();
    if (!hasText) {
      unawaited(_loadLocalSupplements(''));
      return;
    }

    _debounce = Timer(
      const Duration(milliseconds: 90),
      () => _loadLocalSupplements(value),
    );
  }

  Future<void> _openDetail(Supplement supplement) async {
    _focusNode.unfocus();
    final result = await Navigator.push<Supplement>(
      context,
      MaterialPageRoute(
        builder: (context) => SupplementDetailPage(supplement: supplement),
      ),
    );
    if (result != null && mounted) Navigator.pop(context, result);
  }

  @override
  void dispose() {
    CatalogRepository.instance.stateNotifier
        .removeListener(_onCatalogStateChanged);
    _listScrollController.removeListener(_onListScroll);
    _listScrollController.dispose();
    _debounce?.cancel();
    _syncDelayTimer?.cancel();
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final surface = isDark ? darkSurface : lightSurface;
    final searchBg = surface;
    final searchText = textPrimary;
    final hintColor = textSecondary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 19,
            color: textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Cari Suplemen',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: textPrimary,
            fontSize: 17,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: RepaintBoundary(
              child: _SupplementSearchInputBar(
                controller: _searchController,
                focusNode: _focusNode,
                searchBg: searchBg,
                searchText: searchText,
                hintColor: hintColor,
                onChanged: _onSearchChanged,
                onSubmitted: _loadLocalSupplements,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: RepaintBoundary(
              child: ValueListenableBuilder<CatalogStateSnapshot>(
                valueListenable: CatalogRepository.instance.stateNotifier,
                builder: (context, catalogSnap, _) {
                  return _buildBody(
                    isDark: isDark,
                    surface: surface,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    catalogSnap: catalogSnap,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required bool isDark,
    required Color surface,
    required Color textPrimary,
    required Color textSecondary,
    required CatalogStateSnapshot catalogSnap,
  }) {
    final ready = _catalogReady || catalogSnap.supplementsReady;

    if (_checkingCatalog || (!ready && catalogSnap.isInitialDownloading)) {
      return _buildLoadingSkeleton(
        isDark,
        surface,
        textSecondary,
        caption: 'Mengunduh katalog suplemen untuk pertama kali...',
      );
    }

    if (!ready) {
      return _buildCatalogUnavailable(isDark, textPrimary, textSecondary);
    }

    if (_isSearching && _supplements.isEmpty) {
      return _buildLoadingSkeleton(isDark, surface, textSecondary);
    }
    if (_supplements.isEmpty) return _buildNotFound(textSecondary);
    return _buildList(isDark, surface, textPrimary, textSecondary);
  }

  Widget _buildCatalogUnavailable(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_download_outlined,
              size: 48,
              color: isDark ? darkBorder : const Color(0xFFC7C7CC),
            ),
            const SizedBox(height: 14),
            Text(
              'Katalog Suplemen Belum Tersedia',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Hubungkan perangkat ke internet terlebih dahulu untuk mengunduh katalog suplemen pertama kali.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            TextButton(
              onPressed: () => CatalogRepository.instance.syncCatalogs(),
              child: const Text(
                'Unduh Katalog',
                style: TextStyle(
                  color: AppPalette.rose,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton(
    bool isDark,
    Color surface,
    Color textSecondary, {
    String? caption,
  }) {
    final shimmerBase =
        isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEEEEEE);
    final shimmerHighlight =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFFFFFFF);
    final blockColor =
        isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE0E0E0);

    return Column(
      children: [
        if (caption != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(
              caption,
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary, fontSize: 13),
            ),
          ),
        Expanded(
          child: Skeletonizer(
            enabled: true,
            effect: ShimmerEffect(
              baseColor: shimmerBase,
              highlightColor: shimmerHighlight,
              duration: const Duration(milliseconds: 1200),
            ),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 6,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, _) => Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 14,
                            width: 180,
                            decoration: BoxDecoration(
                              color: blockColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 12,
                            width: 110,
                            decoration: BoxDecoration(
                              color: blockColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: blockColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotFound(Color textSecondary) {
    return Center(
      child: Text(
        _hasQuery ? 'Produk tidak ditemukan' : 'Memuat daftar suplemen...',
        style: TextStyle(color: textSecondary, fontSize: 15),
      ),
    );
  }

  Widget _buildList(
    bool isDark,
    Color cardColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final dividerColor = isDark ? darkBorder : AppPalette.cardBorder;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;

    return ListView.builder(
      controller: _listScrollController,
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSafe + 24),
      itemCount: _supplements.length,
      itemExtent: _rowHeight,
      cacheExtent: 384.0,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final supplement = _supplements[index];
        final isLast = index == _supplements.length - 1;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDetail(supplement),
          child: Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.vertical(
                top: index == 0 ? const Radius.circular(12) : Radius.zero,
                bottom: isLast ? const Radius.circular(12) : Radius.zero,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                supplement.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: textPrimary,
                                ),
                              ),
                              if (supplement.packaging.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  supplement.packaging,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.add,
                          size: 22,
                          color: AppPalette.rose,
                        ),
                      ],
                    ),
                  ),
                ),
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Divider(
                      height: 1,
                      thickness: 0.5,
                      color: dividerColor,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SupplementSearchInputBar extends StatelessWidget {
  const _SupplementSearchInputBar({
    required this.controller,
    required this.focusNode,
    required this.searchBg,
    required this.searchText,
    required this.hintColor,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Color searchBg;
  final Color searchText;
  final Color hintColor;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: searchBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Icon(Icons.search, color: hintColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: TextStyle(
                fontSize: 15,
                color: searchText,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'Cari nama produk suplemen…',
                hintStyle: TextStyle(
                  color: hintColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) {
                return const SizedBox(width: 8);
              }
              return GestureDetector(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.cancel, color: hintColor, size: 16),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
