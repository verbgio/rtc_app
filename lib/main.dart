import 'preferiti_store.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:http/http.dart' as http;
import 'package:webfeed/webfeed.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'position_store.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:audio_session/audio_session.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

// ============ CONFIGURAZIONE ============
const String STREAM_URL = 'https://nr12.newradio.it/stream/8744'; // <-- il tuo URL streaming reale
const String RADIO_NAME = 'RTC';

const Color BRAND_BLUE = Color(0xFF00679c);
const Color BRAND_LIGHT_BLUE = Color.fromARGB(255, 246, 247, 248);

final AudioPlayer appPlayer = AudioPlayer();
late RtcAudioHandler audioHandler;

class RtcAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player;

  RtcAudioHandler(this._player) {
    _player.playbackEventStream.map(_stato).pipe(playbackState);
  }

    PlaybackState _stato(PlaybackEvent event) {
    final isLive = mediaItem.value?.id == 'live';

    return PlaybackState(
      controls: [
        if (_player.playing) MediaControl.pause else MediaControl.play,
      ],
      // Se è la diretta, niente azioni di seek (niente barra di scorrimento)
      systemActions: isLive
          ? const {}
          : const {
              MediaAction.seek,
              MediaAction.seekForward,
              MediaAction.seekBackward,
            },
      androidCompactActionIndices: const [0],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: _player.playing,
      // Se è la diretta, inviamo posizione zero per nascondere i tempi vuoti
      updatePosition: isLive ? Duration.zero : _player.position,
      bufferedPosition: isLive ? Duration.zero : _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }

  @override
  Future<void> play() async {
    // Dalla notifica, la diretta riparte dal vivo e non da audio vecchio
    if (mediaItem.value?.id == 'live' && !_player.playing) {
      await _player.stop();
      await _player.setAudioSource(AudioSource.uri(Uri.parse(STREAM_URL)));
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  // Lo "stop" diventa una semplice pausa: la notifica resta attiva
  @override
  Future<void> stop() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);
}

// ========================================

// ... altri import ...

Future<Uri> getLogoUri() async {
  final byteData = await rootBundle.load('assets/logo.png');
  final buffer = byteData.buffer;
  final tempDir = await getTemporaryDirectory();
  final file = File('${tempDir.path}/rtc_logo.png');
  await file.writeAsBytes(buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
  return file.uri;
}
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  audioHandler = await AudioService.init<RtcAudioHandler>(
    builder: () => RtcAudioHandler(appPlayer),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'it.rtc.app.channel.audio',
      androidNotificationChannelName: 'Riproduzione RTC',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  runApp(const RtcApp());
}

class RtcApp extends StatelessWidget {
  const RtcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '$RADIO_NAME App',
      debugShowCheckedModeBanner: false,
            theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: BRAND_BLUE,
          primary: BRAND_BLUE,
          secondary: BRAND_LIGHT_BLUE,
        ),
        useMaterial3: true,
        // Applica il font Garamond a tutta l'app
        fontFamily: 'Garamond',
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontFamily: 'Garamond'),
          displayMedium: TextStyle(fontFamily: 'Garamond'),
          displaySmall: TextStyle(fontFamily: 'Garamond'),
          headlineLarge: TextStyle(fontFamily: 'Garamond'),
          headlineMedium: TextStyle(fontFamily: 'Garamond'),
          headlineSmall: TextStyle(fontFamily: 'Garamond'),
          titleLarge: TextStyle(fontFamily: 'Garamond'),
          titleMedium: TextStyle(fontFamily: 'Garamond'),
          titleSmall: TextStyle(fontFamily: 'Garamond'),
          bodyLarge: TextStyle(fontFamily: 'Garamond'),
          bodyMedium: TextStyle(fontFamily: 'Garamond'),
          bodySmall: TextStyle(fontFamily: 'Garamond'),
          labelLarge: TextStyle(fontFamily: 'Garamond'),
          labelMedium: TextStyle(fontFamily: 'Garamond'),
          labelSmall: TextStyle(fontFamily: 'Garamond'),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: BRAND_BLUE,
          foregroundColor: Colors.white,
          centerTitle: true,
          toolbarHeight: 40,
          titleTextStyle: TextStyle(
            fontFamily: 'Garamond',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: BRAND_BLUE.withValues(alpha: 0.15),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 12,
              color: BRAND_BLUE,
              fontFamily: 'Garamond',
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: BRAND_BLUE);
            }
            return const IconThemeData(color: Colors.grey);
          }),
        ),
      ),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: const TextScaler.linear(1.0), // Blocca lo scaling del testo
          ),
          child: child!,
        );
      },
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  final _player = appPlayer;
  final _positionStore = PositionStore();
  String? _currentEpisodeUrl;
    Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    // Salva la posizione ogni 5 secondi durante la riproduzione
    _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _saveCurrentPosition();
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _saveCurrentPosition();
    _player.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentPosition() async {
    final url = _currentEpisodeUrl;
    if (url == null) return;
    final pos = _player.position;
    if (pos > Duration.zero) {
      await _positionStore.savePosition(url, pos, _player.duration);
    }
  }
  
     Future<void> _toggleLive() async {
    final isLiveCurrent = _currentEpisodeUrl == null;
    if (isLiveCurrent && _player.playing) {
      await _player.pause();
    } else {
      _currentEpisodeUrl = null;
      await _player.stop();

      final logoUri = await getLogoUri();

      audioHandler.mediaItem.add(MediaItem(
        id: 'live',
        title: 'Rete Toscana Classica in diretta', // <-- Titolo modificato
        artist: '', // <-- Artista svuotato
        artUri: logoUri,
        extras: {'isLiveStream': true},
      ));
      await _player.setAudioSource(AudioSource.uri(Uri.parse(STREAM_URL)));
      _player.play();
    }
    setState(() {});
  }

  Future<void> _playEpisode(Map<String, String> e) async {
    final url = e['url']!;
    final isSame = _currentEpisodeUrl == url;

    if (!isSame) {
      // Salva la posizione dell'episodio precedente prima di cambiare
      await _saveCurrentPosition();

      _currentEpisodeUrl = url;
      await _player.stop();
            final item = MediaItem(
        id: url,
        title: e['titolo'] ?? 'Episodio',
        artist: RADIO_NAME,
        artUri: (e['immagine']?.isNotEmpty ?? false)
            ? Uri.parse(e['immagine']!)
            : null,
      );
      audioHandler.mediaItem.add(item);
      final duration =
          await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
      audioHandler.mediaItem.add(item.copyWith(duration: duration));

      // Riprendi dalla posizione salvata, se sensata
      final saved = await _positionStore.getPosition(url);
      final total = _player.duration;
      if (saved != null && total != null) {
        final remaining = total - saved;
        // Riprendi solo se sei oltre 5s e mancano più di 30s alla fine
        if (saved > const Duration(seconds: 5) &&
            remaining > const Duration(seconds: 30)) {
          await _player.seek(saved);
        }
      }

      _player.play();
      setState(() {});
    }

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerPage(
          player: _player,
          titolo: e['titolo'] ?? 'Episodio',
          descrizione: e['descrizione'] ?? '',
          immagine: e['immagine'],
          episodeUrl: url,
          positionStore: _positionStore,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      LivePage(
        player: _player,
        isLive: _currentEpisodeUrl == null,
        onToggle: _toggleLive,
      ),
      PodcastPage(
        player: _player,
        currentUrl: _currentEpisodeUrl,
        onPlayEpisode: _playEpisode,
      ),
    ];

    return Scaffold(
      appBar: AppBar(),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.radio), label: 'Live'),
          NavigationDestination(icon: Icon(Icons.podcasts), label: 'Podcast'),
       ],
      ),
    );
  }
}

// ---------- PAGINA LIVE ----------
class LivePage extends StatelessWidget {
  final AudioPlayer player;
  final bool isLive;
  final Future<void> Function() onToggle;

  const LivePage({
    super.key,
    required this.player,
    required this.isLive,
    required this.onToggle,
  });

  // Funzione per aprire i link esterni
  Future<void> _launchURL(BuildContext context, String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile aprire il link: $url')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // --- HEADER FISSO ---
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Rete Toscana Classica',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Garamond',
                  fontWeight: FontWeight.bold,
                  fontSize: 34,
                  color: BRAND_BLUE,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'in diretta',
                style: TextStyle(
                  fontFamily: 'Garamond',
                  fontStyle: FontStyle.italic,
                  fontSize: 22,
                  color: Colors.grey[700],
                ),
              ),
            ],
          ),
        ),

        // --- DIVISORE ORIZZONTALE BLU ---
        const Divider(
          color: BRAND_BLUE,
          thickness: 1.5,
          height: 1,
        ),

        // --- CONTENUTO CENTRALE (Logo e Play) ---
        Expanded(
          child: StreamBuilder<PlayerState>(
            stream: player.playerStateStream,
            builder: (context, snapshot) {
              final state = snapshot.data;
              final playing = isLive && (state?.playing ?? false);
              final loading = isLive &&
                  !playing &&
                  (state?.processingState == ProcessingState.loading ||
                      state?.processingState == ProcessingState.buffering);

              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      width: 200,
                      height: 200,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 48),
                    if (loading)
                      const CircularProgressIndicator(color: BRAND_BLUE)
                    else
                      IconButton.filled(
                        iconSize: 64,
                        style: IconButton.styleFrom(backgroundColor: BRAND_BLUE),
                        onPressed: onToggle,
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                      ),
                  ],
                ),
              );
            },
          ),
        ),

        // --- FOOTER CON I LINK UTILI ---
        Padding(
          padding: const EdgeInsets.only(bottom: 24, top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
                            // Palinsesto (icona calendario settimanale)
              IconButton(
                icon: const FaIcon(
                  FontAwesomeIcons.calendarWeek,
                  color: BRAND_BLUE,
                ),
                tooltip: 'Palinsesto',
                onPressed: () => _launchURL(
                    context, 'https://www.retetoscanaclassica.it/palinsesto/'),
              ),
              const SizedBox(width: 16),
              IconButton(
                icon: const Icon(Icons.language, color: BRAND_BLUE),
                tooltip: 'Sito ufficiale',
                onPressed: () =>
                    _launchURL(context, 'https://www.retetoscanaclassica.it/'),
              ),
              const SizedBox(width: 16),
                           // Facebook (logo ufficiale)
              IconButton(
                icon: const FaIcon(FontAwesomeIcons.facebook, color: BRAND_BLUE),
                tooltip: 'Facebook',
                onPressed: () => _launchURL(context,
                    'https://www.facebook.com/www.retetoscanaclassica.it'),
              ),
              const SizedBox(width: 16),
              // Instagram (logo ufficiale)
              IconButton(
                icon: const FaIcon(FontAwesomeIcons.instagram, color: BRAND_BLUE),
                tooltip: 'Instagram',
                onPressed: () => _launchURL(context,
                    'https://www.instagram.com/retetoscanaclassica/'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
// ---------- PAGINA PODCAST (LISTA PROGRAMMI CON COPERTINE) ----------
class PodcastPage extends StatefulWidget {
  final AudioPlayer player;
  final String? currentUrl;
  final Future<void> Function(Map<String, String>) onPlayEpisode;

  const PodcastPage({
    super.key,
    required this.player,
    required this.currentUrl,
    required this.onPlayEpisode,
  });

  @override
  State<PodcastPage> createState() => _PodcastPageState();
}

class _PodcastPageState extends State<PodcastPage> {
  late Future<List<_ProgrammaConCopertina>> _programmiFuture;

  final _preferitiStore = PreferitiStore();
  Set<String> _preferiti = {};

  bool _isSearchVisible = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _programmiFuture = _caricaProgrammi();
    _caricaPreferiti();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _caricaPreferiti() async {
    final p = await _preferitiStore.leggiPreferiti();
    if (mounted) setState(() => _preferiti = p);
  }

  Future<void> _togglePreferito(String feedUrl) async {
    await _preferitiStore.togglePreferito(feedUrl);
    await _caricaPreferiti();
  }

  Future<List<_ProgrammaConCopertina>> _caricaProgrammi() async {
    final response = await http.get(
      Uri.parse(
          'https://www.retetoscanaclassica.it/wp-json/wp/v2/series?per_page=100'),
      headers: {'User-Agent': 'RTCApp/1.0'},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
          "Impossibile caricare l'elenco dei programmi (${response.statusCode})");
    }

    final List data = jsonDecode(response.body);
    final result = data.map((s) {
      final slug = s['slug'] as String;
      return _ProgrammaConCopertina(
        titolo: _decodeHtmlEntities(s['name'] as String? ?? slug),
        feedUrl: 'https://www.retetoscanaclassica.it/feed/podcast/$slug',
      );
    }).toList();

    result.sort(
        (a, b) => a.titolo.toLowerCase().compareTo(b.titolo.toLowerCase()));
    return result;
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&#8217;', '’')
        .replaceAll('&#8216;', '‘')
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
  }

  Future<void> _ricarica() async {
    _coverCache.clear();
    setState(() {
      _programmiFuture = _caricaProgrammi();
    });
    await _programmiFuture;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ProgrammaConCopertina>>(
      future: _programmiFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: BRAND_BLUE),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    'Errore nel caricamento dei programmi.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _ricarica,
                    child: const Text('Riprova'),
                  ),
                ],
              ),
            ),
          );
        }

        final programmi = snapshot.data ?? [];

        if (programmi.isEmpty) {
          return const Center(child: Text('Nessun programma disponibile'));
        }

        // Filtra in base alla ricerca
        final programmiFiltrati = programmi.where((p) {
          return p.titolo.toLowerCase().contains(_searchQuery.toLowerCase());
        }).toList();

        // Filtra i preferiti
        final preferiti = programmiFiltrati
            .where((p) => _preferiti.contains(p.feedUrl))
            .toList();

        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              // --- HEADER ---
              Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'I podcast di',
                          style: TextStyle(
                            fontFamily: 'Garamond',
                            fontStyle: FontStyle.italic,
                            fontSize: 22,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Rete Toscana Classica',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Garamond',
                            fontWeight: FontWeight.bold,
                            fontSize: 34,
                            color: BRAND_BLUE,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton(
                      icon: Icon(
                        _isSearchVisible ? Icons.close : Icons.search,
                        color: BRAND_BLUE,
                      ),
                      onPressed: () {
                        setState(() {
                          _isSearchVisible = !_isSearchVisible;
                          if (!_isSearchVisible) {
                            _searchController.clear();
                            _searchQuery = '';
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),

              // --- DIVISORE ---
              const Divider(color: BRAND_BLUE, thickness: 1.5, height: 1),

              // --- BARRA DI RICERCA ---
              if (_isSearchVisible)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (value) {
                      setState(() => _searchQuery = value);
                    },
                    decoration: InputDecoration(
                      hintText: 'Cerca un programma...',
                      hintStyle:
                          TextStyle(color: Colors.grey[500], fontSize: 15),
                      prefixIcon: const Icon(Icons.search, color: BRAND_BLUE),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear,
                                  color: BRAND_BLUE),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.grey[100],
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                            color: BRAND_BLUE, width: 1.5),
                      ),
                    ),
                  ),
                ),

              // --- TAB BAR ---
              const TabBar(
                labelColor: BRAND_BLUE,
                unselectedLabelColor: Colors.grey,
                indicatorColor: BRAND_BLUE,
                tabs: [
                  Tab(text: 'Tutti'),
                  Tab(text: 'Preferiti'),
                ],
              ),

              // --- CONTENUTO DELLE TAB ---
              Expanded(
                child: TabBarView(
                  children: [
                    // TAB 1: TUTTI
                    _buildLista(
                      programmiFiltrati,
                      mostraVuoto: 'Nessun programma trovato',
                    ),
                    // TAB 2: PREFERITI
                    _buildLista(
                      preferiti,
                      mostraVuoto:
                          'Nessun podcast tra i preferiti.\nTocca il cuore su un programma per aggiungerlo.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLista(
    List<_ProgrammaConCopertina> lista, {
    required String mostraVuoto,
  }) {
    if (lista.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            mostraVuoto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 15),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _ricarica,
      color: BRAND_BLUE,
      child: ListView.separated(
        itemCount: lista.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final p = lista[i];
          return ListTile(
            leading: _CopertinaProgramma(feedUrl: p.feedUrl),
            title: Text(
              p.titolo,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: BRAND_BLUE,
              ),
            ),
            subtitle: const Text('Apri gli episodi'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    _preferiti.contains(p.feedUrl)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: BRAND_BLUE,
                  ),
                  tooltip: _preferiti.contains(p.feedUrl)
                      ? 'Rimuovi dai preferiti'
                      : 'Aggiungi ai preferiti',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => _togglePreferito(p.feedUrl),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProgrammaPage(
                    titolo: p.titolo,
                    feedUrl: p.feedUrl,
                    player: widget.player,
                    currentUrl: widget.currentUrl,
                    onPlayEpisode: widget.onPlayEpisode,
                  ),
                ),
              );
              await _caricaPreferiti();
            },
          );
        },
      ),
    );
  }
}

final Map<String, String?> _coverCache = {};

String? _estraiCopertina(String xml) {
  final itunes = RegExp(r'<itunes:image[^>]*href="([^"]+)"').firstMatch(xml);
  if (itunes != null) return itunes.group(1)!.replaceAll('&amp;', '&');
  final img = RegExp(
    r'<image>(?:(?!</image>)[\s\S])*?<url>\s*(?:<!\[CDATA\[)?\s*([^<\s\]]+)\s*(?:\]\]>)?\s*</url>',
  ).firstMatch(xml);
  return img?.group(1)?.replaceAll('&amp;', '&');
}

/// Legge solo l'inizio del feed (la copertina sta prima degli episodi).
Future<String?> _caricaCopertina(String feedUrl) async {
  if (_coverCache.containsKey(feedUrl)) return _coverCache[feedUrl];
  final client = http.Client();
  try {
    final request = http.Request('GET', Uri.parse(feedUrl))
      ..headers['User-Agent'] = 'RTCApp/1.0'
      ..headers['Accept'] = 'application/rss+xml, application/xml, text/xml';
    final response =
        await client.send(request).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;

    final buffer = StringBuffer();
    await for (final chunk
        in response.stream.transform(const Utf8Decoder(allowMalformed: true))) {
      buffer.write(chunk);
      final testo = buffer.toString();
      final fineHead = testo.indexOf('<item');
      final head = fineHead == -1 ? testo : testo.substring(0, fineHead);
      final url = _estraiCopertina(head);
      if (url != null || fineHead != -1 || buffer.length > 60000) {
        _coverCache[feedUrl] = url;
        return url;
      }
    }
    _coverCache[feedUrl] = null;
    return null;
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

class _CopertinaProgramma extends StatefulWidget {
  final String feedUrl;
  const _CopertinaProgramma({required this.feedUrl});

  @override
  State<_CopertinaProgramma> createState() => _CopertinaProgrammaState();
}

class _CopertinaProgrammaState extends State<_CopertinaProgramma> {
  late final Future<String?> _future;

  @override
  void initState() {
    super.initState();
    _future = _caricaCopertina(widget.feedUrl);
  }

  Widget _segnaposto({bool icona = false}) => Container(
        width: 56,
        height: 56,
        color: BRAND_BLUE.withValues(alpha: 0.1),
        child: icona ? const Icon(Icons.podcasts, color: BRAND_BLUE) : null,
      );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FutureBuilder<String?>(
        future: _future,
        initialData: _coverCache[widget.feedUrl],
        builder: (context, snap) {
          final url = snap.data;
          if (url == null) {
            return _segnaposto(
                icona: snap.connectionState == ConnectionState.done);
          }
          return CachedNetworkImage(
            imageUrl: url,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            memCacheWidth: 168,
            memCacheHeight: 168,
            fadeInDuration: const Duration(milliseconds: 150),
            placeholder: (_, _) => _segnaposto(),
            errorWidget: (_, _, _) => _segnaposto(icona: true),
          );
        },
      ),
    );
  }
}

class _ProgrammaConCopertina {
  final String titolo;
  final String feedUrl;
  

  _ProgrammaConCopertina({
    required this.titolo,
    required this.feedUrl,
  });
}

// ---------- PAGINA EPISODI DI UN PROGRAMMA ----------
class ProgrammaPage extends StatefulWidget {
  final String titolo;
  final String feedUrl;
  final AudioPlayer player;
  final String? currentUrl;
  final Future<void> Function(Map<String, String>) onPlayEpisode;

  const ProgrammaPage({
    super.key,
    required this.titolo,
    required this.feedUrl,
    required this.player,
    required this.currentUrl,
    required this.onPlayEpisode,
  });

  @override
  State<ProgrammaPage> createState() => _ProgrammaPageState();
}

class _FeedData {
  final String titolo;
  final String descrizione;
  final String? immagine;
  final List<Map<String, String>> episodi;

  _FeedData({
    required this.titolo,
    required this.descrizione,
    required this.immagine,
    required this.episodi,
  });
}

class _ProgrammaPageState extends State<ProgrammaPage> {
  late Future<_FeedData> _feedFuture;
  final Set<String> _descrizioniEsparse = {};
  bool _descrizioneCanaleEspansa = false;

  final _preferitiStore = PreferitiStore();
  bool _isPreferito = false;

  @override
  void initState() {
    super.initState();
    _feedFuture = _caricaFeed(widget.feedUrl);
     _caricaPreferito();
  }
  Future<void> _caricaPreferito() async {
    final p = await _preferitiStore.isPreferito(widget.feedUrl);
    if (mounted) setState(() => _isPreferito = p);
  }

  Future<void> _togglePreferito() async {
    final nuovoStato = await _preferitiStore.togglePreferito(widget.feedUrl);
    if (mounted) setState(() => _isPreferito = nuovoStato);
  }

  Future<_FeedData> _caricaFeed(String feedUrl) async {
    final response = await http.get(
      Uri.parse(feedUrl),
      headers: {
        'User-Agent': 'RTCApp/1.0 (+https://www.retetoscanaclassica.it)',
        'Accept': 'application/rss+xml, application/xml, text/xml',
      },
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Impossibile caricare il feed (${response.statusCode})');
    }

    final feed = RssFeed.parse(response.body);
    final imageCanale =
        feed.image?.url ?? feed.itunes?.image?.href ?? '';
    final items = feed.items ?? <RssItem>[];

    final episodi = items.map<Map<String, String>>((item) {
      final enclosure = item.enclosure?.url;
      final immagineEpisodio = item.itunes?.image?.href ?? imageCanale;
      return {
        'titolo': item.title ?? 'Senza titolo',
        'descrizione': _pulisciDescrizione(item.description ?? ''),
        'url': enclosure ?? '',
        'immagine': immagineEpisodio,
        'data': item.pubDate?.toString() ?? '',
      };
    }).where((e) => e['url']!.isNotEmpty).toList();

    return _FeedData(
      titolo: feed.title ?? widget.titolo,
      descrizione: _pulisciDescrizione(feed.description ?? ''),
      immagine: imageCanale.isEmpty ? null : imageCanale,
      episodi: episodi,
    );
  }

  String _pulisciDescrizione(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&egrave;', 'è')
        .replaceAll('&agrave;', 'à')
        .replaceAll('&igrave;', 'ì')
        .replaceAll('&ograve;', 'ò')
        .replaceAll('&ugrave;', 'ù')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _ricarica() async {
    setState(() {
      _feedFuture = _caricaFeed(widget.feedUrl);
    });
    await _feedFuture;
  }

    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titolo),
        actions: [
          IconButton(
            icon: Icon(
              _isPreferito ? Icons.favorite : Icons.favorite_border,
            ),
            onPressed: _togglePreferito,
            tooltip: _isPreferito
                ? 'Rimuovi dai preferiti'
                : 'Aggiungi ai preferiti',
          ),
        ],
      ),
      body: FutureBuilder<_FeedData>(
        future: _feedFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: BRAND_BLUE),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 12),
                    Text(
                      'Errore nel caricamento degli episodi.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _ricarica,
                      child: const Text('Riprova'),
                    ),
                  ],
                ),
              ),
            );
          }

          final feed = snapshot.data!;
          if (feed.episodi.isEmpty) {
            return const Center(child: Text('Nessun episodio disponibile'));
          }

          return RefreshIndicator(
            onRefresh: _ricarica,
            color: BRAND_BLUE,
            child: ListView(
              children: [
                _headerCanale(feed),
                const Divider(height: 1),
                ...feed.episodi.map((e) => _episodioTile(e)),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _headerCanale(_FeedData feed) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: (feed.immagine != null)
                    ? CachedNetworkImage(
                        imageUrl: feed.immagine!,
                        memCacheWidth: 288,
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(
                          width: 96,
                          height: 96,
                          color: BRAND_BLUE.withValues(alpha: 0.1),
                        ),
                        errorWidget: (_, _, _) => Container(
                          width: 96,
                          height: 96,
                          color: BRAND_BLUE.withValues(alpha: 0.1),
                          child: const Icon(Icons.podcasts,
                              color: BRAND_BLUE),
                        ),
                      )
                    : Container(
                        width: 96,
                        height: 96,
                        color: BRAND_BLUE.withValues(alpha: 0.1),
                        child: const Icon(Icons.podcasts,
                            size: 48, color: BRAND_BLUE),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feed.titolo,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: BRAND_BLUE,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${feed.episodi.length} episodi',
                      style: TextStyle(
                          color: Colors.grey[600], fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (feed.descrizione.isNotEmpty) ...[
            const SizedBox(height: 12),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _descrizioneCanaleEspansa
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: Text(
                feed.descrizione,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              secondChild: Text(
                feed.descrizione,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () {
                setState(() {
                  _descrizioneCanaleEspansa = !_descrizioneCanaleEspansa;
                });
              },
              child: Text(
                _descrizioneCanaleEspansa ? 'Mostra meno' : 'Leggi tutto',
                style: const TextStyle(
                  color: BRAND_BLUE,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _episodioTile(Map<String, String> e) {
    return StreamBuilder<PlayerState>(
      stream: widget.player.playerStateStream,
      builder: (context, ps) {
        final playing = ps.data?.playing ?? false;
        final processing = ps.data?.processingState;
        final isCurrent = widget.currentUrl == e['url'];
        final isPlaying = isCurrent && playing;
        final isLoading = isCurrent &&
            (processing == ProcessingState.loading ||
                processing == ProcessingState.buffering);
        final isExpanded = _descrizioniEsparse.contains(e['url']);

        return InkWell(
          onTap: () => widget.onPlayEpisode(e),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: (e['immagine']!.isEmpty)
                            ? Container(
                                width: 64,
                                height: 64,
                                color: BRAND_BLUE.withValues(alpha: 0.1),
                                child: const Icon(Icons.podcasts,
                                    color: BRAND_BLUE),
                              )
                            : CachedNetworkImage(
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                imageUrl: e['immagine']!,
                                memCacheWidth: 192,
                                placeholder: (_, _) => Container(
                                  width: 64,
                                  height: 64,
                                  color:
                                      BRAND_BLUE.withValues(alpha: 0.1),
                                ),
                                errorWidget: (_, _, _) => Container(
                                  width: 64,
                                  height: 64,
                                  color:
                                      BRAND_BLUE.withValues(alpha: 0.1),
                                  child: const Icon(Icons.podcasts,
                                      color: BRAND_BLUE),
                                ),
                              ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: isLoading
                            ? const Padding(
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: Colors.white,
                                size: 22,
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e['titolo']!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.w600,
                          color: BRAND_BLUE,
                          fontSize: 14,
                        ),
                      ),
                      if (e['descrizione']!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          e['descrizione']!,
                          maxLines: isExpanded ? null : 2,
                          overflow: isExpanded
                              ? null
                              : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: Colors.grey[700],
                          ),
                        ),
                        if (e['descrizione']!.length > 120)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isExpanded) {
                                  _descrizioniEsparse.remove(e['url']);
                                } else {
                                  _descrizioniEsparse.add(e['url']!);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                isExpanded
                                    ? 'Mostra meno'
                                    : 'Leggi tutto',
                                style: const TextStyle(
                                  color: BRAND_BLUE,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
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

// ---------- PAGINA DI RIPRODUZIONE EPISODIO ----------
class PlayerPage extends StatefulWidget {
  final AudioPlayer player;
  final String titolo;
  final String descrizione;
  final String? immagine;
  final String episodeUrl;
  final PositionStore positionStore;

  const PlayerPage({
    super.key,
    required this.player,
    required this.titolo,
    required this.descrizione,
    required this.immagine,
    required this.episodeUrl,
    required this.positionStore,
  });

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  StreamSubscription<ProcessingState>? _stateSub;
  bool _descrizioneEspansa = false;

  @override
  void initState() {
    super.initState();
    _stateSub = widget.player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        widget.positionStore.clear(widget.episodeUrl);
        widget.player.seek(Duration.zero);
        widget.player.pause();
      }
    });
  }

  @override
  void dispose() {
    final pos = widget.player.position;
    if (pos > Duration.zero) {
      widget.positionStore.savePosition(
        widget.episodeUrl,
        pos,
        widget.player.duration,
      );
    }
    _stateSub?.cancel();
    super.dispose();
  }

  void _seekRelative(int seconds) {
    final pos = widget.player.position + Duration(seconds: seconds);
    final dur = widget.player.duration ?? Duration.zero;
    Duration clamped;
    if (pos < Duration.zero) {
      clamped = Duration.zero;
    } else if (dur > Duration.zero && pos > dur) {
      clamped = dur;
    } else {
      clamped = pos;
    }
    widget.player.seek(clamped);
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '${h.toString().padLeft(2, '0')}:$m:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('In riproduzione'),
        // --- AGGIUNGI QUESTO ACTIONS PER IL TASTO CONDIVIDI ---
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Condividi episodio',
            onPressed: () {
              final url = widget.episodeUrl;
              final titolo = widget.titolo;
              final testoCondivisione =
                  'Ascolta "$titolo" su Rete Toscana Classica:\n$url';

              SharePlus.instance.share(
                ShareParams(
                  text: testoCondivisione,
                  subject: titolo,
                ),
              );
            },
          ),
        ],
        // -------------------------------------------------------
      ),
      body: Column(
        children: [
          // ===== PARTE SUPERIORE SCROLLABILE =====
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: (widget.immagine != null &&
                            widget.immagine!.isNotEmpty)
                        ? CachedNetworkImage(
                            imageUrl: widget.immagine!,
                            memCacheWidth: 660,
                            width: 220,
                            height: 220,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              width: 220,
                              height: 220,
                              color: BRAND_BLUE.withValues(alpha: 0.1),
                            ),
                            errorWidget: (_, _, _) => Container(
                              width: 220,
                              height: 220,
                              color: BRAND_BLUE.withValues(alpha: 0.1),
                              child: const Icon(Icons.podcasts,
                                  size: 80, color: BRAND_BLUE),
                            ),
                          )
                        : Container(
                            width: 220,
                            height: 220,
                            color: BRAND_BLUE.withValues(alpha: 0.1),
                            child: const Icon(Icons.podcasts,
                                size: 80, color: BRAND_BLUE),
                          ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.titolo,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: BRAND_BLUE,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  if (widget.descrizione.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 200),
                      crossFadeState: _descrizioneEspansa
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: Text(
                        widget.descrizione,
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      secondChild: Text(
                        widget.descrizione,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                    if (widget.descrizione.length > 180)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _descrizioneEspansa = !_descrizioneEspansa;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _descrizioneEspansa
                                ? 'Mostra meno'
                                : 'Leggi tutto',
                            style: const TextStyle(
                              color: BRAND_BLUE,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),

          // ===== CONTROLLI FISSI IN BASSO =====
          Container(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreamBuilder<Duration>(
                  stream: widget.player.positionStream,
                  builder: (context, posSnap) {
                    final position = posSnap.data ?? Duration.zero;
                    return StreamBuilder<Duration?>(
                      stream: widget.player.durationStream,
                      builder: (context, durSnap) {
                        final duration = durSnap.data ?? Duration.zero;
                        final maxMs = duration.inMilliseconds.toDouble();
                        final valueMs = position.inMilliseconds
                            .toDouble()
                            .clamp(0.0, maxMs > 0 ? maxMs : 1.0);
                        return Column(
                          children: [
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: BRAND_BLUE,
                                thumbColor: BRAND_BLUE,
                                inactiveTrackColor:
                                    BRAND_BLUE.withValues(alpha: 0.2),
                                overlayColor:
                                    BRAND_BLUE.withValues(alpha: 0.15),
                              ),
                              child: Slider(
                                value: valueMs.toDouble(),
                                max: maxMs > 0 ? maxMs : 1,
                                onChanged: (v) {
                                  widget.player.seek(
                                      Duration(milliseconds: v.toInt()));
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(_fmt(position),
                                      style: const TextStyle(
                                          color: BRAND_BLUE,
                                          fontSize: 12)),
                                  Text(_fmt(duration),
                                      style: const TextStyle(
                                          color: BRAND_BLUE,
                                          fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      iconSize: 40,
                      color: BRAND_BLUE,
                      onPressed: () => _seekRelative(-10),
                      icon: const Icon(Icons.replay_10),
                    ),
                    StreamBuilder<PlayerState>(
                      stream: widget.player.playerStateStream,
                      builder: (context, snap) {
                        final state = snap.data;
                        final playing = state?.playing ?? false;
                        final loading = !playing &&
                            (state?.processingState == ProcessingState.loading ||
                                state?.processingState == ProcessingState.buffering);
                        if (loading) {
                          return const SizedBox(
                            width: 64,
                            height: 64,
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                  color: BRAND_BLUE),
                            ),
                          );
                        }
                        return IconButton.filled(
                          iconSize: 64,
                          style: IconButton.styleFrom(
                              backgroundColor: BRAND_BLUE),
                          onPressed: () {
                            if (playing) {
                              widget.player.pause();
                            } else {
                              widget.player.play();
                            }
                          },
                          icon: Icon(
                              playing ? Icons.pause : Icons.play_arrow),
                        );
                      },
                    ),
                    IconButton(
                      iconSize: 40,
                      color: BRAND_BLUE,
                      onPressed: () => _seekRelative(30),
                      icon: const Icon(Icons.forward_30),
                    ),
                  ],
                ),
                // Pulsante "Ricomincia da capo" più compatto
                TextButton.icon(
                  onPressed: () async {
                    await widget.player.seek(Duration.zero);
                    await widget.positionStore.clear(widget.episodeUrl);
                  },
                  icon: const Icon(Icons.restart_alt,
                      color: BRAND_BLUE, size: 18),
                  label: const Text(
                    'Ricomincia da capo',
                    style: TextStyle(color: BRAND_BLUE, fontSize: 12),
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