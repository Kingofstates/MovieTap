/**
 * Room 206 - Cinema & Anime Streaming Platform (v3.0)
 * Features:
 * - AnimeWorld-inspired Centered Hero with Wallpaper Crossfade Loop (hero_1.jpg to hero_10.jpg)
 * - Multi-Engine Search (MovieBox, Dramachi, 4KHDHub, All) with Rich Poster Suggestions
 * - Telugu Priority for Default Audio Language
 * - Hotstar/Disney+ Dual-Column Audio & Subtitles In-Player Drawer
 * - Fixed Subtitle Overlay (no duplicate cues)
 * - Browser Video & Subtitle Downloader (Details Page & In-Player)
 * - Smooth scroll navigation to Movies/Series catalog
 * - Watch History & Watchlist persistence
 */

// Wallpapers list (watermark-free 10-image collection)
const WALLPAPERS = [
  '/static/wallpapers/hero_1.jpg',
  '/static/wallpapers/hero_2.jpg',
  '/static/wallpapers/hero_3.jpg',
  '/static/wallpapers/hero_4.jpg',
  '/static/wallpapers/hero_5.jpg',
  '/static/wallpapers/hero_6.jpg',
  '/static/wallpapers/hero_7.jpg',
  '/static/wallpapers/hero_8.jpg',
  '/static/wallpapers/hero_9.jpg',
  '/static/wallpapers/hero_10.jpg'
];

// Global State
const state = {
  activeTab: 'home',
  activeFilter: 'all',
  activeProvider: 'all',
  catalogItems: [],
  tabCache: {},
  isLoadingCatalog: false,
  currentDetails: null,
  activeDub: null,
  selectedSeason: 1,
  selectedEpisode: 1,
  currentStreams: [],
  activeStream: null,
  currentCaptions: [],
  activeCaption: null,
  watchHistory: JSON.parse(localStorage.getItem('room206_history') || localStorage.getItem('movietap_history') || localStorage.getItem('moviebox_history') || '[]'),
  watchlist: JSON.parse(localStorage.getItem('room206_watchlist') || localStorage.getItem('movietap_watchlist') || localStorage.getItem('moviebox_watchlist') || '[]'),
  searchHistory: JSON.parse(localStorage.getItem('room206_search_history') || '[]'),
  isScrubbing: false,
  itemServersMap: {},
  currentMergedServers: [],
  activeServer: null,
  playbackSessionId: 0,
  searchTimeout: null,
  controlsTimeout: null,
  wallpaperIndex: 0,
  wallpaperInterval: null,
  isPlaying: false,

  // Download Dialog State
  downloadDub: null,
  downloadStream: null,
  downloadCaption: null
};

// DOM Mapping
const DOM = {
  // Navigation & Branding
  brandLogo: document.getElementById('brandLogo'),
  navLinks: document.querySelectorAll('.nav-links .nav-link'),
  heroNavButtons: document.querySelectorAll('.hero-pill-btn'),
  watchlistCount: document.getElementById('watchlistCount'),
  heroWatchlistCount: document.getElementById('heroWatchlistCount'),
  btnQuickSearch: document.getElementById('btnQuickSearch'),

  // Views & Sections
  homeView: document.getElementById('homeView'),
  searchResultsView: document.getElementById('searchResultsView'),
  watchlistView: document.getElementById('watchlistView'),
  catalogSection: document.getElementById('catalogSection'),
  catalogHeaderTitle: document.getElementById('catalogHeaderTitle'),
  searchHeaderTitle: document.getElementById('searchHeaderTitle'),
  backToHomeBtn: document.getElementById('backToHomeBtn'),

  // Grids
  trendingGrid: document.getElementById('trendingGrid'),
  searchGrid: document.getElementById('searchGrid'),
  watchlistGrid: document.getElementById('watchlistGrid'),
  continueWatchingSection: document.getElementById('continueWatchingSection'),
  continueWatchingGrid: document.getElementById('continueWatchingGrid'),
  clearHistoryBtn: document.getElementById('clearHistoryBtn'),
  clearWatchlistBtn: document.getElementById('clearWatchlistBtn'),

  // Wallpapers
  wallpaperLoopBg: document.getElementById('wallpaperLoopBg'),
  wallpaperBottomBg: document.getElementById('wallpaperBottomBg'),

  // Search
  searchInput: document.getElementById('searchInput'),
  searchClear: document.getElementById('searchClear'),
  searchSubmitBtn: document.getElementById('searchSubmitBtn'),
  suggestionsDropdown: document.getElementById('suggestionsDropdown'),
  quickGenreTags: document.getElementById('quickGenreTags'),

  // Details Modal
  detailsModal: document.getElementById('detailsModal'),
  modalBackdrop: document.getElementById('modalBackdrop'),
  modalCloseBtn: document.getElementById('modalCloseBtn'),
  modalHeroBg: document.getElementById('modalHeroBg'),
  modalPoster: document.getElementById('modalPoster'),
  modalTitle: document.getElementById('modalTitle'),
  modalType: document.getElementById('modalType'),
  modalProvider: document.getElementById('modalProvider'),
  modalRating: document.getElementById('modalRating'),
  modalYear: document.getElementById('modalYear'),
  modalDuration: document.getElementById('modalDuration'),
  modalGenres: document.getElementById('modalGenres'),
  modalDescription: document.getElementById('modalDescription'),
  modalDirectorRow: document.getElementById('modalDirectorRow'),
  modalDirector: document.getElementById('modalDirector'),
  modalStarsRow: document.getElementById('modalStarsRow'),
  modalStars: document.getElementById('modalStars'),
  modalPlayBtn: document.getElementById('modalPlayBtn'),
  modalDownloadBtn: document.getElementById('modalDownloadBtn'),
  modalWatchlistBtn: document.getElementById('modalWatchlistBtn'),
  modalShareBtn: document.getElementById('modalShareBtn'),

  // Server Selector in Modal
  modalServerSection: document.getElementById('modalServerSection'),
  modalServersGrid: document.getElementById('modalServersGrid'),
  serversCount: document.getElementById('serversCount'),

  // Audio Languages in Modal
  modalAudioSection: document.getElementById('modalAudioSection'),
  modalAudioChipsGrid: document.getElementById('modalAudioChipsGrid'),
  audioLanguagesCount: document.getElementById('audioLanguagesCount'),

  // TV Series Section
  modalSeriesSection: document.getElementById('modalSeriesSection'),
  seasonSelect: document.getElementById('seasonSelect'),
  episodeGrid: document.getElementById('episodeGrid'),

  // Stream & Subtitles Previews
  streamQualitiesList: document.getElementById('streamQualitiesList'),
  qualitiesCount: document.getElementById('qualitiesCount'),
  modalSubtitlesList: document.getElementById('modalSubtitlesList'),
  subtitlesCount: document.getElementById('subtitlesCount'),

  // Download Modal
  downloadModal: document.getElementById('downloadModal'),
  downloadModalBackdrop: document.getElementById('downloadModalBackdrop'),
  downloadModalCloseBtn: document.getElementById('downloadModalCloseBtn'),
  downloadMediaTitle: document.getElementById('downloadMediaTitle'),
  downloadMediaSubtitle: document.getElementById('downloadMediaSubtitle'),
  downloadLangChips: document.getElementById('downloadLangChips'),
  downloadQualityChips: document.getElementById('downloadQualityChips'),
  downloadSubtitleChips: document.getElementById('downloadSubtitleChips'),
  btnCancelDownload: document.getElementById('btnCancelDownload'),
  btnConfirmDownload: document.getElementById('btnConfirmDownload'),

  // Video Player
  playerModal: document.getElementById('playerModal'),
  playerContainer: document.getElementById('playerContainer'),
  videoElement: document.getElementById('videoElement'),
  embedPlayerFrame: document.getElementById('embedPlayerFrame'),
  subtitleOverlay: document.getElementById('subtitleOverlay'),
  playerCloseBtn: document.getElementById('playerCloseBtn'),
  playerMediaTitle: document.getElementById('playerMediaTitle'),
  playerMediaSubtitle: document.getElementById('playerMediaSubtitle'),
  playerAudioBadge: document.getElementById('playerAudioBadge'),
  playerQualityBadge: document.getElementById('playerQualityBadge'),
  playerCenterOverlay: document.getElementById('playerCenterOverlay'),
  playerBigPlayBtn: document.getElementById('playerBigPlayBtn'),
  playerSpinner: document.getElementById('playerSpinner'),
  playerControlsBar: document.getElementById('playerControlsBar'),
  embedServerBar: document.getElementById('embedServerBar'),
  btnPlayerShare: document.getElementById('btnPlayerShare'),
  playerGestureLayer: document.getElementById('playerGestureLayer'),
  seekLeftIndicator: document.getElementById('seekLeftIndicator'),
  seekLeftText: document.getElementById('seekLeftText'),
  seekRightIndicator: document.getElementById('seekRightIndicator'),
  seekRightText: document.getElementById('seekRightText'),

  // Hotstar Audio & Subtitles Drawer
  audioSubDrawer: document.getElementById('audioSubDrawer'),
  drawerCloseBtn: document.getElementById('drawerCloseBtn'),
  btnAudioSubtitles: document.getElementById('btnAudioSubtitles'),
  drawerAudioList: document.getElementById('drawerAudioList'),
  drawerSubtitlesList: document.getElementById('drawerSubtitlesList'),

  // Player Controls
  progressContainer: document.getElementById('progressContainer'),
  progressTrack: document.querySelector('.player-progress-track'),
  progressBuffered: document.getElementById('progressBuffered'),
  progressFilled: document.getElementById('progressFilled'),
  progressHoverTime: document.getElementById('progressHoverTime'),
  btnPlayPause: document.getElementById('btnPlayPause'),
  btnRewind: document.getElementById('btnRewind'),
  btnForward: document.getElementById('btnForward'),
  btnVolume: document.getElementById('btnVolume'),
  volumeSlider: document.getElementById('volumeSlider'),
  currentTime: document.getElementById('currentTime'),
  totalDuration: document.getElementById('totalDuration'),
  btnNextEpisode: document.getElementById('btnNextEpisode'),
  btnQuality: document.getElementById('btnQuality'),
  qualityBadgeLabel: document.getElementById('qualityBadgeLabel'),
  qualityMenu: document.getElementById('qualityMenu'),
  qualityOptionsList: document.getElementById('qualityOptionsList'),
  btnSpeed: document.getElementById('btnSpeed'),
  speedLabel: document.getElementById('speedLabel'),
  speedMenu: document.getElementById('speedMenu'),
  btnZoom: document.getElementById('btnZoom'),
  zoomLabel: document.getElementById('zoomLabel'),
  zoomMenu: document.getElementById('zoomMenu'),
  zoomBadgeOverlay: document.getElementById('zoomBadgeOverlay'),
  playerContextMenu: document.getElementById('playerContextMenu'),
  ctxPlayPause: document.getElementById('ctxPlayPause'),
  ctxCopyLink: document.getElementById('ctxCopyLink'),
  btnPlayerDownload: document.getElementById('btnPlayerDownload'),
  btnPiP: document.getElementById('btnPiP'),
  btnFullscreen: document.getElementById('btnFullscreen'),
  toast: document.getElementById('toast')
};

// ----------------- App Lifecycle -----------------
document.addEventListener('DOMContentLoaded', () => {
  initWallpaperLoop();
  initEventListeners();
  updateWatchlistBadge();
  renderContinueWatching();
  loadHomepage();
  handleInitialDeepLink();
});

function handleInitialDeepLink() {
  const params = new URLSearchParams(window.location.search);
  const watchId = params.get('watch');
  const detailId = params.get('id');
  const sParam = parseInt(params.get('s') || '0', 10);
  const eParam = parseInt(params.get('e') || '0', 10);

  if (watchId) {
    if (sParam > 0) state.selectedSeason = sParam;
    if (eParam > 0) state.selectedEpisode = eParam;
    openDetails(watchId, true);
  } else if (detailId) {
    openDetails(detailId, false);
  }
}

// ----------------- Wallpaper Page-Refresh Loader -----------------
function initWallpaperLoop() {
  // Changes randomly ONLY when user refreshes / reloads the page (no interval timer)
  state.wallpaperIndex = Math.floor(Math.random() * WALLPAPERS.length);
  applyWallpaper(WALLPAPERS[state.wallpaperIndex]);
}

function applyWallpaper(url) {
  if (DOM.wallpaperLoopBg) {
    DOM.wallpaperLoopBg.style.backgroundImage = `url('${url}')`;
  }
  if (DOM.wallpaperBottomBg) {
    DOM.wallpaperBottomBg.style.backgroundImage = `url('${url}')`;
  }
}

// ----------------- Event Listeners -----------------
function initEventListeners() {
  // Navigation tabs (if navbar elements exist)
  if (DOM.navLinks) {
    DOM.navLinks.forEach(link => {
      link.addEventListener('click', (e) => {
        const tab = link.getAttribute('data-tab');
        handleNavigation(tab, true);
      });
    });
  }

  // Hero Navigation buttons (Home, Movies, TV Series, Watchlist)
  if (DOM.heroNavButtons) {
    DOM.heroNavButtons.forEach(btn => {
      btn.addEventListener('click', () => {
        const tab = btn.getAttribute('data-tab');
        handleNavigation(tab, true);
      });
    });
  }

  if (DOM.brandLogo) {
    DOM.brandLogo.addEventListener('click', (e) => {
      e.preventDefault();
      handleNavigation('home', false);
      window.scrollTo({ top: 0, behavior: 'smooth' });
    });
  }

  if (DOM.btnQuickSearch) {
    DOM.btnQuickSearch.addEventListener('click', () => {
      if (DOM.searchInput) {
        DOM.searchInput.focus();
        DOM.searchInput.scrollIntoView({ behavior: 'smooth', block: 'center' });
      }
    });
  }

  // Category filter pills in Catalog section
  document.querySelectorAll('#catalogSection .pill-btn').forEach(btn => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      const filter = btn.getAttribute('data-filter');
      state.activeFilter = filter;
      if (filter === 'all') {
        loadTab('all', true);
      } else if (filter === 'movie') {
        loadTab('movies', true);
      } else if (filter === 'series') {
        loadTab('series', true);
      } else if (filter === 'anime') {
        loadTab('anime', true);
      } else if (filter === 'telugu') {
        filterAndRenderCatalog();
        scrollToCatalog();
      } else if (filter === 'watchlist') {
        handleNavigation('watchlist', true);
      }
    });
  });

  // Search input & autocomplete (always searches all engines)
  if (DOM.searchInput) {
    DOM.searchInput.addEventListener('focus', () => {
      if (!DOM.searchInput.value.trim()) renderSearchHistoryDropdown();
    });
    DOM.searchInput.addEventListener('input', handleSearchInput);
    DOM.searchInput.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') {
        const q = DOM.searchInput.value.trim();
        if (q) {
          if (DOM.suggestionsDropdown) DOM.suggestionsDropdown.style.display = 'none';
          executeSearch(q, 'all');
        }
      }
    });
  }

  if (DOM.searchSubmitBtn) {
    DOM.searchSubmitBtn.addEventListener('click', () => {
      const q = DOM.searchInput.value.trim();
      if (q) {
        if (DOM.suggestionsDropdown) DOM.suggestionsDropdown.style.display = 'none';
        executeSearch(q, 'all');
      }
    });
  }

  if (DOM.searchClear) {
    DOM.searchClear.addEventListener('click', () => {
      DOM.searchInput.value = '';
      DOM.searchClear.style.display = 'none';
      if (DOM.suggestionsDropdown) DOM.suggestionsDropdown.style.display = 'none';
      if (state.activeTab === 'search') {
        handleNavigation('home', false);
      }
    });
  }

  // Quick genre tags (Telugu Dubbed, Marvel, Anime, Action, Trending Shows)
  if (DOM.quickGenreTags) {
    DOM.quickGenreTags.querySelectorAll('.genre-tag').forEach(tag => {
      tag.addEventListener('click', () => {
        DOM.quickGenreTags.querySelectorAll('.genre-tag').forEach(t => t.classList.remove('active'));
        tag.classList.add('active');
        const query = tag.getAttribute('data-query');
        if (query === 'telugu') {
          state.activeFilter = 'telugu';
          document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.toggle('active', b.getAttribute('data-filter') === 'telugu'));
          filterAndRenderCatalog();
          scrollToCatalog();
        } else if (query === 'marvel') {
          if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-mask"></i> Marvel Cinematic Universe (Latest to Iron Man)';
          loadTab('marvel', true);
        } else if (query === 'anime') {
          if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-dragon"></i> Anime Series & Movies';
          loadTab('anime', true);
        } else {
          DOM.searchInput.value = query;
          if (DOM.searchClear) DOM.searchClear.style.display = 'block';
          executeSearch(query, 'all');
        }
      });
    });
  }

  // Outside click listeners
  document.addEventListener('click', (e) => {
    if (!e.target.closest('.center-search-wrapper')) {
      DOM.suggestionsDropdown.style.display = 'none';
    }
    if (!e.target.closest('.dropdown-wrapper') && !e.target.closest('.audio-subtitles-drawer') && !e.target.closest('.hotstar-audio-btn')) {
      closeAllDropdowns();
    }
  });

  DOM.backToHomeBtn.addEventListener('click', () => handleNavigation('home', false));
  DOM.clearHistoryBtn.addEventListener('click', clearHistory);
  DOM.clearWatchlistBtn.addEventListener('click', clearWatchlist);

  // Details Modal actions
  DOM.modalCloseBtn.addEventListener('click', closeDetails);
  DOM.modalBackdrop.addEventListener('click', closeDetails);
  DOM.modalPlayBtn.addEventListener('click', () => {
    if (state.currentDetails) {
      startPlayback(state.currentDetails, state.activeDub, state.selectedSeason, state.selectedEpisode);
    }
  });
  DOM.modalDownloadBtn.addEventListener('click', () => {
    if (state.currentDetails) openDownloadModal(state.currentDetails, state.activeDub);
  });
  DOM.modalWatchlistBtn.addEventListener('click', () => {
    if (state.currentDetails) toggleWatchlist(state.currentDetails);
  });
  if (DOM.seasonSelect) {
    DOM.seasonSelect.addEventListener('change', (e) => {
      state.selectedSeason = parseInt(e.target.value);
      renderEpisodesForSeason(state.selectedSeason);
      previewStreamsAndSubtitles(
        state.activeDub ? state.activeDub.id : state.currentDetails.id,
        state.selectedSeason,
        state.selectedEpisode
      );
    });
  }

  // Download Dialog Actions
  DOM.downloadModalCloseBtn.addEventListener('click', closeDownloadModal);
  DOM.downloadModalBackdrop.addEventListener('click', closeDownloadModal);
  DOM.btnCancelDownload.addEventListener('click', closeDownloadModal);
  DOM.btnConfirmDownload.addEventListener('click', executeDownload);

  if (DOM.modalShareBtn) {
    DOM.modalShareBtn.addEventListener('click', () => shareCurrentMedia(false));
  }
  if (DOM.btnPlayerShare) {
    DOM.btnPlayerShare.addEventListener('click', (e) => {
      e.stopPropagation();
      shareCurrentMedia(true);
    });
  }

  // Player Controls
  DOM.playerCloseBtn.addEventListener('click', closePlayer);
  DOM.btnPlayPause.addEventListener('click', (e) => { e.stopPropagation(); togglePlayPause(); });
  DOM.playerBigPlayBtn.addEventListener('click', (e) => { e.stopPropagation(); togglePlayPause(); });
  DOM.btnRewind.addEventListener('click', (e) => { e.stopPropagation(); seekRelative(-10); showSeekFeedback('left', 10); });
  DOM.btnForward.addEventListener('click', (e) => { e.stopPropagation(); seekRelative(10); showSeekFeedback('right', 10); });

  // Clean Mobile & Desktop Gesture Layer (Single-tap = Play/Pause, Double-tap Left/Right = -10s/+10s)
  if (DOM.playerGestureLayer) {
    DOM.playerGestureLayer.addEventListener('touchend', handlePlayerGesture, { passive: false });
    DOM.playerGestureLayer.addEventListener('click', handlePlayerGesture);
  }
  DOM.btnVolume.addEventListener('click', toggleMute);
  DOM.volumeSlider.addEventListener('input', (e) => {
    DOM.videoElement.volume = parseFloat(e.target.value);
    DOM.videoElement.muted = (DOM.videoElement.volume === 0);
    updateVolumeIcon();
  });

  if (DOM.playerControlsBar) {
    DOM.playerControlsBar.addEventListener('click', (e) => e.stopPropagation());
  }
  if (DOM.playerTopBar) {
    DOM.playerTopBar.addEventListener('click', (e) => e.stopPropagation());
  }

  // Progress Seekbar (Click + Mouse/Touch Drag Scrubbing)
  DOM.progressContainer.addEventListener('mousedown', startProgressScrub);
  DOM.progressContainer.addEventListener('touchstart', startProgressScrub, { passive: false });
  document.addEventListener('mousemove', moveProgressScrub);
  document.addEventListener('touchmove', moveProgressScrub, { passive: false });
  document.addEventListener('mouseup', endProgressScrub);
  document.addEventListener('touchend', endProgressScrub);
  DOM.progressContainer.addEventListener('mousemove', handleProgressHover);
  DOM.progressContainer.addEventListener('mouseleave', () => {
    if (!state.isScrubbing) DOM.progressHoverTime.style.display = 'none';
  });

  // Audio & Subtitles Drawer
  DOM.btnAudioSubtitles.addEventListener('click', (e) => {
    e.stopPropagation();
    toggleAudioSubDrawer();
  });
  DOM.drawerCloseBtn.addEventListener('click', closeAudioSubDrawer);

  // Quality & Speed Dropdowns
  DOM.btnQuality.addEventListener('click', (e) => {
    e.stopPropagation();
    toggleDropdown(DOM.qualityMenu);
  });
  DOM.btnSpeed.addEventListener('click', (e) => {
    e.stopPropagation();
    toggleDropdown(DOM.speedMenu);
  });

  DOM.speedMenu.querySelectorAll('.dropdown-item').forEach(item => {
    item.addEventListener('click', () => {
      const speed = parseFloat(item.getAttribute('data-speed'));
      DOM.videoElement.playbackRate = speed;
      DOM.speedLabel.textContent = speed === 1.0 ? '1x' : `${speed}x`;
      DOM.speedMenu.querySelectorAll('.dropdown-item').forEach(i => i.classList.remove('active'));
      item.classList.add('active');
      DOM.speedMenu.classList.remove('active');
      showToast(`Playback speed: ${speed}x`);
    });
  });

  // Video Zoom Menu (Settings Button)
  if (DOM.btnZoom && DOM.zoomMenu) {
    DOM.btnZoom.addEventListener('click', (e) => {
      e.stopPropagation();
      toggleDropdown(DOM.zoomMenu);
    });
    DOM.zoomMenu.querySelectorAll('.dropdown-item').forEach(item => {
      item.addEventListener('click', () => {
        const z = item.getAttribute('data-zoom');
        applyVideoZoom(z === 'fit' || z === 'fill' ? z : parseFloat(z));
        DOM.zoomMenu.classList.remove('active');
      });
    });
  }

  // Mobile 2-Finger Pinch-to-Zoom on Gesture Layer
  if (DOM.playerGestureLayer) {
    let pinchStartDist = 0;
    let pinchStartScale = 1.0;
    DOM.playerGestureLayer.addEventListener('touchstart', (e) => {
      if (e.touches && e.touches.length === 2) {
        e.preventDefault();
        state.isPinching = true;
        const dx = e.touches[0].clientX - e.touches[1].clientX;
        const dy = e.touches[0].clientY - e.touches[1].clientY;
        pinchStartDist = Math.hypot(dx, dy) || 1;
        pinchStartScale = typeof state.videoZoom === 'number' ? state.videoZoom : (state.videoZoom === 'fill' ? 1.2 : 1.0);
      }
    }, { passive: false });
    DOM.playerGestureLayer.addEventListener('touchmove', (e) => {
      if (state.isPinching && e.touches && e.touches.length === 2) {
        e.preventDefault();
        const dx = e.touches[0].clientX - e.touches[1].clientX;
        const dy = e.touches[0].clientY - e.touches[1].clientY;
        const dist = Math.hypot(dx, dy) || pinchStartDist;
        const nextScale = Math.max(1.0, Math.min(3.0, +(pinchStartScale * (dist / pinchStartDist)).toFixed(2)));
        applyVideoZoom(nextScale);
      }
    }, { passive: false });
    DOM.playerGestureLayer.addEventListener('touchend', (e) => {
      if (state.isPinching && (!e.touches || e.touches.length < 2)) {
        setTimeout(() => { state.isPinching = false; }, 120);
      }
    });
  }

  // Laptop Right-Click Context Menu on Video Player
  if (DOM.playerContainer && DOM.playerContextMenu) {
    DOM.playerContainer.addEventListener('contextmenu', (e) => {
      if (DOM.embedPlayerFrame && DOM.embedPlayerFrame.style.display === 'block') return;
      e.preventDefault();
      const menu = DOM.playerContextMenu;
      menu.classList.add('active');
      const maxX = window.innerWidth - menu.offsetWidth - 12;
      const maxY = window.innerHeight - menu.offsetHeight - 12;
      menu.style.left = `${Math.max(8, Math.min(e.clientX, maxX))}px`;
      menu.style.top = `${Math.max(8, Math.min(e.clientY, maxY))}px`;
    });
    DOM.playerContextMenu.querySelectorAll('.context-menu-item[data-zoom]').forEach(btn => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const z = btn.getAttribute('data-zoom');
        applyVideoZoom(z === 'fit' || z === 'fill' ? z : parseFloat(z));
        DOM.playerContextMenu.classList.remove('active');
      });
    });
    if (DOM.ctxPlayPause) {
      DOM.ctxPlayPause.addEventListener('click', (e) => {
        e.stopPropagation();
        togglePlayPause();
        DOM.playerContextMenu.classList.remove('active');
      });
    }
    if (DOM.ctxCopyLink) {
      DOM.ctxCopyLink.addEventListener('click', (e) => {
        e.stopPropagation();
        shareCurrentMedia(true);
        DOM.playerContextMenu.classList.remove('active');
      });
    }
    document.addEventListener('click', () => {
      if (DOM.playerContextMenu) DOM.playerContextMenu.classList.remove('active');
    });
  }

  // In-Player Download Button
  DOM.btnPlayerDownload.addEventListener('click', () => {
    if (state.currentDetails) openDownloadModal(state.currentDetails, state.activeDub);
  });

  DOM.btnPiP.addEventListener('click', togglePictureInPicture);
  DOM.btnFullscreen.addEventListener('click', toggleFullscreen);
  if (DOM.btnNextEpisode) {
    DOM.btnNextEpisode.addEventListener('click', playNextEpisode);
  }

  // Video Events (debounced spinner + runtime black-screen H.264 auto-fallback)
  DOM.videoElement.addEventListener('timeupdate', () => {
    updateVideoProgress();
    state.lastProgressWallTime = Date.now();
    if (DOM.videoElement.currentTime > 45) {
      state.streamRecoveryAttempts = 0;
    }
  });
  DOM.videoElement.addEventListener('play', () => {
    state.isPlaying = true;
    state.lastProgressWallTime = Date.now();
    DOM.btnPlayPause.innerHTML = '<i class="fa-solid fa-pause"></i>';
    DOM.playerBigPlayBtn.classList.remove('visible');
  });
  DOM.videoElement.addEventListener('pause', () => {
    state.isPlaying = false;
    clearTimeout(state.spinnerDelayTimer);
    DOM.playerSpinner.classList.remove('visible');
    DOM.btnPlayPause.innerHTML = '<i class="fa-solid fa-play"></i>';
    DOM.playerBigPlayBtn.classList.add('visible');
  });
  DOM.videoElement.addEventListener('waiting', () => {
    clearTimeout(state.spinnerDelayTimer);
    state.spinnerDelayTimer = setTimeout(() => {
      if (!DOM.videoElement.paused && DOM.videoElement.readyState < 3) {
        DOM.playerSpinner.classList.add('visible');
      }
    }, 450);
  });
  DOM.videoElement.addEventListener('stalled', () => {
    clearTimeout(state.spinnerDelayTimer);
    state.spinnerDelayTimer = setTimeout(() => {
      if (!DOM.videoElement.paused && DOM.videoElement.readyState < 3) {
        DOM.playerSpinner.classList.add('visible');
      }
    }, 450);
  });
  DOM.videoElement.addEventListener('canplay', () => {
    clearTimeout(state.spinnerDelayTimer);
    DOM.playerSpinner.classList.remove('visible');
    state.lastProgressWallTime = Date.now();
  });
  DOM.videoElement.addEventListener('loadeddata', () => {
    clearTimeout(state.spinnerDelayTimer);
    DOM.playerSpinner.classList.remove('visible');
    state.lastProgressWallTime = Date.now();
    scheduleVideoTrackCheck();
  });
  DOM.videoElement.addEventListener('playing', () => {
    clearTimeout(state.spinnerDelayTimer);
    DOM.playerSpinner.classList.remove('visible');
    state.lastProgressWallTime = Date.now();
    scheduleVideoTrackCheck();
  });
  DOM.videoElement.addEventListener('error', () => {
    DOM.playerSpinner.classList.remove('visible');
    if (DOM.playerModal.classList.contains('active') && DOM.videoElement.getAttribute('src')) {
      recoverStalledPlayback('Stream connection dropped. Reconnecting...');
    }
  });
  DOM.videoElement.addEventListener('ended', handleVideoEnded);

  DOM.playerContainer.addEventListener('mousemove', resetControlsTimer);
  DOM.playerContainer.addEventListener('click', resetControlsTimer);

  // Sync fullscreen button icon when Esc or system exits fullscreen
  document.addEventListener('fullscreenchange', syncFullscreenIcon);
  document.addEventListener('webkitfullscreenchange', syncFullscreenIcon);

  // Mobile / Browser hardware back button handling
  window.addEventListener('popstate', handlePopState);

  // Dismiss mobile long-press delete state when tapping elsewhere
  document.addEventListener('click', (e) => {
    if (!e.target.closest('#continueWatchingGrid .media-card')) {
      document.querySelectorAll('#continueWatchingGrid .media-card.show-remove').forEach(c => {
        c.classList.remove('show-remove');
      });
    }
  });

  document.addEventListener('keydown', handleKeyboardShortcuts);
}

function handlePopState() {
  if (DOM.downloadModal && DOM.downloadModal.classList.contains('active')) {
    closeDownloadModal();
    return;
  }
  if (DOM.playerModal && DOM.playerModal.classList.contains('active')) {
    closePlayer(true);
    return;
  }
  if (DOM.detailsModal && DOM.detailsModal.classList.contains('active')) {
    closeDetails(true);
  }
}

// ----------------- Navigation & Scroll -----------------
function handleNavigation(tab, shouldScrollToCatalog = false) {
  state.activeTab = tab;
  
  if (DOM.navLinks) {
    DOM.navLinks.forEach(l => l.classList.toggle('active', l.getAttribute('data-tab') === tab));
  }
  if (DOM.heroNavButtons) {
    DOM.heroNavButtons.forEach(b => b.classList.toggle('active', b.getAttribute('data-tab') === tab));
  }

  DOM.homeView.style.display = 'none';
  DOM.searchResultsView.style.display = 'none';
  DOM.watchlistView.style.display = 'none';

  if (tab === 'home') {
    state.activeFilter = 'all';
    if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-fire"></i> Trending & Popular Titles';
    document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.toggle('active', b.getAttribute('data-filter') === 'all'));
    loadTab('all', shouldScrollToCatalog);
  } else if (tab === 'movies') {
    state.activeFilter = 'movie';
    if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-film"></i> Movies (Feature Films)';
    document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.toggle('active', b.getAttribute('data-filter') === 'movie'));
    loadTab('movies', shouldScrollToCatalog);
  } else if (tab === 'series') {
    state.activeFilter = 'series';
    if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-tv"></i> TV & Web Series';
    document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.toggle('active', b.getAttribute('data-filter') === 'series'));
    loadTab('series', shouldScrollToCatalog);
  } else if (tab === 'anime') {
    state.activeFilter = 'anime';
    if (DOM.catalogHeaderTitle) DOM.catalogHeaderTitle.innerHTML = '<i class="fa-solid fa-dragon"></i> Anime Series & Movies';
    document.querySelectorAll('#catalogSection .pill-btn').forEach(b => b.classList.toggle('active', b.getAttribute('data-filter') === 'anime'));
    loadTab('anime', shouldScrollToCatalog);
  } else if (tab === 'watchlist') {
    DOM.watchlistView.style.display = 'block';
    renderWatchlistView();
    DOM.watchlistView.scrollIntoView({ behavior: 'smooth' });
  } else if (tab === 'search') {
    DOM.searchResultsView.style.display = 'block';
    DOM.searchResultsView.scrollIntoView({ behavior: 'smooth' });
  }
}

function scrollToCatalog() {
  if (DOM.catalogSection) {
    DOM.catalogSection.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }
}

// ----------------- Data Fetching -----------------
async function loadHomepage() {
  await loadTab('all', false);
}

async function loadTab(tabId = 'all', shouldScroll = false) {
  DOM.homeView.style.display = 'block';
  DOM.searchResultsView.style.display = 'none';
  DOM.watchlistView.style.display = 'none';

  if (state.tabCache[tabId] && state.tabCache[tabId].length > 0) {
    state.catalogItems = state.tabCache[tabId];
    state.isLoadingCatalog = false;
    filterAndRenderCatalog();
    if (shouldScroll) scrollToCatalog();
    return;
  }

  state.isLoadingCatalog = true;
  DOM.trendingGrid.innerHTML = `
    <div class="loading-spinner">
      <div class="spinner"></div>
      <p>Loading titles from Room 206...</p>
    </div>
  `;

  try {
    const endpoint = (tabId === 'marvel') ? '/api/marvel' : `/api/homepage?tab=${tabId}&page=1`;
    const res = await fetch(endpoint);
    const data = await res.json();
    if (data.success && data.items && data.items.length > 0) {
      state.tabCache[tabId] = data.items;
      state.catalogItems = data.items;
      state.isLoadingCatalog = false;
      filterAndRenderCatalog();
    } else {
      state.isLoadingCatalog = false;
      DOM.trendingGrid.innerHTML = `<div class="empty-state"><h3>No titles found</h3></div>`;
    }
  } catch (err) {
    console.error('Failed to load tab:', tabId, err);
    state.isLoadingCatalog = false;
    DOM.trendingGrid.innerHTML = `<div class="empty-state"><h3>Failed to load content</h3><p>${escapeHtml(err.message)}</p></div>`;
  } finally {
    if (shouldScroll) scrollToCatalog();
  }
}

function filterAndRenderCatalog() {
  if (state.isLoadingCatalog) return;
  let filtered = state.catalogItems || [];
  if (state.activeFilter === 'movie') {
    filtered = filtered.filter(i => !i.is_series);
  } else if (state.activeFilter === 'series') {
    filtered = filtered.filter(i => i.is_series);
  } else if (state.activeFilter === 'anime') {
    // anime tab items
  } else if (state.activeFilter === 'telugu') {
    filtered = filtered.filter(i => 
      (i.raw_title && i.raw_title.toLowerCase().includes('telugu')) ||
      (i.title && i.title.toLowerCase().includes('telugu')) ||
      (i.language_tag && i.language_tag.toLowerCase().includes('telugu'))
    );
    if (filtered.length === 0) {
      executeSearch("Telugu", "all");
      return;
    }
  }
  renderGrid(DOM.trendingGrid, filtered);
}

function renderGrid(container, items) {
  if (!items || items.length === 0) {
    container.innerHTML = `<div class="empty-state"><h3>No items found</h3></div>`;
    return;
  }

  items.forEach(item => {
    if (item.servers && item.servers.length > 0) {
      state.itemServersMap[item.id] = item.servers;
    }
  });

  container.innerHTML = items.map(item => `
    <div class="media-card" data-id="${item.id}">
      <div class="poster-wrapper">
        <img class="poster-img" src="${item.poster_url || '/static/placeholder.jpg'}" alt="${escapeHtml(item.title)}" loading="lazy" onerror="this.src='https://placehold.co/300x450/151a27/9da8b6?text=No+Poster'">
        <span class="card-type-badge">${item.is_series ? 'SERIES' : 'MOVIE'}</span>
        ${item.rating ? `<span class="card-rating"><i class="fa-solid fa-star"></i> ${item.rating}</span>` : ''}
        <div class="card-play-overlay">
          <div class="card-play-btn"><i class="fa-solid fa-play"></i></div>
        </div>
      </div>
      <div class="card-info">
        <h4 class="card-title" title="${escapeHtml(item.title)}">${escapeHtml(item.title)}</h4>
        <div class="card-meta">
          <span>${item.year || ''}</span>
          <span>${item.duration || ''}</span>
        </div>
      </div>
    </div>
  `).join('');

  container.querySelectorAll('.media-card').forEach(card => {
    card.addEventListener('click', () => {
      const id = card.getAttribute('data-id');
      openDetails(id);
    });
  });
}

// ----------------- Multi-Engine Search & Rich Poster Autocomplete -----------------
function handleSearchInput() {
  const query = DOM.searchInput.value.trim();
  DOM.searchClear.style.display = query ? 'block' : 'none';

  clearTimeout(state.searchTimeout);
  if (!query) {
    renderSearchHistoryDropdown();
    return;
  }
  if (query.length < 2) {
    DOM.suggestionsDropdown.style.display = 'none';
    return;
  }

  state.searchTimeout = setTimeout(async () => {
    try {
      const res = await fetch(`/api/suggest?q=${encodeURIComponent(query)}&provider=all`);
      const data = await res.json();
      if (data.success && data.suggestions.length > 0) {
        renderRichSuggestions(data.suggestions);
      } else {
        DOM.suggestionsDropdown.style.display = 'none';
      }
    } catch (err) {
      console.warn('Suggest error:', err);
    }
  }, 220);
}

function saveSearchHistory(query) {
  const clean = (query || '').trim();
  if (!clean) return;
  state.searchHistory = [clean, ...(state.searchHistory || []).filter(q => q.toLowerCase() !== clean.toLowerCase())].slice(0, 7);
  localStorage.setItem('room206_search_history', JSON.stringify(state.searchHistory));
}

function renderSearchHistoryDropdown() {
  if (!DOM.suggestionsDropdown) return;
  const hist = (state.searchHistory || []).slice(0, 7);
  if (hist.length === 0) {
    DOM.suggestionsDropdown.style.display = 'none';
    return;
  }
  DOM.suggestionsDropdown.innerHTML = `
    <div style="padding:8px 14px;font-size:0.75rem;color:#8fa0b5;border-bottom:1px solid rgba(255,255,255,0.08);display:flex;justify-content:space-between;align-items:center;">
      <span><i class="fa-solid fa-clock-rotate-left"></i> Recent Searches</span>
    </div>
  ` + hist.map(q => `
    <div class="suggestion-card search-history-item" data-query="${escapeHtml(q)}" style="padding:10px 14px;display:flex;align-items:center;justify-content:space-between;gap:10px;">
      <div style="display:flex;align-items:center;gap:10px;min-width:0;flex:1;">
        <i class="fa-solid fa-magnifying-glass" style="color:#8fa0b5;font-size:0.85rem;"></i>
        <span class="suggest-title" style="font-size:0.9rem;">${escapeHtml(q)}</span>
      </div>
      <button class="search-hist-del" data-del="${escapeHtml(q)}" title="Remove" style="background:none;border:none;color:#8fa0b5;cursor:pointer;padding:4px 6px;font-size:0.85rem;"><i class="fa-solid fa-xmark"></i></button>
    </div>
  `).join('');

  DOM.suggestionsDropdown.querySelectorAll('.search-history-item').forEach(row => {
    row.addEventListener('click', (e) => {
      if (e.target.closest('.search-hist-del')) return;
      const q = row.getAttribute('data-query');
      DOM.suggestionsDropdown.style.display = 'none';
      executeSearch(q, 'all');
    });
  });

  DOM.suggestionsDropdown.querySelectorAll('.search-hist-del').forEach(btn => {
    btn.addEventListener('click', (e) => {
      e.stopPropagation();
      const targetQ = btn.getAttribute('data-del');
      state.searchHistory = (state.searchHistory || []).filter(q => q !== targetQ);
      localStorage.setItem('room206_search_history', JSON.stringify(state.searchHistory));
      renderSearchHistoryDropdown();
    });
  });

  DOM.suggestionsDropdown.style.display = 'block';
}

function renderRichSuggestions(suggestions) {
  suggestions.forEach(s => {
    if (s.servers && s.servers.length > 0) {
      state.itemServersMap[s.id] = s.servers;
    }
  });
  DOM.suggestionsDropdown.innerHTML = suggestions.map(s => `
    <div class="suggestion-card" data-id="${s.id}">
      <img class="suggest-thumb" src="${s.poster_url || '/static/placeholder.jpg'}" alt="${escapeHtml(s.title)}" onerror="this.src='https://placehold.co/100x150/151a27/9da8b6?text=Thumb'">
      <div class="suggest-info">
        <div class="suggest-title">${escapeHtml(s.title)}</div>
        <div class="suggest-meta">
          <span>${s.is_series ? 'TV Series' : 'Movie'}</span>
          ${s.year ? `<span>• ${s.year}</span>` : ''}
          ${s.rating ? `<span>• <i class="fa-solid fa-star" style="color:#f5c518;font-size:0.7rem;"></i> ${s.rating}</span>` : ''}
        </div>
      </div>
    </div>
  `).join('');

  DOM.suggestionsDropdown.querySelectorAll('.suggestion-card').forEach(item => {
    item.addEventListener('click', () => {
      const id = item.getAttribute('data-id');
      DOM.suggestionsDropdown.style.display = 'none';
      openDetails(id);
    });
  });

  DOM.suggestionsDropdown.style.display = 'block';
}

async function executeSearch(query, provider = 'all') {
  if (!query) return;
  saveSearchHistory(query);
  if (DOM.searchInput) {
    DOM.searchInput.value = '';
    if (DOM.searchClear) DOM.searchClear.style.display = 'none';
    if (DOM.suggestionsDropdown) DOM.suggestionsDropdown.style.display = 'none';
  }
  handleNavigation('search', false);
  DOM.searchHeaderTitle.innerHTML = `<i class="fa-solid fa-magnifying-glass"></i> Search: "${escapeHtml(query)}"`;
  DOM.searchGrid.innerHTML = `<div class="loading-spinner"><div class="spinner"></div><p>Searching across all engines...</p></div>`;
  DOM.searchResultsView.scrollIntoView({ behavior: 'smooth', block: 'start' });

  try {
    const res = await fetch(`/api/search?q=${encodeURIComponent(query)}&provider=${encodeURIComponent(provider)}`);
    const data = await res.json();
    if (data.success && data.items.length > 0) {
      renderGrid(DOM.searchGrid, data.items);
    } else {
      DOM.searchGrid.innerHTML = `
        <div class="empty-state">
          <i class="fa-solid fa-film empty-icon"></i>
          <h3>No results found for "${escapeHtml(query)}"</h3>
          <p>Try selecting "All Engines" or checking spelling.</p>
        </div>
      `;
    }
  } catch (err) {
    DOM.searchGrid.innerHTML = `<div class="empty-state"><h3>Search failed: ${escapeHtml(err.message)}</h3></div>`;
  }
}

// ----------------- Disney+ / Hotstar Details Modal -----------------
async function openDetails(subjectId, autoPlay = false, targetDubId = null, keepServers = false) {
  if (!keepServers) {
    state.currentMergedServers = [];
  }
  if (!autoPlay) {
    const shareQuery = `?id=${encodeURIComponent(subjectId)}`;
    if (!history.state || history.state.view !== 'details') {
      history.pushState({ view: 'details', id: subjectId }, '', shareQuery);
    } else {
      history.replaceState({ view: 'details', id: subjectId }, '', shareQuery);
    }
  }
  DOM.detailsModal.classList.add('active');
  DOM.modalTitle.textContent = "Loading...";
  DOM.modalDescription.textContent = "";
  DOM.modalAudioChipsGrid.innerHTML = `<div style="color: #8fa0b5; font-size: 0.88rem;"><i class="fa-solid fa-spinner fa-spin"></i> Loading available audio languages...</div>`;
  DOM.streamQualitiesList.innerHTML = `<div class="loading-stream-info"><i class="fa-solid fa-spinner fa-spin"></i> Checking available stream qualities...</div>`;
  DOM.modalSubtitlesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.85rem;">Checking subtitles...</span>`;

  try {
    const res = await fetch(`/api/details?id=${encodeURIComponent(subjectId)}`);
    const data = await res.json();
    if (!data.success) throw new Error(data.error || 'Failed to fetch details');

    const details = data.details;
    state.currentDetails = details;
    state.selectedSeason = 1;
    state.selectedEpisode = 1;

    DOM.modalTitle.textContent = details.title;
    DOM.modalType.textContent = details.is_series ? 'TV SERIES' : 'MOVIE';
    if (DOM.modalProvider) DOM.modalProvider.textContent = details.provider || 'ROOM 206';
    DOM.modalRating.innerHTML = `<i class="fa-solid fa-star"></i> ${details.rating || '8.5'}`;
    DOM.modalYear.textContent = details.year || '';
    DOM.modalDuration.textContent = details.duration || '';
    DOM.modalGenres.textContent = (details.genres && details.genres.length) ? details.genres.join(', ') : 'Cinema';
    DOM.modalDescription.textContent = details.description || 'No overview available.';

    if (details.director) {
      DOM.modalDirectorRow.style.display = 'flex';
      DOM.modalDirector.textContent = details.director;
    } else {
      DOM.modalDirectorRow.style.display = 'none';
    }

    if (details.stars) {
      DOM.modalStarsRow.style.display = 'flex';
      DOM.modalStars.textContent = details.stars;
    } else {
      DOM.modalStarsRow.style.display = 'none';
    }

    if (details.poster_url) {
      DOM.modalPoster.src = details.poster_url;
      DOM.modalHeroBg.style.backgroundImage = `url('${details.poster_url}')`;
    }

    const isSaved = state.watchlist.some(w => w.id === details.id);
    DOM.modalWatchlistBtn.innerHTML = isSaved
      ? '<i class="fa-solid fa-bookmark"></i> In Watchlist'
      : '<i class="fa-regular fa-bookmark"></i> Add to Watchlist';

    // Multi-Server Selector (Preserve merged servers across sites + internal episode/movie servers)
    const mergedServers = state.itemServersMap[subjectId] || state.currentMergedServers || [];
    const internalServers = details.servers || [];
    const combinedServers = [];
    const seenSrvIds = new Set();
    [...mergedServers, ...internalServers].forEach((srv) => {
      if (srv && srv.id && !seenSrvIds.has(srv.id)) {
        seenSrvIds.add(srv.id);
        combinedServers.push({
          ...srv,
          server_label: `Server ${combinedServers.length + 1}`
        });
      }
    });
    state.currentMergedServers = combinedServers;
    renderModalServers(combinedServers, subjectId);

    // TV / Anime Series Season & Episode Selector
    if (DOM.modalSeriesSection) {
      if (details.is_series && details.seasons && details.seasons.length > 0) {
        DOM.modalSeriesSection.style.display = 'block';
        DOM.seasonSelect.innerHTML = details.seasons.map(s => `
          <option value="${s.season}">Season ${s.season}</option>
        `).join('');
        state.selectedSeason = details.seasons[0].season;
        renderEpisodesForSeason(state.selectedSeason);
      } else {
        DOM.modalSeriesSection.style.display = 'none';
      }
    }

    // Audio Dubs (Prioritize Telugu! Also expose Telugu from merged AnimeWorld server if primary lacks it)
    const dubs = (details.dubs && details.dubs.length > 0)
      ? [...details.dubs]
      : [{ id: details.id, title: details.title, language: 'Original Audio', is_current: true }];

    const hasTeluguDub = dubs.some(d => (d.language || '').toLowerCase().includes('telugu'));
    if (!hasTeluguDub && combinedServers.length > 0) {
      const teluguSrv = combinedServers.find(s =>
        (s.language_tag || '').toLowerCase().includes('telugu') ||
        (s.provider || '').toLowerCase() === 'animeworld'
      );
      if (teluguSrv && String(teluguSrv.id) !== String(details.id)) {
        dubs.unshift({
          id: teluguSrv.id,
          title: teluguSrv.raw_title || details.title,
          language: `Telugu (${teluguSrv.provider || 'AnimeWorld'})`,
          is_current: false,
          is_server_switch: true
        });
      }
    }

    let activeDub = null;
    if (targetDubId) {
      activeDub = dubs.find(d => String(d.id) === String(targetDubId));
    }
    if (!activeDub) {
      // Prioritize Telugu first, then Hindi, then current/first
      activeDub = dubs.find(d => d.language.toLowerCase().includes('telugu'))
               || dubs.find(d => d.language.toLowerCase().includes('hindi'))
               || dubs.find(d => d.is_current)
               || dubs[0];
    }
    state.activeDub = activeDub;

    renderAudioLanguageChips(dubs, activeDub.id);
    updateModalPlayButton(activeDub.language);

    const sNum = details.is_series ? state.selectedSeason : 0;
    const epNum = details.is_series ? state.selectedEpisode : 0;

    // Preview stream qualities and subtitles
    await previewStreamsAndSubtitles(activeDub.id, sNum, epNum);

    if (autoPlay) {
      startPlayback(details, state.activeDub, sNum, epNum);
    }

  } catch (err) {
    console.error('Error opening details:', err);
    DOM.modalTitle.textContent = "Error Loading Details";
    DOM.modalDescription.textContent = err.message;
  }
}

function renderModalServers(servers, activeId) {
  if (!DOM.modalServerSection || !DOM.modalServersGrid) return;
  if (!servers || servers.length <= 1) {
    DOM.modalServerSection.style.display = 'none';
    state.activeServer = servers && servers[0] ? servers[0] : null;
    return;
  }

  DOM.modalServerSection.style.display = 'block';
  DOM.serversCount.textContent = `${servers.length} Servers`;
  if (!state.activeServer || !servers.some(s => String(s.id) === String(state.activeServer.id))) {
    state.activeServer = servers.find(s => String(s.id) === String(activeId)) || servers[0];
  }

  DOM.modalServersGrid.innerHTML = servers.map(srv => {
    const isActive = state.activeServer && String(srv.id) === String(state.activeServer.id);
    const namePart = srv.server_name || srv.provider || '';
    const langPart = (srv.language_tag && !namePart.toLowerCase().includes('telugu')) ? ` • ${srv.language_tag}` : '';
    const subTag = `${namePart}${langPart}`;
    return `
      <button class="lang-chip ${isActive ? 'active' : ''}" data-server-id="${escapeHtml(srv.id)}">
        <i class="fa-solid fa-server"></i>
        <span>${escapeHtml(srv.server_label)}</span>
        ${subTag ? `<small style="opacity:0.75;margin-left:4px;">(${escapeHtml(subTag)})</small>` : ''}
      </button>
    `;
  }).join('');

  DOM.modalServersGrid.querySelectorAll('.lang-chip').forEach(btn => {
    btn.addEventListener('click', async () => {
      const srvId = btn.getAttribute('data-server-id');
      const chosen = servers.find(s => String(s.id) === String(srvId));
      if (!chosen) return;
      state.activeServer = chosen;
      renderModalServers(servers, chosen.id);
      showToast(`Switched to ${chosen.server_label} (${chosen.server_name || chosen.provider})`);

      if (String(srvId).startsWith('embed::') || String(srvId).startsWith('direct::')) {
        await previewStreamsAndSubtitles(srvId, 0, 0);
        state.activeDub = { id: srvId, language: state.activeDub ? state.activeDub.language : 'Original Audio' };
      } else {
        state.itemServersMap[srvId] = servers;
        state.currentMergedServers = servers;
        openDetails(srvId, false, null, true);
      }
    });
  });
}

function renderAudioLanguageChips(dubs, activeDubId) {
  DOM.audioLanguagesCount.textContent = `${dubs.length} Language${dubs.length > 1 ? 's' : ''}`;

  DOM.modalAudioChipsGrid.innerHTML = dubs.map(dub => {
    const isActive = String(dub.id) === String(activeDubId);
    return `
      <button class="lang-chip ${isActive ? 'active' : ''}" data-dub-id="${dub.id}" data-dub-lang="${escapeHtml(dub.language)}">
        <i class="fa-solid fa-headphones"></i>
        <span>${escapeHtml(dub.language)}</span>
        ${isActive ? '<i class="fa-solid fa-check check-icon"></i>' : ''}
      </button>
    `;
  }).join('');

  DOM.modalAudioChipsGrid.querySelectorAll('.lang-chip').forEach(btn => {
    btn.addEventListener('click', () => {
      const dubId = btn.getAttribute('data-dub-id');
      const dub = (state.currentDetails.dubs || []).find(d => String(d.id) === String(dubId)) || {
        id: dubId,
        language: btn.getAttribute('data-dub-lang')
      };
      selectDub(dub);
    });
  });
}

function selectDub(dub) {
  state.activeDub = dub;
  if (dub.is_server_switch) {
    state.itemServersMap[dub.id] = state.currentMergedServers;
    showToast(`Switching to ${dub.language}...`);
    openDetails(dub.id, false, null, true);
    return;
  }

  renderAudioLanguageChips(state.currentDetails.dubs || [dub], dub.id);
  updateModalPlayButton(dub.language);
  showToast(`Selected audio: ${dub.language}`);

  previewStreamsAndSubtitles(
    dub.id,
    state.currentDetails.is_series ? state.selectedSeason : 0,
    state.currentDetails.is_series ? state.selectedEpisode : 0
  );
}

function updateModalPlayButton(language) {
  DOM.modalPlayBtn.innerHTML = `<i class="fa-solid fa-play"></i> Watch in ${escapeHtml(language || 'Telugu')}`;
}

function renderEpisodesForSeason(seasonNum) {
  if (!state.currentDetails) return;
  const seasonObj = state.currentDetails.seasons.find(s => s.season === seasonNum);
  if (!seasonObj) return;

  DOM.episodeGrid.innerHTML = seasonObj.episodes.map(ep => `
    <button class="ep-btn ${ep.episode === state.selectedEpisode ? 'active' : ''}" data-ep="${ep.episode}">
      <span class="ep-num">EP ${ep.episode}</span>
      <span class="ep-play-label"><i class="fa-solid fa-play"></i> Play</span>
    </button>
  `).join('');

  DOM.episodeGrid.querySelectorAll('.ep-btn').forEach(btn => {
    btn.addEventListener('click', () => {
      DOM.episodeGrid.querySelectorAll('.ep-btn').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      state.selectedEpisode = parseInt(btn.getAttribute('data-ep'));
      
      previewStreamsAndSubtitles(
        state.activeDub ? state.activeDub.id : state.currentDetails.id,
        state.selectedSeason,
        state.selectedEpisode
      );
      startPlayback(state.currentDetails, state.activeDub, state.selectedSeason, state.selectedEpisode);
    });
  });
}

async function previewStreamsAndSubtitles(subjectId, season = 0, episode = 0) {
  DOM.streamQualitiesList.innerHTML = `<div class="loading-stream-info"><i class="fa-solid fa-spinner fa-spin"></i> Checking stream qualities...</div>`;
  DOM.modalSubtitlesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.85rem;">Checking subtitles...</span>`;

  try {
    const res = await fetch(`/api/streams?id=${subjectId}&season=${season}&episode=${episode}`);
    const data = await res.json();
    if (data.success && data.streams.length > 0) {
      state.currentStreams = data.streams;
      DOM.qualitiesCount.textContent = `${data.streams.length} Available`;
      DOM.streamQualitiesList.innerHTML = data.streams.map(s => `
        <div class="quality-chip">
          <i class="fa-solid fa-circle-check" style="color: #46d369;"></i>
          <span class="res">${s.quality}</span>
          ${s.size_formatted ? `<span class="size">${s.size_formatted}</span>` : ''}
          <span class="badge" style="font-size: 0.65rem; color: #8fa0b5;">${(s.codec || 'H264').toUpperCase()}</span>
        </div>
      `).join('');

      const topStream = data.streams[0];
      if (topStream && topStream.resource_id) {
        fetchSubtitlesPreview(subjectId, topStream.resource_id);
      } else {
        DOM.modalSubtitlesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.85rem;">Subtitles ready during playback.</span>`;
        DOM.subtitlesCount.textContent = `0 Available`;
      }
    } else {
      DOM.qualitiesCount.textContent = `0 Available`;
      DOM.streamQualitiesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.9rem;">Direct streams will resolve automatically upon playback.</span>`;
    }
  } catch (err) {
    DOM.streamQualitiesList.innerHTML = `<span style="color: #ff5c5c; font-size: 0.85rem;">Could not preview streams: ${escapeHtml(err.message)}</span>`;
  }
}

async function fetchSubtitlesPreview(subjectId, resourceId) {
  try {
    const res = await fetch(`/api/captions?id=${subjectId}&rid=${resourceId}`);
    const data = await res.json();
    if (data.success && data.captions.length > 0) {
      state.currentCaptions = data.captions;
      DOM.subtitlesCount.textContent = `${data.captions.length} Available`;
      DOM.modalSubtitlesList.innerHTML = data.captions.slice(0, 8).map(c => `
        <span class="quality-chip" style="font-size: 0.8rem; padding: 4px 10px;">
          <i class="fa-solid fa-closed-captioning" style="color: #0072d2;"></i> ${escapeHtml(c.language)}
        </span>
      `).join('');
    } else {
      DOM.subtitlesCount.textContent = `0 Available`;
      DOM.modalSubtitlesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.85rem;">No external subtitles found for this audio track.</span>`;
    }
  } catch (err) {
    DOM.modalSubtitlesList.innerHTML = `<span style="color: #8fa0b5; font-size: 0.85rem;">Subtitles check unavailable.</span>`;
  }
}

function closeDetails(fromPopState = false) {
  DOM.detailsModal.classList.remove('active');
  if (!fromPopState && (window.location.search || window.location.hash || (history.state && history.state.view !== 'home'))) {
    history.replaceState({ view: 'home' }, '', window.location.pathname);
  }
}

// ----------------- Download Modal & In-Browser Download -----------------
function openDownloadModal(media, dub) {
  DOM.downloadMediaTitle.textContent = `Download "${media.title}"`;
  const activeDub = dub || state.activeDub || { id: media.id, language: 'Telugu' };
  state.downloadDub = activeDub;

  DOM.downloadModal.classList.add('active');

  // Populate Languages
  const dubs = (media.dubs && media.dubs.length > 0)
    ? media.dubs
    : [{ id: media.id, language: 'Original Audio' }];

  DOM.downloadLangChips.innerHTML = dubs.map(d => {
    const isAct = String(d.id) === String(activeDub.id);
    return `<button class="download-chip ${isAct ? 'active' : ''}" data-id="${d.id}" data-lang="${escapeHtml(d.language)}">${escapeHtml(d.language)}</button>`;
  }).join('');

  DOM.downloadLangChips.querySelectorAll('.download-chip').forEach(btn => {
    btn.addEventListener('click', () => {
      DOM.downloadLangChips.querySelectorAll('.download-chip').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      const dId = btn.getAttribute('data-id');
      state.downloadDub = dubs.find(d => String(d.id) === String(dId)) || { id: dId, language: btn.getAttribute('data-lang') };
      loadDownloadStreamsAndSubs(state.downloadDub.id);
    });
  });

  loadDownloadStreamsAndSubs(activeDub.id);
}

async function loadDownloadStreamsAndSubs(subjectId) {
  DOM.downloadQualityChips.innerHTML = `<div style="color:#8fa0b5;font-size:0.85rem;"><i class="fa-solid fa-spinner fa-spin"></i> Checking stream qualities...</div>`;
  DOM.downloadSubtitleChips.innerHTML = `<button class="download-chip active" data-sub="none">No Subtitle (None)</button>`;

  try {
    const res = await fetch(`/api/streams?id=${subjectId}&season=0&episode=0`);
    const data = await res.json();
    if (data.success && data.streams.length > 0) {
      state.downloadStream = data.streams[0];
      DOM.downloadQualityChips.innerHTML = data.streams.map((s, idx) => `
        <button class="download-chip ${idx === 0 ? 'active' : ''}" data-idx="${idx}">
          ${s.quality} ${s.size_formatted ? `(${s.size_formatted})` : ''}
        </button>
      `).join('');

      DOM.downloadQualityChips.querySelectorAll('.download-chip').forEach(btn => {
        btn.addEventListener('click', () => {
          DOM.downloadQualityChips.querySelectorAll('.download-chip').forEach(b => b.classList.remove('active'));
          btn.classList.add('active');
          const idx = parseInt(btn.getAttribute('data-idx'));
          state.downloadStream = data.streams[idx];
        });
      });

      // Load Subtitles for download options
      if (data.streams[0].resource_id) {
        const subRes = await fetch(`/api/captions?id=${subjectId}&rid=${data.streams[0].resource_id}`);
        const subData = await subRes.json();
        let subHtml = `<button class="download-chip active" data-sub="none">No Subtitle (None)</button>`;
        if (subData.success && subData.captions.length > 0) {
          subHtml += subData.captions.map((c, idx) => `
            <button class="download-chip" data-sub-idx="${idx}">${escapeHtml(c.language)} (.srt)</button>
          `).join('');
        }
        DOM.downloadSubtitleChips.innerHTML = subHtml;

        state.downloadCaption = null;
        DOM.downloadSubtitleChips.querySelectorAll('.download-chip').forEach(btn => {
          btn.addEventListener('click', () => {
            DOM.downloadSubtitleChips.querySelectorAll('.download-chip').forEach(b => b.classList.remove('active'));
            btn.classList.add('active');
            if (btn.getAttribute('data-sub') === 'none') {
              state.downloadCaption = null;
            } else {
              const idx = parseInt(btn.getAttribute('data-sub-idx'));
              state.downloadCaption = subData.captions[idx];
            }
          });
        });
      }
    } else {
      DOM.downloadQualityChips.innerHTML = `<span style="color:#ff5c5c;font-size:0.85rem;">No download mirrors found.</span>`;
    }
  } catch (err) {
    DOM.downloadQualityChips.innerHTML = `<span style="color:#ff5c5c;font-size:0.85rem;">Error: ${err.message}</span>`;
  }
}

function closeDownloadModal() {
  DOM.downloadModal.classList.remove('active');
}

function executeDownload() {
  if (!state.downloadStream) {
    showToast("Please choose a quality to download.");
    return;
  }

  const mediaTitle = state.currentDetails ? state.currentDetails.title : "Room206_Video";
  const lang = state.downloadDub ? state.downloadDub.language : "Audio";
  const qual = state.downloadStream.quality;
  const subLang = (state.downloadCaption && state.downloadCaption.language) ? `_[${state.downloadCaption.language}Subs]` : '';
  const filename = `${mediaTitle}_[${lang}]_[${qual}]${subLang}`.replace(/[/\\?%*:|"<>]/g, '_');

  let downloadUrl = `/api/download?url=${encodeURIComponent(state.downloadStream.url)}&filename=${encodeURIComponent(filename)}`;
  if (state.downloadStream.sign_cookie) {
    downloadUrl += `&cookie=${encodeURIComponent(state.downloadStream.sign_cookie)}`;
  }
  if (state.downloadCaption && state.downloadCaption.url) {
    downloadUrl += `&subtitle_url=${encodeURIComponent(state.downloadCaption.url)}`;
  }
  
  // Trigger single browser download with embedded subtitles
  const a = document.createElement('a');
  a.href = downloadUrl;
  a.download = `${filename}.mp4`;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);

  if (state.downloadCaption && state.downloadCaption.language) {
    showToast(`Downloading "${mediaTitle}" with ${state.downloadCaption.language} subtitles embedded inside video!`);
  } else {
    showToast(`Downloading "${mediaTitle}" (${qual}). Check browser downloads!`);
  }

  closeDownloadModal();
}

// ----------------- Disney+ / Hotstar Video Player -----------------
async function startPlayback(media, dub, season = 0, episode = 0) {
  // Enter fullscreen synchronously inside user gesture before any await
  DOM.playerModal.classList.add('active');
  enterPlayerFullscreen();

  // Push or replace browser history with unique shareable ?watch= URL
  const watchQuery = `?watch=${encodeURIComponent(media.id)}${media.is_series && season > 0 ? `&s=${season}&e=${episode}` : ''}`;
  if (history.state && (history.state.view === 'details' || history.state.view === 'player')) {
    history.replaceState({ view: 'player', id: media.id }, '', watchQuery);
  } else {
    history.pushState({ view: 'player', id: media.id }, '', watchQuery);
  }

  DOM.detailsModal.classList.remove('active');
  state.playbackSessionId = (state.playbackSessionId || 0) + 1;
  const mySessionId = state.playbackSessionId;
  state.streamRecoveryAttempts = 0;
  state.isRecoveringStream = false;
  state.currentStreams = [];
  state.activeStream = null;
  if (window.dashPlayer) {
    try { window.dashPlayer.reset(); } catch (e) {}
    window.dashPlayer = null;
  }
  DOM.videoElement.pause();
  DOM.videoElement.removeAttribute('src');
  startPlaybackStallWatchdog();

  // Default to Telugu if not specified
  let activeDub = dub || state.activeDub;
  if (!activeDub && media.dubs && media.dubs.length > 0) {
    activeDub = media.dubs.find(d => d.language.toLowerCase().includes('telugu'))
             || media.dubs.find(d => d.language.toLowerCase().includes('hindi'))
             || media.dubs[0];
  }
  if (!activeDub) {
    activeDub = { id: media.id, language: 'Telugu' };
  }
  state.activeDub = activeDub;

  DOM.playerMediaTitle.textContent = media.title;
  let subTitleStr = media.year ? `Feature Film • ${media.year}` : 'Feature Film';
  if (media.is_series && episode > 0) {
    subTitleStr = `Season ${season} • Episode ${episode}`;
    if (DOM.btnNextEpisode) DOM.btnNextEpisode.style.display = 'flex';
  } else {
    if (DOM.btnNextEpisode) DOM.btnNextEpisode.style.display = 'none';
  }
  DOM.playerMediaSubtitle.textContent = subTitleStr;

  DOM.playerAudioBadge.innerHTML = `<i class="fa-solid fa-headphones"></i> ${escapeHtml(activeDub.language)}`;
  DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> Loading...`;

  DOM.playerSpinner.classList.add('visible');
  DOM.playerBigPlayBtn.classList.remove('visible');

  // Populate Hotstar Audio Drawer (including cross-server languages!)
  const dubs = (media.dubs && media.dubs.length > 0)
    ? [...media.dubs]
    : [{ id: media.id, title: media.title, language: 'Original Audio', is_current: true }];
  if (!dubs.some(d => (d.language || '').toLowerCase().includes('telugu')) && state.currentMergedServers) {
    const telSrv = state.currentMergedServers.find(s =>
      (s.language_tag || '').toLowerCase().includes('telugu') || (s.provider || '').toLowerCase() === 'animeworld'
    );
    if (telSrv && String(telSrv.id) !== String(media.id)) {
      dubs.unshift({
        id: telSrv.id,
        title: telSrv.raw_title || media.title,
        language: `Telugu (${telSrv.provider || 'AnimeWorld'})`,
        is_server_switch: true
      });
    }
  }
  populateAudioDrawer(dubs, activeDub.id);

  try {
    const sNum = media.is_series ? season : 0;
    const epNum = media.is_series ? episode : 0;
    const res = await fetch(`/api/streams?id=${encodeURIComponent(activeDub.id)}&season=${sNum}&episode=${epNum}`);
    if (mySessionId !== state.playbackSessionId) return;
    const data = await res.json();
    if (mySessionId !== state.playbackSessionId) return;
    if (!data.success || data.streams.length === 0) {
      throw new Error(`No streams available for "${activeDub.language}". Try another audio track.`);
    }

    state.currentStreams = data.streams;
    const topStream = data.streams.find(isStreamVideoSupported) || data.streams[0];
    state.activeStream = topStream;

    DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${topStream.quality}`;
    populateQualityOptions(data.streams, topStream);

    loadSubtitlesForPlayer(activeDub.id, topStream.resource_id);

    const historyItem = state.watchHistory.find(h => h.id === media.id);
    const resumeTime = (historyItem && historyItem.currentTime > 15) ? historyItem.currentTime : 0;

    playStream(topStream.proxy_url, resumeTime);

  } catch (err) {
    if (mySessionId !== state.playbackSessionId) return;
    console.error('Playback error:', err);
    DOM.playerSpinner.classList.remove('visible');
    showToast(`Playback Error: ${err.message}`);
  }
}

function isStreamVideoSupported(stream) {
  if (!stream) return true;
  const codecStr = (stream.codec || '').toLowerCase();
  const urlStr = (stream.url || '').toLowerCase();
  const isHevc = codecStr.includes('hevc') || codecStr.includes('h265') || codecStr.includes('hvc1') || codecStr.includes('hev1') || urlStr.includes('h265') || urlStr.includes('hevc');
  if (isHevc) {
    const canMp4Hevc = DOM.videoElement && typeof DOM.videoElement.canPlayType === 'function' && (
      DOM.videoElement.canPlayType('video/mp4; codecs="hvc1.1.6.L93.B0"') !== '' ||
      DOM.videoElement.canPlayType('video/mp4; codecs="hev1.1.6.L120.90"') !== ''
    );
    const canMseHevc = typeof MediaSource !== 'undefined' && (
      MediaSource.isTypeSupported('video/mp4; codecs="hev1.1.6.L120.90"') ||
      MediaSource.isTypeSupported('video/mp4; codecs="hvc1.1.6.L93.B0"')
    );
    return canMp4Hevc || canMseHevc;
  }
  return true;
}

function canPlayDashStream(stream) {
  if (!window.dashjs || typeof MediaSource === 'undefined') return false;
  return isStreamVideoSupported(stream);
}

let videoTrackCheckTimer = null;
function scheduleVideoTrackCheck() {
  clearTimeout(videoTrackCheckTimer);
  videoTrackCheckTimer = setTimeout(() => {
    if (!DOM.playerModal.classList.contains('active') || !DOM.videoElement) return;
    if (DOM.embedPlayerFrame && DOM.embedPlayerFrame.style.display === 'block') return;
    // Detect sound-only / black-screen (HEVC unsupported by laptop browser)
    if (!DOM.videoElement.paused && DOM.videoElement.readyState >= 2 &&
        DOM.videoElement.videoWidth === 0 && DOM.videoElement.videoHeight === 0) {
      const resumeAt = DOM.videoElement.currentTime || 0;
      const curUrl = state.activeStream ? state.activeStream.proxy_url : '';
      const h264Alt = (state.currentStreams || []).find(s =>
        s.proxy_url !== curUrl && isStreamVideoSupported(s) && s.format !== 'EMBED'
      );
      if (h264Alt) {
        showToast(`Switched to ${h264Alt.quality} H.264 stream for video playback`);
        state.activeStream = h264Alt;
        DOM.qualityBadgeLabel.textContent = h264Alt.quality;
        DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${h264Alt.quality}`;
        playStream(h264Alt.proxy_url, resumeAt);
      } else if (state.activeStream && state.activeStream.url && !DOM.videoElement.src.includes('transcode=true')) {
        showToast('Converting video to laptop-compatible H.264...');
        const transcodeUrl = `/api/stream_mp4?url=${encodeURIComponent(state.activeStream.url)}&cookie=${encodeURIComponent(state.activeStream.sign_cookie || '')}&transcode=true`;
        playStream(transcodeUrl, resumeAt);
      }
    }
  }, 1800);
}

function handlePlaybackFailure(failedUrl, userMsg) {
  DOM.playerSpinner.classList.remove('visible');
  clearTimeout(state.playbackStallTimeout);
  if (window.dashPlayer) {
    try { window.dashPlayer.reset(); } catch(e){}
    window.dashPlayer = null;
  }
  
  // Try finding an alternative stream with direct MP4 format
  const streams = state.currentStreams || [];
  const altStream = streams.find(s => s.proxy_url !== failedUrl && s.format !== 'DASH')
                 || streams.find(s => s.proxy_url !== failedUrl);

  if (altStream) {
    showToast(userMsg || `Switched to compatible ${altStream.quality} stream`);
    state.activeStream = altStream;
    DOM.qualityBadgeLabel.textContent = altStream.quality;
    DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${altStream.quality}`;
    playStream(altStream.proxy_url, 0);
  } else {
    // If no alternative exists, try server-side remux proxy
    const active = state.activeStream;
    if (active && active.url) {
      showToast("Remuxing stream for instant playback...");
      const remuxUrl = `/api/stream_mp4?url=${encodeURIComponent(active.url)}&cookie=${encodeURIComponent(active.sign_cookie || '')}`;
      DOM.videoElement.src = remuxUrl;
      DOM.videoElement.play().catch(e => console.warn("Remux play error:", e));
    } else {
      showToast("Stream could not be played. Please try another audio track or title.");
    }
  }
}

function playStream(streamUrl, startTime = 0) {
  // Clear any existing tracks
  while (DOM.videoElement.getElementsByTagName('track').length > 0) {
    DOM.videoElement.removeChild(DOM.videoElement.getElementsByTagName('track')[0]);
  }
  DOM.subtitleOverlay.textContent = '';
  clearTimeout(state.playbackStallTimeout);

  const isEmbed = state.activeStream && state.activeStream.format === 'EMBED';
  if (isEmbed && DOM.embedPlayerFrame) {
    DOM.videoElement.pause();
    DOM.videoElement.style.display = 'none';
    if (DOM.playerGestureLayer) DOM.playerGestureLayer.style.display = 'none';
    if (DOM.playerControlsBar) DOM.playerControlsBar.style.display = 'none';
    DOM.playerSpinner.classList.remove('visible');
    DOM.playerBigPlayBtn.classList.remove('visible');
    DOM.embedPlayerFrame.style.display = 'block';
    DOM.embedPlayerFrame.src = streamUrl;
    if (DOM.embedServerBar) {
      const embedStreams = (state.currentStreams || []).filter(s => s.format === 'EMBED');
      if (embedStreams.length > 1) {
        DOM.embedServerBar.style.display = 'flex';
        DOM.embedServerBar.innerHTML = embedStreams.map((s, idx) => `
          <button class="player-status-badge" data-embed-idx="${idx}" style="cursor:pointer;border:1px solid ${s.proxy_url === streamUrl ? '#f5c518' : 'rgba(255,255,255,0.25)'};background:${s.proxy_url === streamUrl ? 'rgba(245,197,24,0.2)' : 'rgba(0,0,0,0.6)'};color:#fff;">
            <i class="fa-solid fa-server"></i> ${escapeHtml(s.source || `Server ${idx + 1}`)}
          </button>
        `).join('');
        DOM.embedServerBar.querySelectorAll('button').forEach(btn => {
          btn.addEventListener('click', (e) => {
            e.stopPropagation();
            const chosen = embedStreams[parseInt(btn.getAttribute('data-embed-idx'), 10)];
            if (chosen) {
              state.activeStream = chosen;
              playStream(chosen.proxy_url, 0);
            }
          });
        });
      } else {
        DOM.embedServerBar.style.display = 'none';
      }
    }
    return;
  }

  if (DOM.embedServerBar) DOM.embedServerBar.style.display = 'none';

  if (DOM.embedPlayerFrame) {
    DOM.embedPlayerFrame.style.display = 'none';
    DOM.embedPlayerFrame.src = 'about:blank';
  }
  DOM.videoElement.style.display = 'block';
  if (DOM.playerGestureLayer) DOM.playerGestureLayer.style.display = 'block';
  if (DOM.playerControlsBar) DOM.playerControlsBar.style.display = '';

  const isDash = streamUrl.toLowerCase().includes('.mpd') || 
    (state.activeStream && (
      (state.activeStream.format && state.activeStream.format.toUpperCase() === 'DASH') || 
      (state.activeStream.url && state.activeStream.url.toLowerCase().includes('.mpd'))
    ));

  if (window.dashPlayer) {
    try {
      window.dashPlayer.reset();
      window.dashPlayer = null;
    } catch (e) {
      console.warn("dashPlayer reset error:", e);
    }
  }

  // Check if browser MSE can play this DASH stream
  if (isDash && !canPlayDashStream(state.activeStream)) {
    console.warn("Browser MSE does not support HEVC DASH format. Switching to progressive/fallback stream...");
    const directAlt = (state.currentStreams || []).find(s => s.format !== 'DASH');
    if (directAlt) {
      showToast(`1080p HEVC DASH unsupported by browser MSE. Switched to ${directAlt.quality} MP4.`);
      state.activeStream = directAlt;
      DOM.qualityBadgeLabel.textContent = directAlt.quality;
      DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${directAlt.quality}`;
      playStream(directAlt.proxy_url, startTime);
      return;
    } else if (state.activeStream && state.activeStream.url) {
      const remuxUrl = `/api/stream_mp4?url=${encodeURIComponent(state.activeStream.url)}&cookie=${encodeURIComponent(state.activeStream.sign_cookie || '')}`;
      DOM.videoElement.src = remuxUrl;
      DOM.videoElement.play().catch(e => console.warn("Remux play error:", e));
      return;
    }
  }

  if (isDash && window.dashjs) {
    DOM.videoElement.removeAttribute('src');
    DOM.videoElement.load();
    const player = dashjs.MediaPlayer().create();
    player.updateSettings({
      streaming: {
        lowLatencyEnabled: false,
        buffer: {
          bufferTimeAtTopQuality: 60,
          bufferTimeAtTopQualityLongForm: 90,
          initialBufferLevel: 8,
          fastSwitchEnabled: true
        },
        abr: {
          autoSwitchBitrate: { video: true }
        }
      }
    });

    // Error listener: Never let player hang on error
    player.on(dashjs.MediaPlayer.events.ERROR, function(e) {
      console.warn("DASH playback error event:", e);
      handlePlaybackFailure(streamUrl, "1080p stream error. Switched to compatible stream.");
    });

    // Stall Watchdog: If buffering/spinner stays stuck for > 6s, auto-recover!
    state.playbackStallTimeout = setTimeout(() => {
      if (DOM.playerSpinner.classList.contains('visible') && DOM.videoElement.paused && DOM.videoElement.currentTime === 0) {
        console.warn("DASH stream buffering stalled. Triggering auto-fallback...");
        handlePlaybackFailure(streamUrl, "Stream taking too long. Switched to compatible quality.");
      }
    }, 6000);

    player.on(dashjs.MediaPlayer.events.CAN_PLAY, function onCanPlay() {
      clearTimeout(state.playbackStallTimeout);
      DOM.playerSpinner.classList.remove('visible');
    });

    player.initialize(DOM.videoElement, streamUrl, true);
    if (startTime > 0) {
      player.on(dashjs.MediaPlayer.events.CAN_PLAY, function onCanPlay() {
        player.off(dashjs.MediaPlayer.events.CAN_PLAY, onCanPlay);
        player.seek(startTime);
      });
    }
    window.dashPlayer = player;
  } else {
    DOM.videoElement.src = streamUrl;
    if (startTime > 0) {
      const seekOnMeta = () => {
        DOM.videoElement.removeEventListener('loadedmetadata', seekOnMeta);
        try { DOM.videoElement.currentTime = startTime; } catch (e) {}
      };
      DOM.videoElement.addEventListener('loadedmetadata', seekOnMeta);
    }

    DOM.videoElement.play().catch(err => {
      if (err && err.name === 'AbortError') return;
      console.warn("Autoplay blocked or awaiting gesture:", err);
      DOM.playerSpinner.classList.remove('visible');
      DOM.playerBigPlayBtn.classList.add('visible');
    });
  }

  if (startTime > 0) {
    showToast(`Resumed from ${formatTime(startTime)}`);
  }
}

// ----------------- In-Player Audio Switching -----------------
function populateAudioDrawer(dubs, activeDubId) {
  DOM.drawerAudioList.innerHTML = dubs.map(dub => {
    const isActive = String(dub.id) === String(activeDubId);
    return `
      <button class="drawer-item ${isActive ? 'active' : ''}" data-dub-id="${dub.id}" data-dub-lang="${escapeHtml(dub.language)}">
        <span>${escapeHtml(dub.language)}</span>
        ${isActive ? '<i class="fa-solid fa-check check"></i>' : ''}
      </button>
    `;
  }).join('');

  DOM.drawerAudioList.querySelectorAll('.drawer-item').forEach(btn => {
    btn.addEventListener('click', () => {
      const dubId = btn.getAttribute('data-dub-id');
      const dub = dubs.find(d => String(d.id) === String(dubId)) || {
        id: dubId,
        language: btn.getAttribute('data-dub-lang')
      };
      switchAudioLanguageInPlayer(dub);
    });
  });
}

async function switchAudioLanguageInPlayer(newDub) {
  if (state.activeDub && String(state.activeDub.id) === String(newDub.id)) {
    closeAudioSubDrawer();
    return;
  }

  if (newDub.is_server_switch) {
    closeAudioSubDrawer();
    state.itemServersMap[newDub.id] = state.currentMergedServers;
    showToast(`Switching server for ${newDub.language}...`);
    openDetails(newDub.id, true, null, true);
    return;
  }

  showToast(`Switching audio to ${newDub.language}...`);
  const currentTimestamp = DOM.videoElement.currentTime || 0;
  const wasPlaying = !DOM.videoElement.paused;
  const prevQuality = state.activeStream ? state.activeStream.quality : '1080p';

  DOM.playerSpinner.classList.add('visible');

  try {
    const sNum = state.currentDetails && state.currentDetails.is_series ? state.selectedSeason : 0;
    const epNum = state.currentDetails && state.currentDetails.is_series ? state.selectedEpisode : 0;
    const res = await fetch(`/api/streams?id=${encodeURIComponent(newDub.id)}&season=${sNum}&episode=${epNum}`);
    const data = await res.json();
    if (!data.success || data.streams.length === 0) {
      throw new Error(`No streams available for audio track: ${newDub.language}`);
    }

    state.activeDub = newDub;
    state.currentStreams = data.streams;

    let chosenStream = data.streams.find(s => s.quality === prevQuality) || data.streams[0];
    state.activeStream = chosenStream;

    DOM.playerAudioBadge.innerHTML = `<i class="fa-solid fa-headphones"></i> ${escapeHtml(newDub.language)}`;
    DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${chosenStream.quality}`;
    populateQualityOptions(data.streams, chosenStream);

    const allDubs = (state.currentDetails && state.currentDetails.dubs && state.currentDetails.dubs.length > 0)
      ? state.currentDetails.dubs
      : [newDub];
    populateAudioDrawer(allDubs, newDub.id);

    playStream(chosenStream.proxy_url, currentTimestamp);

    loadSubtitlesForPlayer(newDub.id, chosenStream.resource_id);
    showToast(`Now playing in ${newDub.language}`);

  } catch (err) {
    console.error('Audio switch error:', err);
    DOM.playerSpinner.classList.remove('visible');
    showToast(`Audio switch failed: ${err.message}`);
  }
}

function toggleAudioSubDrawer() {
  const isOpen = DOM.audioSubDrawer.classList.contains('active');
  if (isOpen) {
    closeAudioSubDrawer();
  } else {
    openAudioSubDrawer();
  }
}

function openAudioSubDrawer() {
  closeAllDropdowns();
  DOM.audioSubDrawer.classList.add('active');
}

function closeAudioSubDrawer() {
  DOM.audioSubDrawer.classList.remove('active');
}

// ----------------- Fixed Subtitle Engine (Sibling Resource ID Fallback) -----------------
async function loadSubtitlesForPlayer(subjectId, resourceId) {
  try {
    const sNum = state.currentDetails && state.currentDetails.is_series ? state.selectedSeason : 0;
    const epNum = state.currentDetails && state.currentDetails.is_series ? state.selectedEpisode : 0;
    const res = await fetch(`/api/captions?id=${encodeURIComponent(subjectId)}&rid=${encodeURIComponent(resourceId || '')}&season=${sNum}&episode=${epNum}`);
    const data = await res.json();
    if (data.success && data.captions.length > 0) {
      state.currentCaptions = data.captions;
      populateSubtitlesDrawer(data.captions);
    } else {
      state.currentCaptions = [];
      populateSubtitlesDrawer([]);
    }
  } catch (err) {
    console.warn('Subtitles fetch error:', err);
    state.currentCaptions = [];
    populateSubtitlesDrawer([]);
  }
}

function populateSubtitlesDrawer(captions) {
  const isOffActive = !state.activeCaption;

  let itemsHtml = `
    <button class="drawer-item ${isOffActive ? 'active' : ''}" data-sub="off">
      <span>Off</span>
      ${isOffActive ? '<i class="fa-solid fa-check check"></i>' : ''}
    </button>
  `;

  if (captions.length === 0) {
    itemsHtml += `<div style="color: #8fa0b5; font-size: 0.8rem; padding: 10px;">No external subtitles available</div>`;
  } else {
    itemsHtml += captions.map((c, idx) => {
      const isActive = state.activeCaption && state.activeCaption.url === c.url;
      return `
        <button class="drawer-item ${isActive ? 'active' : ''}" data-sub-idx="${idx}">
          <span>${escapeHtml(c.language)}</span>
          ${isActive ? '<i class="fa-solid fa-check check"></i>' : ''}
        </button>
      `;
    }).join('');
  }

  DOM.drawerSubtitlesList.innerHTML = itemsHtml;

  DOM.drawerSubtitlesList.querySelectorAll('.drawer-item').forEach(btn => {
    btn.addEventListener('click', () => {
      if (btn.getAttribute('data-sub') === 'off') {
        disableSubtitles();
      } else {
        const idx = parseInt(btn.getAttribute('data-sub-idx'));
        enableSubtitle(captions[idx]);
      }
      populateSubtitlesDrawer(state.currentCaptions);
    });
  });
}

function enableSubtitle(caption) {
  state.activeCaption = caption;

  // Clear existing tracks
  while (DOM.videoElement.getElementsByTagName('track').length > 0) {
    DOM.videoElement.removeChild(DOM.videoElement.getElementsByTagName('track')[0]);
  }
  DOM.subtitleOverlay.textContent = '';

  const track = document.createElement('track');
  track.kind = 'subtitles';
  track.label = caption.language;
  track.srclang = caption.code || 'en';
  track.src = caption.vtt_url;
  track.default = true;

  DOM.videoElement.appendChild(track);

  // KEY FIX: Set mode to 'hidden' so the browser native subtitle renderer is suppressed!
  // This completely eliminates the duplicate subtitle bug while letting JS read activeCues.
  track.addEventListener('load', () => {
    track.mode = 'hidden';
    if (DOM.videoElement.textTracks && DOM.videoElement.textTracks[0]) {
      DOM.videoElement.textTracks[0].mode = 'hidden';
      
      DOM.videoElement.textTracks[0].oncuechange = function() {
        const cues = this.activeCues;
        if (cues && cues.length > 0) {
          // Render only unique lines to prevent any in-VTT duplicate lines
          const rawLines = cues[0].text.split('\n');
          const cleanLines = Array.from(new Set(rawLines.map(l => l.replace(/<[^>]*>/g, '').trim()))).filter(Boolean);
          DOM.subtitleOverlay.textContent = cleanLines.join('\n');
        } else {
          DOM.subtitleOverlay.textContent = '';
        }
      };
    }
  });

  showToast(`Subtitles: ${caption.language}`);
}

function disableSubtitles() {
  state.activeCaption = null;
  DOM.subtitleOverlay.textContent = '';
  for (let i = 0; i < DOM.videoElement.textTracks.length; i++) {
    DOM.videoElement.textTracks[i].mode = 'disabled';
  }
  showToast('Subtitles Off');
}

// ----------------- Quality Switching -----------------
function populateQualityOptions(streams, activeStream) {
  DOM.qualityBadgeLabel.textContent = activeStream.quality;
  DOM.qualityOptionsList.innerHTML = streams.map(s => `
    <button class="dropdown-item ${s.url === activeStream.url ? 'active' : ''}" data-url="${escapeHtml(s.url)}">
      <span>${s.quality}</span>
      <span style="font-size: 0.75rem; color: #8fa0b5;">${s.size_formatted || ''}</span>
    </button>
  `).join('');

  DOM.qualityOptionsList.querySelectorAll('.dropdown-item').forEach((btn, idx) => {
    btn.addEventListener('click', () => {
      switchQuality(streams[idx]);
    });
  });
}

function switchQuality(newStream) {
  if (state.activeStream && state.activeStream.url === newStream.url) {
    DOM.qualityMenu.classList.remove('active');
    return;
  }

  const currentTime = DOM.videoElement.currentTime || 0;
  state.activeStream = newStream;
  DOM.qualityBadgeLabel.textContent = newStream.quality;
  DOM.playerQualityBadge.innerHTML = `<i class="fa-solid fa-gear"></i> ${newStream.quality}`;
  DOM.playerSpinner.classList.add('visible');

  DOM.qualityOptionsList.querySelectorAll('.dropdown-item').forEach(item => {
    item.classList.toggle('active', item.getAttribute('data-url') === newStream.url);
  });
  DOM.qualityMenu.classList.remove('active');

  playStream(newStream.proxy_url, currentTime);
  showToast(`Switching quality to ${newStream.quality}...`);
}

// ----------------- Core Player Controls & Seekbar -----------------
function closePlayer(fromPopState = false) {
  state.playbackSessionId = (state.playbackSessionId || 0) + 1;
  clearTimeout(videoTrackCheckTimer);
  clearTimeout(state.spinnerDelayTimer);
  applyVideoZoom('fit', true);
  if (DOM.playerContextMenu) DOM.playerContextMenu.classList.remove('active');
  saveCurrentProgress();
  clearTimeout(state.playbackStallTimeout);
  stopPlaybackStallWatchdog();
  exitPlayerFullscreen();
  DOM.playerSpinner.classList.remove('visible');

  if (window.dashPlayer) {
    try {
      window.dashPlayer.reset();
      window.dashPlayer = null;
    } catch (e) {
      console.warn("dashPlayer reset error:", e);
    }
  }
  DOM.videoElement.pause();
  DOM.videoElement.removeAttribute('src');
  DOM.videoElement.load();
  if (DOM.embedPlayerFrame) {
    DOM.embedPlayerFrame.src = 'about:blank';
    DOM.embedPlayerFrame.style.display = 'none';
  }
  DOM.videoElement.style.display = 'block';
  if (DOM.playerControlsBar) DOM.playerControlsBar.style.display = '';
  DOM.subtitleOverlay.textContent = '';
  DOM.playerModal.classList.remove('active');
  DOM.detailsModal.classList.remove('active');
  closeAudioSubDrawer();
  closeAllDropdowns();
  renderContinueWatching();

  if (!fromPopState && (window.location.search || window.location.hash || (history.state && history.state.view !== 'home'))) {
    history.replaceState({ view: 'home' }, '', window.location.pathname);
  }
}

// ----------------- Unique Shareable Links -----------------
async function shareCurrentMedia(isWatchLink = false) {
  const media = state.currentDetails;
  if (!media) return;

  const base = window.location.origin + window.location.pathname;
  const targetId = (state.activeServer && state.activeServer.id && !String(state.activeServer.id).startsWith('embed::'))
    ? state.activeServer.id
    : media.id;

  let shareUrl = `${base}?id=${encodeURIComponent(targetId)}`;
  if (isWatchLink) {
    shareUrl = `${base}?watch=${encodeURIComponent(targetId)}`;
    if (media.is_series && state.selectedSeason > 0) {
      shareUrl += `&s=${state.selectedSeason}&e=${state.selectedEpisode}`;
    }
  }

  const shareTitle = `${media.title} - Room 206`;
  if (navigator.share) {
    try {
      await navigator.share({ title: shareTitle, text: `Watch ${media.title} on Room 206`, url: shareUrl });
      return;
    } catch (e) {
      if (e.name === 'AbortError') return;
    }
  }

  try {
    await navigator.clipboard.writeText(shareUrl);
    showToast('Unique link copied! Share it with friends.');
  } catch (err) {
    prompt('Copy this link to share:', shareUrl);
  }
}

// ----------------- Mid-Playback Stall / 7-Min Token Recovery -----------------
function startPlaybackStallWatchdog() {
  stopPlaybackStallWatchdog();
  state.lastProgressWallTime = Date.now();
  state.stallWatchdogInterval = setInterval(() => {
    if (!DOM.playerModal.classList.contains('active')) return;
    if (!DOM.videoElement || DOM.videoElement.paused || DOM.videoElement.ended) {
      state.lastProgressWallTime = Date.now();
      return;
    }
    const stalledMs = Date.now() - (state.lastProgressWallTime || Date.now());
    if (DOM.videoElement.readyState < 3 && stalledMs > 15000 && !state.isRecoveringStream) {
      recoverStalledPlayback('Refreshing stream connection...');
    }
  }, 2500);
}

function stopPlaybackStallWatchdog() {
  if (state.stallWatchdogInterval) {
    clearInterval(state.stallWatchdogInterval);
    state.stallWatchdogInterval = null;
  }
  state.isRecoveringStream = false;
}

async function recoverStalledPlayback(reasonMsg) {
  if (state.isRecoveringStream || !state.currentDetails || !state.activeDub) return;
  if ((state.streamRecoveryAttempts || 0) >= 4) return;

  const mySessionId = state.playbackSessionId;
  state.isRecoveringStream = true;
  state.streamRecoveryAttempts = (state.streamRecoveryAttempts || 0) + 1;
  const resumeAt = DOM.videoElement.currentTime || 0;

  try {
    showToast(reasonMsg || 'Reconnecting stream...');
    const sNum = state.currentDetails.is_series ? state.selectedSeason : 0;
    const epNum = state.currentDetails.is_series ? state.selectedEpisode : 0;
    const res = await fetch(`/api/streams?id=${state.activeDub.id}&season=${sNum}&episode=${epNum}`);
    if (mySessionId !== state.playbackSessionId) return;
    const data = await res.json();
    if (mySessionId !== state.playbackSessionId) return;
    if (data.success && data.streams && data.streams.length > 0) {
      state.currentStreams = data.streams;
      const prevQuality = state.activeStream ? state.activeStream.quality : '';
      const freshStream = data.streams.find(s => s.quality === prevQuality) || data.streams[0];
      state.activeStream = freshStream;
      playStream(freshStream.proxy_url, resumeAt);
      state.lastProgressWallTime = Date.now();
    }
  } catch (err) {
    console.warn('Stream recovery failed:', err);
  } finally {
    state.isRecoveringStream = false;
  }
}

let gestureSingleTapTimer = null;
let gestureLastTapTime = 0;
let gestureLastZone = null;
let gestureTapCount = 0;
let gestureFeedbackTimer = null;
let lastTouchHandledAt = 0;

function showSeekFeedback(side, totalSec) {
  const el = side === 'left' ? DOM.seekLeftIndicator : DOM.seekRightIndicator;
  const txt = side === 'left' ? DOM.seekLeftText : DOM.seekRightText;
  if (!el || !txt) return;

  txt.textContent = side === 'left' ? `-${totalSec}s` : `+${totalSec}s`;
  if (side === 'left' && DOM.seekRightIndicator) DOM.seekRightIndicator.classList.remove('active');
  if (side === 'right' && DOM.seekLeftIndicator) DOM.seekLeftIndicator.classList.remove('active');

  el.classList.add('active');
  clearTimeout(gestureFeedbackTimer);
  gestureFeedbackTimer = setTimeout(() => {
    el.classList.remove('active');
    gestureTapCount = 0;
    gestureLastZone = null;
  }, 700);
}

function handlePlayerGesture(e) {
  if (state.isPinching) return;
  if (e.target.closest('#playerControlsBar') ||
      e.target.closest('#playerTopBar') ||
      e.target.closest('#audioSubDrawer') ||
      e.target.closest('#playerBigPlayBtn') ||
      e.target.closest('#playerContextMenu') ||
      e.target.closest('.dropdown-menu')) {
    return;
  }

  // Prevent mobile synthetic click firing 300ms after touchend
  const now = Date.now();
  if (e.type === 'touchend') {
    e.preventDefault();
    lastTouchHandledAt = now;
  } else if (e.type === 'click' && (now - lastTouchHandledAt < 500)) {
    return;
  }

  const rect = DOM.playerContainer.getBoundingClientRect();
  const clientX = (e.changedTouches && e.changedTouches[0])
    ? e.changedTouches[0].clientX
    : (e.clientX !== undefined ? e.clientX : rect.left + rect.width / 2);
  const relX = (clientX - rect.left) / (rect.width || 1);

  let zone = 'center';
  if (relX < 0.35) zone = 'left';
  else if (relX > 0.65) zone = 'right';

  const diff = now - gestureLastTapTime;

  if (diff < 320 && gestureLastZone === zone) {
    clearTimeout(gestureSingleTapTimer);
    gestureSingleTapTimer = null;

    if (zone === 'center') {
      toggleFullscreen();
      gestureTapCount = 0;
      gestureLastZone = null;
      gestureLastTapTime = now;
      resetControlsTimer();
      return;
    }

    gestureTapCount++;
    const totalSec = gestureTapCount * 10;
    if (zone === 'left') {
      seekRelative(-10);
      showSeekFeedback('left', totalSec);
    } else {
      seekRelative(10);
      showSeekFeedback('right', totalSec);
    }

    gestureLastTapTime = now;
    gestureLastZone = zone;
    resetControlsTimer();
    return;
  }

  gestureLastTapTime = now;
  gestureLastZone = zone;
  gestureTapCount = 1;

  clearTimeout(gestureSingleTapTimer);
  gestureSingleTapTimer = setTimeout(() => {
    gestureTapCount = 0;
    gestureLastZone = null;
    // Single tap shows/toggles controls & details without auto-pausing
    if (DOM.playerContainer.classList.contains('hide-controls')) {
      resetControlsTimer();
    } else if (state.isPlaying) {
      DOM.playerContainer.classList.add('hide-controls');
    } else {
      resetControlsTimer();
    }
  }, 260);
}

function togglePlayPause() {
  if (DOM.videoElement.paused) {
    DOM.videoElement.play();
  } else {
    DOM.videoElement.pause();
  }
  resetControlsTimer();
}

function seekRelative(seconds) {
  const cur = DOM.videoElement.currentTime || 0;
  const dur = DOM.videoElement.duration || 0;
  DOM.videoElement.currentTime = Math.max(0, Math.min(dur, cur + seconds));
}

function getScrubPosition(e) {
  const rect = DOM.progressTrack.getBoundingClientRect();
  const clientX = (e.touches && e.touches[0])
    ? e.touches[0].clientX
    : (e.changedTouches && e.changedTouches[0] ? e.changedTouches[0].clientX : e.clientX);
  return Math.max(0, Math.min(1, (clientX - rect.left) / (rect.width || 1)));
}

function updateScrubUI(pos) {
  const dur = DOM.videoElement.duration || 0;
  const percent = pos * 100;
  DOM.progressFilled.style.width = `${percent}%`;
  const thumb = document.querySelector('.player-progress-thumb');
  if (thumb) thumb.style.left = `${percent}%`;
  if (dur > 0) {
    DOM.currentTime.textContent = formatTime(pos * dur);
    DOM.progressHoverTime.textContent = formatTime(pos * dur);
    DOM.progressHoverTime.style.left = `${percent}%`;
    DOM.progressHoverTime.style.display = 'block';
  }
}

function startProgressScrub(e) {
  e.stopPropagation();
  if (e.type === 'touchstart') e.preventDefault();
  state.isScrubbing = true;
  const pos = getScrubPosition(e);
  updateScrubUI(pos);
}

function moveProgressScrub(e) {
  if (!state.isScrubbing) return;
  if (e.type === 'touchmove') e.preventDefault();
  const pos = getScrubPosition(e);
  updateScrubUI(pos);
}

function endProgressScrub(e) {
  if (!state.isScrubbing) return;
  state.isScrubbing = false;
  const pos = getScrubPosition(e);
  const dur = DOM.videoElement.duration || 0;
  if (dur > 0) {
    DOM.videoElement.currentTime = pos * dur;
  }
  DOM.progressHoverTime.style.display = 'none';
  resetControlsTimer();
}

function handleProgressHover(e) {
  const pos = getScrubPosition(e);
  const time = pos * (DOM.videoElement.duration || 0);
  DOM.progressHoverTime.textContent = formatTime(time);
  DOM.progressHoverTime.style.left = `${pos * 100}%`;
  DOM.progressHoverTime.style.display = 'block';
}

function updateVideoProgress() {
  const current = DOM.videoElement.currentTime || 0;
  const duration = DOM.videoElement.duration || 0;

  if (!state.isScrubbing) {
    DOM.currentTime.textContent = formatTime(current);
    DOM.totalDuration.textContent = formatTime(duration);

    if (duration > 0) {
      const percent = (current / duration) * 100;
      DOM.progressFilled.style.width = `${percent}%`;
      const thumb = document.querySelector('.player-progress-thumb');
      if (thumb) thumb.style.left = `${percent}%`;
    }
  }

  if (DOM.videoElement.buffered.length > 0 && duration > 0) {
    const bufferedEnd = DOM.videoElement.buffered.end(DOM.videoElement.buffered.length - 1);
    DOM.progressBuffered.style.width = `${(bufferedEnd / duration) * 100}%`;
  }

  if (Math.floor(current) % 5 === 0) {
    saveCurrentProgress();
  }
}

function saveCurrentProgress() {
  if (!state.currentDetails || !DOM.videoElement.duration) return;
  const current = DOM.videoElement.currentTime;
  const duration = DOM.videoElement.duration;
  if (current < 10) return;

  const item = {
    id: state.currentDetails.id,
    title: state.currentDetails.title,
    poster_url: state.currentDetails.poster_url,
    is_series: false,
    season: 0,
    episode: 0,
    currentTime: current,
    duration: duration,
    timestamp: Date.now()
  };

  state.watchHistory = state.watchHistory.filter(h => h.id !== item.id);
  state.watchHistory.unshift(item);
  if (state.watchHistory.length > 25) state.watchHistory.pop();
  localStorage.setItem('room206_history', JSON.stringify(state.watchHistory));
}

function handleVideoEnded() {
  saveCurrentProgress();
  if (state.currentDetails && state.currentDetails.is_series) {
    playNextEpisode();
  } else {
    showToast("Movie completed!");
  }
}

function playNextEpisode() {
  if (!state.currentDetails || !state.currentDetails.is_series) return;
  const nextEp = state.selectedEpisode + 1;
  state.selectedEpisode = nextEp;
  showToast(`Playing Episode ${nextEp}...`);
  startPlayback(state.currentDetails, state.activeDub, state.selectedSeason, nextEp);
}

function toggleMute() {
  DOM.videoElement.muted = !DOM.videoElement.muted;
  updateVolumeIcon();
}

function updateVolumeIcon() {
  if (DOM.videoElement.muted || DOM.videoElement.volume === 0) {
    DOM.btnVolume.innerHTML = '<i class="fa-solid fa-volume-xmark"></i>';
  } else if (DOM.videoElement.volume < 0.5) {
    DOM.btnVolume.innerHTML = '<i class="fa-solid fa-volume-low"></i>';
  } else {
    DOM.btnVolume.innerHTML = '<i class="fa-solid fa-volume-high"></i>';
  }
}

function togglePictureInPicture() {
  if (document.pictureInPictureElement) {
    document.exitPictureInPicture();
  } else if (document.pictureInPictureEnabled && DOM.videoElement) {
    DOM.videoElement.requestPictureInPicture();
  }
}

function getFullscreenElement() {
  return document.fullscreenElement || document.webkitFullscreenElement || document.mozFullScreenElement || document.msFullscreenElement;
}

function enterPlayerFullscreen() {
  if (!DOM.playerContainer || getFullscreenElement()) return;
  const reqFs = DOM.playerContainer.requestFullscreen
    || DOM.playerContainer.webkitRequestFullscreen
    || DOM.playerContainer.mozRequestFullScreen
    || DOM.playerContainer.msRequestFullscreen;
  if (reqFs) {
    Promise.resolve(reqFs.call(DOM.playerContainer)).then(() => {
      if (window.innerWidth <= 768 && screen.orientation && screen.orientation.lock) {
        screen.orientation.lock('landscape').catch(() => {});
      }
      syncFullscreenIcon();
    }).catch(err => {
      console.warn("Fullscreen request skipped:", err);
    });
  }
}

function exitPlayerFullscreen() {
  if (screen.orientation && screen.orientation.unlock) {
    try { screen.orientation.unlock(); } catch (e) {}
  }
  if (!getFullscreenElement()) {
    syncFullscreenIcon();
    return;
  }
  const exitFs = document.exitFullscreen
    || document.webkitExitFullscreen
    || document.mozCancelFullScreen
    || document.msExitFullscreen;
  if (exitFs) {
    Promise.resolve(exitFs.call(document)).then(syncFullscreenIcon).catch(() => syncFullscreenIcon());
  }
}

function syncFullscreenIcon() {
  if (!DOM.btnFullscreen) return;
  if (getFullscreenElement()) {
    DOM.btnFullscreen.innerHTML = '<i class="fa-solid fa-compress"></i>';
  } else {
    DOM.btnFullscreen.innerHTML = '<i class="fa-solid fa-expand"></i>';
  }
}

function toggleFullscreen() {
  if (!getFullscreenElement()) {
    enterPlayerFullscreen();
  } else {
    exitPlayerFullscreen();
  }
}

function resetControlsTimer() {
  DOM.playerContainer.classList.remove('hide-controls');
  clearTimeout(state.controlsTimeout);
  if (state.isPlaying) {
    state.controlsTimeout = setTimeout(() => {
      if (!DOM.audioSubDrawer.classList.contains('active')) {
        DOM.playerContainer.classList.add('hide-controls');
        closeAllDropdowns();
      }
    }, 3500);
  }
}

function toggleDropdown(dropdown) {
  const isOpen = dropdown.classList.contains('active');
  closeAllDropdowns();
  if (!isOpen) dropdown.classList.add('active');
}

let zoomBadgeTimer = null;
function applyVideoZoom(modeOrScale, silent = false) {
  if (!DOM.videoElement) return;
  state.videoZoom = modeOrScale;
  let badgeText = 'Fit (100%)';
  let btnText = 'Fit';

  if (modeOrScale === 'fit') {
    DOM.videoElement.style.objectFit = 'contain';
    DOM.videoElement.style.transform = 'scale(1)';
  } else if (modeOrScale === 'fill') {
    DOM.videoElement.style.objectFit = 'cover';
    DOM.videoElement.style.transform = 'scale(1)';
    badgeText = 'Fill Screen';
    btnText = 'Fill';
  } else {
    const scale = Math.max(1.0, Math.min(3.0, Number(modeOrScale) || 1.0));
    DOM.videoElement.style.objectFit = 'contain';
    DOM.videoElement.style.transform = `scale(${scale})`;
    badgeText = `Zoom ${Math.round(scale * 100)}%`;
    btnText = `${scale.toFixed(1).replace(/\.0$/, '')}x`;
  }

  if (DOM.zoomLabel) DOM.zoomLabel.textContent = btnText;
  const activeKey = String(modeOrScale);
  if (DOM.zoomMenu) {
    DOM.zoomMenu.querySelectorAll('.dropdown-item').forEach(i => {
      i.classList.toggle('active', i.getAttribute('data-zoom') === activeKey);
    });
  }
  if (DOM.playerContextMenu) {
    DOM.playerContextMenu.querySelectorAll('.context-menu-item[data-zoom]').forEach(i => {
      i.classList.toggle('active', i.getAttribute('data-zoom') === activeKey);
    });
  }
  if (!silent && DOM.zoomBadgeOverlay) {
    DOM.zoomBadgeOverlay.textContent = badgeText;
    DOM.zoomBadgeOverlay.classList.add('visible');
    clearTimeout(zoomBadgeTimer);
    zoomBadgeTimer = setTimeout(() => {
      if (DOM.zoomBadgeOverlay) DOM.zoomBadgeOverlay.classList.remove('visible');
    }, 1100);
  }
}

function closeAllDropdowns() {
  DOM.qualityMenu.classList.remove('active');
  DOM.speedMenu.classList.remove('active');
  if (DOM.zoomMenu) DOM.zoomMenu.classList.remove('active');
  if (DOM.playerContextMenu) DOM.playerContextMenu.classList.remove('active');
}

// ----------------- Keyboard Shortcuts -----------------
function handleKeyboardShortcuts(e) {
  if (document.activeElement === DOM.searchInput) return;

  const isPlayerOpen = DOM.playerModal.classList.contains('active');

  if (e.key === 'Escape') {
    if (DOM.downloadModal.classList.contains('active')) {
      closeDownloadModal();
    } else if (DOM.audioSubDrawer.classList.contains('active')) {
      closeAudioSubDrawer();
    } else if (isPlayerOpen) {
      closePlayer();
    } else if (DOM.detailsModal.classList.contains('active')) {
      closeDetails();
    }
    return;
  }

  if (isPlayerOpen) {
    switch (e.key) {
      case ' ':
        e.preventDefault();
        togglePlayPause();
        break;
      case 'ArrowLeft':
        e.preventDefault();
        seekRelative(-10);
        break;
      case 'ArrowRight':
        e.preventDefault();
        seekRelative(10);
        break;
      case 'ArrowUp':
        e.preventDefault();
        DOM.videoElement.volume = Math.min(1, DOM.videoElement.volume + 0.1);
        DOM.volumeSlider.value = DOM.videoElement.volume;
        updateVolumeIcon();
        break;
      case 'ArrowDown':
        e.preventDefault();
        DOM.videoElement.volume = Math.max(0, DOM.videoElement.volume - 0.1);
        DOM.volumeSlider.value = DOM.videoElement.volume;
        updateVolumeIcon();
        break;
      case 'f':
      case 'F':
        e.preventDefault();
        toggleFullscreen();
        break;
      case 'm':
      case 'M':
        e.preventDefault();
        toggleMute();
        break;
      case 'a':
      case 'A':
        e.preventDefault();
        toggleAudioSubDrawer();
        break;
      case 'd':
      case 'D':
        e.preventDefault();
        if (state.currentDetails) openDownloadModal(state.currentDetails, state.activeDub);
        break;
    }
    resetControlsTimer();
  }
}

// ----------------- Watchlist & Watch History -----------------
function toggleWatchlist(item) {
  const idx = state.watchlist.findIndex(w => w.id === item.id);
  if (idx >= 0) {
    state.watchlist.splice(idx, 1);
    showToast(`Removed "${item.title}" from Watchlist`);
  } else {
    state.watchlist.unshift({
      id: item.id,
      title: item.title,
      poster_url: item.poster_url,
      is_series: false,
      year: item.year,
      rating: item.rating
    });
    showToast(`Added "${item.title}" to Watchlist`);
  }
  localStorage.setItem('movietap_watchlist', JSON.stringify(state.watchlist));
  updateWatchlistBadge();

  const isSaved = state.watchlist.some(w => w.id === item.id);
  DOM.modalWatchlistBtn.innerHTML = isSaved
    ? '<i class="fa-solid fa-bookmark"></i> In Watchlist'
    : '<i class="fa-regular fa-bookmark"></i> Add to Watchlist';

  if (state.activeTab === 'watchlist') {
    renderWatchlistView();
  }
}

function updateWatchlistBadge() {
  const cnt = state.watchlist ? state.watchlist.length : 0;
  if (DOM.watchlistCount) DOM.watchlistCount.textContent = cnt;
  if (DOM.heroWatchlistCount) DOM.heroWatchlistCount.textContent = cnt;
  const catBadge = document.getElementById('catalogWatchlistCount');
  if (catBadge) catBadge.textContent = cnt;
}

function renderContinueWatching() {
  if (!state.watchHistory || state.watchHistory.length === 0) {
    DOM.continueWatchingSection.style.display = 'none';
    return;
  }

  DOM.continueWatchingSection.style.display = 'block';
  DOM.continueWatchingGrid.innerHTML = state.watchHistory.map(h => {
    const progressPercent = Math.min(100, (h.currentTime / (h.duration || 1)) * 100);
    const subLabel = formatTime(h.currentTime);
    return `
      <div class="media-card" data-id="${h.id}">
        <div class="poster-wrapper">
          <img class="poster-img" src="${h.poster_url || '/static/placeholder.jpg'}" alt="${escapeHtml(h.title)}" onerror="this.src='https://placehold.co/300x450/151a27/9da8b6?text=No+Poster'">
          <button class="history-remove-btn" data-id="${h.id}" title="Remove from Watch History" aria-label="Remove from Watch History">
            <i class="fa-solid fa-xmark"></i>
          </button>
          <div class="card-play-overlay">
            <div class="card-play-btn"><i class="fa-solid fa-play"></i></div>
          </div>
          <div class="card-watch-progress">
            <div class="card-watch-progress-filled" style="width: ${progressPercent}%;"></div>
          </div>
        </div>
        <div class="card-info">
          <h4 class="card-title">${escapeHtml(h.title)}</h4>
          <div class="card-meta">
            <span>${subLabel}</span>
            <span><i class="fa-solid fa-clock"></i> ${formatTime(h.duration - h.currentTime)} left</span>
          </div>
        </div>
      </div>
    `;
  }).join('');

  DOM.continueWatchingGrid.querySelectorAll('.media-card').forEach(card => {
    const id = card.getAttribute('data-id');
    const removeBtn = card.querySelector('.history-remove-btn');
    let longPressTimer = null;
    let longPressTriggered = false;
    let touchStartX = 0;
    let touchStartY = 0;

    if (removeBtn) {
      removeBtn.addEventListener('click', (e) => {
        e.stopPropagation();
        e.preventDefault();
        removeHistoryItem(id);
      });
    }

    // Mobile press-and-hold (long press) to reveal X delete button
    card.addEventListener('touchstart', (e) => {
      if (e.target.closest('.history-remove-btn')) return;
      longPressTriggered = false;
      if (e.touches && e.touches[0]) {
        touchStartX = e.touches[0].clientX;
        touchStartY = e.touches[0].clientY;
      }
      longPressTimer = setTimeout(() => {
        longPressTriggered = true;
        document.querySelectorAll('#continueWatchingGrid .media-card.show-remove').forEach(c => {
          if (c !== card) c.classList.remove('show-remove');
        });
        card.classList.add('show-remove');
        if (navigator.vibrate) navigator.vibrate(30);
        showToast('Tap × to remove from history');
      }, 450);
    }, { passive: true });

    card.addEventListener('touchmove', (e) => {
      if (!longPressTimer || !e.touches || !e.touches[0]) return;
      const dx = Math.abs(e.touches[0].clientX - touchStartX);
      const dy = Math.abs(e.touches[0].clientY - touchStartY);
      if (dx > 10 || dy > 10) {
        clearTimeout(longPressTimer);
        longPressTimer = null;
      }
    }, { passive: true });

    const cancelLongPress = () => {
      if (longPressTimer) {
        clearTimeout(longPressTimer);
        longPressTimer = null;
      }
    };
    card.addEventListener('touchend', cancelLongPress);
    card.addEventListener('touchcancel', cancelLongPress);
    card.addEventListener('contextmenu', (e) => {
      if (window.innerWidth <= 768) e.preventDefault();
    });

    card.addEventListener('click', (e) => {
      if (e.target.closest('.history-remove-btn')) return;
      if (longPressTriggered) {
        longPressTriggered = false;
        e.preventDefault();
        return;
      }
      if (card.classList.contains('show-remove')) {
        card.classList.remove('show-remove');
        return;
      }
      openDetails(id, true);
    });
  });
}

function removeHistoryItem(id) {
  const target = state.watchHistory.find(h => String(h.id) === String(id));
  state.watchHistory = state.watchHistory.filter(h => String(h.id) !== String(id));
  localStorage.setItem('room206_history', JSON.stringify(state.watchHistory));
  localStorage.setItem('movietap_history', JSON.stringify(state.watchHistory));
  renderContinueWatching();
  if (target) {
    showToast(`Removed "${target.title}" from Watch History`);
  }
}

function clearHistory() {
  if (confirm("Clear your watch history?")) {
    state.watchHistory = [];
    localStorage.removeItem('room206_history');
    localStorage.removeItem('movietap_history');
    localStorage.removeItem('moviebox_history');
    renderContinueWatching();
    showToast("Watch history cleared");
  }
}

function clearWatchlist() {
  if (confirm("Clear all items from your watchlist?")) {
    state.watchlist = [];
    localStorage.removeItem('movietap_watchlist');
    localStorage.removeItem('moviebox_watchlist');
    updateWatchlistBadge();
    renderWatchlistView();
    showToast("Watchlist cleared");
  }
}

function renderWatchlistView() {
  if (state.watchlist.length === 0) {
    DOM.watchlistGrid.innerHTML = `
      <div class="empty-state">
        <i class="fa-regular fa-bookmark empty-icon"></i>
        <h3>Your watchlist is empty</h3>
        <p>Save movies you want to watch later by clicking the bookmark icon.</p>
      </div>
    `;
  } else {
    renderGrid(DOM.watchlistGrid, state.watchlist);
  }
}

// ----------------- Utilities -----------------
function formatTime(seconds) {
  if (isNaN(seconds) || seconds < 0) return '00:00';
  const hrs = Math.floor(seconds / 3600);
  const mins = Math.floor((seconds % 3600) / 60);
  const secs = Math.floor(seconds % 60);
  if (hrs > 0) {
    return `${hrs}:${mins < 10 ? '0' : ''}${mins}:${secs < 10 ? '0' : ''}${secs}`;
  }
  return `${mins < 10 ? '0' : ''}${mins}:${secs < 10 ? '0' : ''}${secs}`;
}

function escapeHtml(str) {
  if (!str) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

let toastTimer = null;
function showToast(message) {
  DOM.toast.textContent = message;
  DOM.toast.classList.add('active');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    DOM.toast.classList.remove('active');
  }, 3200);
}
