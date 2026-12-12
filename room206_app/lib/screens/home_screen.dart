import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/media_models.dart';
import '../services/providers_service.dart';
import '../services/storage_service.dart';
import '../services/updater_service.dart';
import 'details_screen.dart';
import 'downloads_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const List<String> _wallpapers = [
    'assets/wallpapers/hero_1.jpg',
    'assets/wallpapers/hero_2.jpg',
    'assets/wallpapers/hero_3.jpg',
    'assets/wallpapers/hero_4.jpg',
    'assets/wallpapers/hero_5.jpg',
    'assets/wallpapers/hero_6.jpg',
    'assets/wallpapers/hero_7.jpg',
    'assets/wallpapers/hero_8.jpg',
    'assets/wallpapers/hero_9.jpg',
    'assets/wallpapers/hero_10.jpg',
  ];

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ProvidersService _providers = ProvidersService();
  final StorageService _storage = StorageService();
  final UpdaterService _updater = UpdaterService();

  late final String _topWallpaper;
  late final String _bottomWallpaper;

  List<String> _history = [];
  List<MediaItem> _latest = [];
  List<MediaItem> _results = [];
  bool _loadingLatest = true;
  bool _isSearching = false;
  bool _showingSearch = false;
  String _activeQuery = '';
  String? _error;
  int _searchSeq = 0;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    final topIdx = rng.nextInt(_wallpapers.length);
    final botIdx = (topIdx + 1 + rng.nextInt(_wallpapers.length - 1)) % _wallpapers.length;
    _topWallpaper = _wallpapers[topIdx];
    _bottomWallpaper = _wallpapers[botIdx];

    _loadHistory();
    _loadLatest();
    _checkWednesdayAutoUpdate();
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final hist = await _storage.getSearchHistory();
    if (mounted) setState(() => _history = hist);
  }

  Future<void> _loadLatest() async {
    setState(() => _loadingLatest = true);
    try {
      final items = await _providers.getLatestMovies();
      if (!mounted) return;
      setState(() {
        _latest = items;
        _loadingLatest = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingLatest = false);
    }
  }

  /// Automatically checks GitHub every Wednesday and shows a small popup if an update is available.
  Future<void> _checkWednesdayAutoUpdate() async {
    final shouldCheck = await _storage.shouldRunWednesdayCheck();
    if (!shouldCheck) return;
    final info = await _updater.checkForUpdates();
    await _storage.markWednesdayChecked();
    if (!mounted || !info.hasUpdate) return;
    _showUpdatePopup(info);
  }

  void _showUpdatePopup(UpdateInfo info) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141824),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFF5C518), width: 0.8),
        ),
        title: const Row(
          children: [
            Icon(Icons.system_update_rounded, color: Color(0xFFF5C518)),
            SizedBox(width: 10),
            Text(
              'Update Available',
              style: TextStyle(color: Colors.white, fontSize: 17),
            ),
          ],
        ),
        content: Text(
          '${info.message}\n\n${info.releaseNotes}',
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Later', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF5C518),
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final target = info.apkDownloadUrl ?? info.releaseUrl;
              await launchUrl(
                Uri.parse(target),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text('Update Now'),
          ),
        ],
      ),
    );
  }

  Future<void> _performSearch(String query, {bool saveToHistory = true}) async {
    final clean = query.trim();
    if (clean.isEmpty) return;

    final seq = ++_searchSeq;
    _searchFocus.unfocus();

    setState(() {
      _showingSearch = true;
      _activeQuery = clean;
      _isSearching = true;
      _results = [];
      _error = null;
    });

    if (saveToHistory) {
      await _storage.addSearchQuery(clean);
      await _loadHistory();
      _searchController.clear();
    }

    try {
      final finalItems = await _providers.searchAll(
        clean,
        onPartial: (partial) {
          if (!mounted || seq != _searchSeq) return;
          setState(() {
            _results = partial;
            if (partial.isNotEmpty) _isSearching = false;
          });
        },
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = finalItems;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isSearching = false;
        _error = 'Search failed. Check your internet connection.';
      });
    }
  }

  void _resetToHome() {
    _searchSeq++;
    _searchController.clear();
    _searchFocus.unfocus();
    setState(() {
      _showingSearch = false;
      _activeQuery = '';
      _results = [];
      _error = null;
      _isSearching = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    }
  }

  void _openDetails(MediaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailsScreen(
          item: item,
          providers: _providers,
          storage: _storage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayItems = _showingSearch ? _results : _latest;
    final isLoading = _showingSearch ? _isSearching : _loadingLatest;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: RefreshIndicator(
        color: const Color(0xFFF5C518),
        backgroundColor: const Color(0xFF151924),
        onRefresh: () async {
          if (_showingSearch && _activeQuery.isNotEmpty) {
            await _performSearch(_activeQuery, saveToHistory: false);
          } else {
            await _loadLatest();
          }
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // TOP HERO BANNER (Darkened comic art — no blur!)
            SliverToBoxAdapter(
              child: _buildTopHeroBanner(),
            ),

            // SECTION HEADER
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 18,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5C518),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _showingSearch
                            ? 'Results for "$_activeQuery"'
                            : 'Latest Movies & Series',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_showingSearch)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFF5C518),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _resetToHome,
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Clear', style: TextStyle(fontSize: 12.5)),
                      )
                    else if (displayItems.isNotEmpty)
                      Text(
                        '${displayItems.length}',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // LOADING / ERROR / EMPTY / GRID
            if (isLoading && displayItems.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 54),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Color(0xFFF5C518)),
                        SizedBox(height: 12),
                        Text(
                          'Loading movies...',
                          style: TextStyle(color: Colors.white54, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_showingSearch && _error != null && displayItems.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 14.5),
                  ),
                ),
              )
            else if (displayItems.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  child: Column(
                    children: [
                      const Icon(Icons.movie_filter_rounded, color: Colors.white24, size: 48),
                      const SizedBox(height: 10),
                      Text(
                        _showingSearch
                            ? 'No results found for "$_activeQuery".'
                            : 'Pull down to refresh latest movies.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white54, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 11,
                    crossAxisSpacing: 9,
                    childAspectRatio: 0.61,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildMovieCard(displayItems[index]),
                    childCount: displayItems.length,
                  ),
                ),
              ),

            // BOTTOM FOOTER BANNER (Darkened comic art — exact match to top!)
            SliverToBoxAdapter(
              child: _buildBottomBanner(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeroBanner() {
    return SizedBox(
      height: 300,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            _topWallpaper,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
          // Smooth dark cinema gradient overlay (no blur!)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x8A0B0E14),
                  Color(0x9E0B0E14),
                  Color(0xE80B0E14),
                  Color(0xFF0B0E14),
                ],
                stops: [0.0, 0.38, 0.78, 1.0],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Column(
                children: [
                  // Top Bar: Settings gear (top-left) and Downloads (top-right)
                  Row(
                    children: [
                      _topIconButton(
                        tooltip: 'Settings',
                        icon: Icons.settings_rounded,
                        color: Colors.white,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SettingsScreen(
                                storage: _storage,
                                updater: _updater,
                              ),
                            ),
                          );
                        },
                      ),
                      const Spacer(),
                      _topIconButton(
                        tooltip: 'Downloads',
                        icon: Icons.download_for_offline_rounded,
                        color: const Color(0xFFF5C518),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DownloadsScreen(storage: _storage),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Branding
                  GestureDetector(
                    onTap: _resetToHome,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/icon/room206_icon.png',
                          width: 36,
                          height: 36,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Room 206',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Search Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _buildSearchBar(),
                  ),
                  // Recent Search History (up to 7 compact chips)
                  if (_history.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 30,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        itemCount: _history.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final term = _history[idx];
                          return GestureDetector(
                            onTap: () => _performSearch(term, saveToHistory: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.history_rounded,
                                      color: Colors.white54, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    term,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topIconButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: color, size: 24),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xD9151924),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF5C518).withValues(alpha: 0.65),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onSubmitted: (val) => _performSearch(val, saveToHistory: true),
        style: const TextStyle(color: Colors.white, fontSize: 15.5),
        cursorColor: const Color(0xFFF5C518),
        decoration: InputDecoration(
          hintText: 'Search your movie...',
          hintStyle: const TextStyle(color: Colors.white54, fontSize: 14.5),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFFF5C518),
            size: 22,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
                      onPressed: () => _searchController.clear(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded,
                          color: Color(0xFFF5C518), size: 20),
                      onPressed: () =>
                          _performSearch(_searchController.text, saveToHistory: true),
                    ),
                  ],
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildMovieCard(MediaItem item) {
    return GestureDetector(
      onTap: () => _openDetails(item),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF151924),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Colors.white10),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: item.posterUrl.isNotEmpty
                  ? Image.network(
                      item.posterUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(Icons.movie_rounded, color: Colors.white24, size: 30),
                      ),
                    )
                  : const Center(
                      child: Icon(Icons.movie_rounded, color: Colors.white24, size: 30),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                  if (item.year.isNotEmpty || item.rating.isNotEmpty || item.sources.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        [
                          if (item.year.isNotEmpty) item.year,
                          if (item.rating.isNotEmpty) '★${item.rating}',
                          if (item.sources.length > 1) '${item.sources.length} srv',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFF5C518),
                          fontSize: 9.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBanner() {
    return SizedBox(
      height: 190,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            _bottomWallpaper,
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0B0E14),
                  Color(0xCC0B0E14),
                  Color(0xE60B0E14),
                ],
                stops: [0.0, 0.4, 1.0],
              ),
            ),
          ),
          const Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'king tech 1120',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  'Referenced from MovieBox-TUI',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
