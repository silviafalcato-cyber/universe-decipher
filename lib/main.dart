import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:path_provider/path_provider.dart';
import 'extras.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() => runApp(const UniverseDecipherApp());

class UniverseDecipherApp extends StatelessWidget {
  const UniverseDecipherApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Universe Decipher',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const Principal(),
      );
}

const sujeitos = [
  'Ele', 'Ela', 'Alguém', 'Ninguém', 'A casa', 'A luz', 'A família',
  'A tua mãe', 'O teu pai', 'A criança', 'O cão', 'A alma', 'O espírito',
  'O anjo', 'A sombra', 'O tempo', 'A voz', 'O teu avô', 'A tua avó',
  'O teu irmão', 'A tua irmã', 'O guardião', 'O mensageiro', 'O vento',
  'A noite', 'A porta', 'O fogo', 'A água', 'A terra', 'O céu', 'A lua',
  'O sol', 'A estrela', 'O amigo', 'A amiga', 'O mestre', 'O viajante',
  'A memória', 'O destino', 'O silêncio', 'O coração', 'O mar', 'A montanha',
  'O caminho',
];
const verbos = [
  'vê', 'quer', 'chama', 'sabe', 'protege', 'espera', 'sente', 'avisa',
  'ouve', 'procura', 'guarda', 'conhece', 'lembra', 'traz', 'leva', 'perdoa',
  'precisa de', 'abre', 'fecha', 'segue', 'pede', 'mostra', 'esconde', 'ama',
  'teme', 'conta', 'vigia', 'acompanha', 'ilumina', 'guia', 'busca',
  'trata de', 'pensa em', 'fala de', 'sonha com', 'volta a', 'fica com',
  'deixa', 'entrega', 'cuida de', 'sabe de', 'vive em', 'sofre com',
  'lembra-se de', 'dá', 'tira', 'aguarda', 'sussurra', 'revela', 'reconhece',
  'sente falta de', 'pede por', 'olha por', 'chora por', 'canta a',
  'reza por', 'teme por', 'abençoa', 'liberta', 'salva', 'encontra',
];
const complementos = [
  'a porta', 'o cão', 'a luz', 'o caminho', 'a verdade', 'hoje', 'aqui',
  'cuidado', 'a casa', 'o nome', 'a mãe', 'o medo', 'a paz', 'o passado',
  'ajuda', 'o silêncio', 'a janela', 'o amor', 'a noite', 'agora',
  'a família', 'o aviso', 'o pai', 'o filho', 'a filha', 'o irmão', 'a irmã',
  'o avô', 'a avó', 'o amigo', 'a casa antiga', 'o jardim', 'a rua',
  'o quarto', 'a cozinha', 'a mesa', 'a cama', 'o relógio', 'o espelho',
  'a chave', 'o livro', 'a carta', 'a foto', 'o fogo', 'a água', 'a terra',
  'o vento', 'o céu', 'a lua', 'o sol', 'a estrela', 'o mar', 'a chuva',
  'o tempo', 'o futuro', 'a esperança', 'a saudade', 'a dor', 'a alegria',
  'a coragem', 'a fé', 'a luz do dia', 'a escuridão', 'o perdão',
  'a verdade escondida', 'o segredo', 'o sonho', 'a memória', 'o destino',
  'o começo', 'o fim', 'a promessa', 'a despedida', 'o regresso',
  'o último dia', 'a próxima semana', 'amanhã', 'ontem', 'em breve', 'já',
  'sempre', 'nunca', 'com calma', 'com cuidado', 'devagar', 'depressa',
  'lá fora', 'lá dentro', 'aqui perto', 'muito longe', 'junto de ti',
  'por ti', 'contigo', 'sem medo', 'em paz', 'em silêncio', 'na escuridão',
  'à janela', 'à porta', 'ao fundo', 'no escuro',
];

// Verbos que servem a qualquer sujeito (coisas e pessoas)
const verbosGerais = [
  'protege', 'guarda', 'mostra', 'esconde', 'traz', 'leva', 'ilumina', 'guia',
  'abre', 'fecha', 'segue', 'revela', 'acompanha', 'espera', 'vigia', 'aguarda',
  'lembra', 'avisa', 'chama', 'encontra', 'liberta', 'salva',
];
// Verbos que não precisam de objeto (para complementos como "hoje", "em paz")
const verbosLivres = [
  'espera', 'vigia', 'aguarda', 'sussurra', 'chama', 'avisa', 'vive', 'fica',
  'observa', 'escuta', 'lembra', 'segue', 'chega', 'volta', 'fala', 'canta',
];
const inanimados = {
  'A casa', 'A luz', 'A sombra', 'O tempo', 'O vento', 'A noite', 'A porta',
  'O fogo', 'A água', 'A terra', 'O céu', 'A lua', 'O sol', 'A estrela',
  'A memória', 'O destino', 'O silêncio', 'O mar', 'A montanha', 'O caminho',
};

String contrair(String verbo, String comp) {
  final m = RegExp(r'^(.*) (de|em|a|por)$').firstMatch(verbo);
  if (m == null) return '$verbo $comp';
  final prep = m.group(2)!;
  const tab = {
    'de|o': 'do', 'de|a': 'da', 'em|o': 'no', 'em|a': 'na',
    'a|o': 'ao', 'a|a': 'à', 'por|o': 'pelo', 'por|a': 'pela',
  };
  final partes = comp.split(' ');
  final r = tab['$prep|${partes.first}'];
  if (r == null) return '$verbo $comp';
  return '${m.group(1)} $r ${partes.skip(1).join(' ')}';
}

String fraseComSentido(int is_, int iv, int ic) {
  final suj = sujeitos[is_];
  final comp = complementos[ic];
  final temArtigo = comp.startsWith('o ') || comp.startsWith('a ');
  if (!temArtigo) {
    return '$suj ${verbosLivres[iv % verbosLivres.length]} $comp';
  }
  final v = inanimados.contains(suj)
      ? verbosGerais[iv % verbosGerais.length]
      : verbos[iv % verbos.length];
  return '$suj ${contrair(v, comp)}';
}

const filtros = ['Normal', 'Visão noturna', 'Raios-X', 'Térmico', 'UV'];

ColorFilter? filtroCor(int i) {
  switch (i) {
    case 1:
      return const ColorFilter.matrix(<double>[
        0, 0, 0, 0, 0,
        0.55, 1.1, 0.2, 0, 10,
        0, 0, 0, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    case 2:
      return const ColorFilter.matrix(<double>[
        -0.3, -0.59, -0.11, 0, 255,
        -0.3, -0.59, -0.11, 0, 255,
        -0.3, -0.59, -0.11, 0, 255,
        0, 0, 0, 1, 0,
      ]);
    case 3:
      return const ColorFilter.matrix(<double>[
        0.9, 1.0, 0.2, 0, 0,
        0.35, 0.6, 0.1, 0, 0,
        0.05, 0.1, 0.05, 0, 0,
        0, 0, 0, 1, 0,
      ]);
    case 4:
      return const ColorFilter.matrix(<double>[
        0.3, 0.5, 0.1, 0, 0,
        0.1, 0.15, 0.05, 0, 0,
        0.55, 0.9, 0.2, 0, 0,
        0, 0, 0, 1, 0,
      ]);
  }
  return null;
}

const linguas = [
  ['pt-PT', 'Português'], ['en-US', 'English'], ['es-ES', 'Español'],
  ['fr-FR', 'Français'], ['it-IT', 'Italiano'], ['de-DE', 'Deutsch'],
];

String hora(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

class Base {
  final List<double> amostras = [];
  double media = 0, desvio = 1;
  bool pronta = false;
  void reset() { amostras.clear(); pronta = false; }
  void fechar() {
    if (amostras.length < 5) return;
    media = amostras.reduce((a, b) => a + b) / amostras.length;
    final v = amostras.map((x) => pow(x - media, 2)).reduce((a, b) => a + b) / amostras.length;
    desvio = max(sqrt(v), 0.0001);
    pronta = true;
  }
  double z(double x) => (x - media).abs() / desvio;
}

class Ev {
  final int id;
  final DateTime t;
  final String tipo; // magnetico | voz | sistema
  final String texto;
  final double? valor;
  final bool suspeito;
  final String? lingua;
  String? traducao;
  final Map<String, dynamic>? ctx;
  Ev({required this.id, required this.t, required this.tipo, required this.texto,
      this.valor, this.suspeito = false, this.lingua, this.traducao, this.ctx});
  Map<String, dynamic> toJson() => {
        't': t.toIso8601String(), 'tipo': tipo, 'texto': texto, 'valor': valor,
        'suspeito': suspeito, 'lingua': lingua, 'traducao': traducao, 'ctx': ctx,
      };
}

// ---------------- Sons sem palavras (gerados no telemóvel) ----------------
class Biquad {
  double b0 = 0, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  Biquad.passaBanda(double f, double q, int sr) {
    final w0 = 2 * pi * f / sr;
    final alpha = sin(w0) / (2 * q);
    final a0 = 1 + alpha;
    b0 = alpha / a0;
    b2 = -alpha / a0;
    a1 = -2 * cos(w0) / a0;
    a2 = (1 - alpha) / a0;
  }
  double processar(double x) {
    final y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    return y;
  }
}

Uint8List paraWav(List<double> s, int sr) {
  final n = s.length;
  final b = ByteData(44 + n * 2);
  void txt(int o, String t) {
    for (var i = 0; i < t.length; i++) { b.setUint8(o + i, t.codeUnitAt(i)); }
  }
  txt(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  txt(8, 'WAVE');
  txt(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, sr, Endian.little);
  b.setUint32(28, sr * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  txt(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    b.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

// banco: 0 ruído, 1 vogais, 2 FM. A semente vem das leituras dos sensores.
Uint8List gerarFragmento(int banco, int seed, int ms) {
  const sr = 22050;
  final n = sr * ms ~/ 1000;
  final s = List<double>.filled(n, 0);
  var lcg = seed | 1;
  double ruido() {
    lcg = (lcg * 1103515245 + 12345) & 0x7fffffff;
    return lcg / 0x3fffffff - 1;
  }
  double sel(int bits, int mod) => ((seed >> bits) % mod).toDouble();

  if (banco == 0) {
    final f = 300 + sel(0, 3700);
    final q = 1 + sel(5, 6);
    final bp = Biquad.passaBanda(f, q, sr);
    for (var i = 0; i < n; i++) { s[i] = bp.processar(ruido()) * 4; }
  } else if (banco == 1) {
    const formantes = [
      [800.0, 1200.0, 2500.0], [500.0, 1800.0, 2600.0], [300.0, 2300.0, 3000.0],
      [500.0, 1000.0, 2500.0], [300.0, 800.0, 2300.0],
    ];
    final fm = formantes[(seed >> 3) % formantes.length];
    final f0 = 90 + sel(7, 130);
    final bps = [for (final f in fm) Biquad.passaBanda(f, 8, sr)];
    const ganho = [1.0, 0.6, 0.3];
    var fase = 0.0;
    for (var i = 0; i < n; i++) {
      fase += f0 / sr;
      fase -= fase.floorToDouble();
      final dente = 2 * fase - 1;
      var y = 0.0;
      for (var k = 0; k < 3; k++) { y += bps[k].processar(dente) * ganho[k]; }
      s[i] = y * 3;
    }
  } else {
    final fc = 200 + sel(2, 2800);
    final fmod = 20 + sel(9, 200);
    final prof = 50 + sel(12, 400);
    for (var i = 0; i < n; i++) {
      final t = i / sr;
      s[i] = 0.6 * sin(2 * pi * fc * t + prof / fmod * sin(2 * pi * fmod * t));
    }
  }

  var pico = 0.0;
  for (final v in s) { if (v.abs() > pico) pico = v.abs(); }
  if (pico < 1e-6) pico = 1;
  for (var i = 0; i < n; i++) {
    final t = i / n;
    final env = t < 0.15 ? t / 0.15 : (t > 0.7 ? (1 - t) / 0.3 : 1.0);
    s[i] = s[i] / pico * 0.8 * env;
  }
  return paraWav(s, sr);
}

class Principal extends StatefulWidget {
  const Principal({super.key});
  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> {
  final tts = FlutterTts();
  final stt = SpeechToText();
  StreamSubscription<MagnetometerEvent>? subMag;
  StreamSubscription<UserAccelerometerEvent>? subAcc;
  Timer? timerBruto;

  final mag = Base(), acc = Base();
  final entropia = <double>[];
  final eventos = <Ev>[];
  final bruto = <List<num>>[];
  final grafico = <double>[];
  final gravador = Gravador();
  final detetor = DetetorFiguras();
  bool mapaLigado = false;
  bool fotoAuto = true;
  List<double> mapaDiffs = [];
  List<double>? baseCelulas;
  final _somaBase = List<double>.filled(16 * 12, 0);
  int _nBase = 0;
  DateTime ultFoto = DateTime(2000);

  Future<void> fotografar(Ev e) async {
    final c = cam;
    if (!fotoAuto || c == null || !c.value.isInitialized) return;
    if (DateTime.now().difference(ultFoto).inSeconds < 5) return;
    ultFoto = DateTime.now();
    try {
      final f = await c.takePicture();
      final dir = await getApplicationDocumentsDirectory();
      final destino = '${dir.path}/foto_${e.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await f.saveTo(destino);
      e.ctx?['foto'] = destino;
      if (mounted) setState(() {});
    } catch (_) {}
  }
  List<Figura> figuras = [];
  bool slsLigado = false;
  DateTime ultPose = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<GyroscopeEvent>? subGiro;
  StreamSubscription<BarometerEvent>? subBar;
  double giro = 0, pressao = 0;
  DateTime ultimoGiro = DateTime(2000);
  String origemAtual = '';
  bool controloAuto = false;
  Timer? timerCtl;
  double segControlo = 0, segFala = 0;

  Map<String, dynamic> contexto() => {
        'campo_uT': double.parse(magUt.toStringAsFixed(2)),
        'z': mag.pronta ? double.parse(mag.z(magUt).toStringAsFixed(2)) : null,
        'movimento': double.parse(mov.toStringAsFixed(2)),
        'giro': double.parse(giro.toStringAsFixed(2)),
        'pressao_hPa': pressao > 0 ? double.parse(pressao.toStringAsFixed(1)) : null,
        'origem': origemAtual,
        'modoControlo': controlo,
      };
  bool gravarAudio = false;
  DateTime? inicioSessao;
  int proximoId = 1;

  bool aCalibrar = false, aEscutar = false, controlo = false;
  bool aOuvir = false, traduzirAuto = true;
  double limiar = 2.0, magUt = 0, mov = 0;
  double vozVel = 0.4, vozTom = 1.0;
  String? vozNome;
  List<String> vozesPt = [];

  Future<void> carregarVozes() async {
    try {
      final r = await tts.getVoices as List;
      final l = <String>[];
      for (final v in r) {
        final m = Map<String, dynamic>.from(v as Map);
        final loc = (m['locale'] ?? '').toString().replaceAll('_', '-').toLowerCase();
        if (loc.startsWith('pt')) l.add(m['name'].toString());
      }
      l.sort();
      if (mounted) setState(() => vozesPt = l);
    } catch (_) {}
  }

  Future<void> aplicarVoz() async {
    await tts.setLanguage('pt-PT');
    await tts.setSpeechRate(vozVel);
    await tts.setPitch(vozTom);
    if (vozNome != null) {
      final loc = vozNome!.toLowerCase().contains('br') ? 'pt-BR' : 'pt-PT';
      await tts.setVoice({'name': vozNome!, 'locale': loc});
    }
  }

  DateTime ultimaFrase = DateTime(2000), ultimoMov = DateTime(2000), ultUi = DateTime(2000);
  String estado = 'Toca em Iniciar', frase = '';
  String langOuvir = 'pt-PT', langDestino = 'en-US';
  Ev? destaque;
  List<String> dicionario = [];
  List<String> nomes = [];
  bool usarDicionario = true, incluirNomes = true;
  int palavrasPorFrase = 1;
  final buffer = <String>[];
  bool bufSuspeito = false;
  double bufValor = 0;
  Timer? timerBuffer;
  DateTime ultimaPalavra = DateTime(2000);

  // sons sem palavras e rádio
  final player = AudioPlayer();
  Timer? timerVarrimento;
  List<String> estacoes = [];
  int fonteSom = 0; // 0 desligado, 1 ruído, 2 vogais, 3 FM, 4 rádio da internet
  double fragMs = 300, secRadio = 2.5;
  bool ocupado = false, falarPalavras = true;

  // câmara
  CameraController? cam;
  bool camLigada = false;
  final imgBase = Base();
  List<double>? gradeAnterior;
  DateTime ultFrame = DateTime(2000), ultimaImagem = DateTime(2000), ultimaAnomalia = DateTime(2000);
  double movImg = 0;
  int filtroIdx = 0;

  @override
  void initState() {
    super.initState();
    carregarDicionario();
  }

  Future<void> carregarDicionario() async {
    try {
      final txt = await rootBundle.loadString('assets/palavras_pt.txt');
      final l = txt.split('\n')..removeWhere((x) => x.isEmpty);
      if (mounted) setState(() => dicionario = l);
    } catch (_) {}
    try {
      final txt = await rootBundle.loadString('assets/nomes_pt.txt');
      final l = txt.split('\n')..removeWhere((x) => x.isEmpty);
      if (mounted) setState(() => nomes = l);
    } catch (_) {}
  }

  int indice(double v, int n) => (v.abs() * 1e6).floor() % n;

  Ev registar(String tipo, String texto, {double? valor, bool suspeito = false, String? lingua}) {
    final e = Ev(id: proximoId++, t: DateTime.now(), tipo: tipo, texto: texto,
        valor: valor, suspeito: suspeito, lingua: lingua, ctx: tipo == 'sistema' ? null : contexto());
    setState(() {
      eventos.insert(0, e);
      if (eventos.length > 500) eventos.removeLast();
    });
    if (tipo == 'magnetico' && camLigada) fotografar(e);
    return e;
  }

  // ---------------- Sentir ----------------
  Future<void> iniciar() async {
    if (aCalibrar || aEscutar) return;
    // A voz prepara-se em segundo plano: se o motor de voz demorar, não bloqueia os sensores
    () async {
      try { await carregarVozes().timeout(const Duration(seconds: 4)); } catch (_) {}
      try { await aplicarVoz().timeout(const Duration(seconds: 4)); } catch (_) {}
    }();

    mag.reset(); acc.reset(); entropia.clear(); bruto.clear(); grafico.clear();
    inicioSessao = DateTime.now();
    try { WakelockPlus.enable(); } catch (_) {}
    if (gravarAudio) {
      final ok = await gravador.iniciar().timeout(const Duration(seconds: 5), onTimeout: () => false);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Não consegui gravar o áudio (permissão do microfone?).')));
      }
    }
    setState(() { aCalibrar = true; estado = 'A medir o ambiente (8 s)... deixa o telemóvel imóvel'; });

    subMag = magnetometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
      (e) => aoMagnetico(sqrt(e.x * e.x + e.y * e.y + e.z * e.z)),
      onError: (_) {
        parar();
        if (mounted) setState(() => estado = 'Este telemóvel não tem sensor magnético acessível.');
      },
    );
    subAcc = userAccelerometerEventStream().listen(
      (e) => aoMovimento(sqrt(e.x * e.x + e.y * e.y + e.z * e.z)),
      onError: (_) {},
    );
    subGiro = gyroscopeEventStream().listen((e) {
      giro = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      if (giro > 0.3) ultimoGiro = DateTime.now();
    }, onError: (_) {});
    subBar = barometerEventStream().listen((e) => pressao = e.pressure, onError: (_) {});
    timerBruto = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (aEscutar) {
        if (controlo) { segControlo += 0.2; } else { segFala += 0.2; }
      }
      if (aEscutar) bruto.add([DateTime.now().millisecondsSinceEpoch, magUt, mov]);
      if (aCalibrar || aEscutar) {
        grafico.add(magUt);
        if (grafico.length > 150) grafico.removeAt(0);
        if (mounted) setState(() {});
      }
    });

    await Future.delayed(const Duration(seconds: 8));
    if (!aCalibrar) return; // foi parado durante a medição
    mag.fechar(); acc.fechar();
    if (!mag.pronta) {
      parar();
      if (mounted) setState(() => estado = 'Sem leituras do sensor magnético.');
      return;
    }
    setState(() {
      aCalibrar = false;
      aEscutar = true;
      estado = controlo ? 'À escuta (sessão de controlo)...' : 'À escuta...';
    });
    registar('sistema', 'Ambiente medido: ${mag.media.toStringAsFixed(1)} µT');
    segControlo = 0; segFala = 0;
    timerCtl?.cancel();
    if (controloAuto) {
      timerCtl = Timer.periodic(const Duration(seconds: 60), (_) {
        if (!aEscutar) return;
        setState(() => controlo = !controlo);
        registar('sistema', controlo ? 'Modo automático: CONTROLO (regista, não fala)' : 'Modo automático: A FALAR');
      });
    }
    iniciarVarrimento();
  }

  void atualizarUi() {
    if (DateTime.now().difference(ultUi).inMilliseconds < 150) return;
    ultUi = DateTime.now();
    if (mounted) setState(() {});
  }

  void aoMagnetico(double v) {
    magUt = v;
    atualizarUi();
    if (aCalibrar) { mag.amostras.add(v); return; }
    if (!aEscutar || !mag.pronta) return;
    if (mag.z(v) < limiar) return;
    entropia.add(v);
    if (entropia.length >= 15) anomaliaMagnetica(); // 15 leituras a 50 Hz = 0,3 s fora do normal
  }

  void aoMovimento(double v) {
    mov = v;
    if (aCalibrar) { acc.amostras.add(v); return; }
    if (!aEscutar || !acc.pronta) return;
    if (acc.z(v) >= limiar) ultimoMov = DateTime.now();
  }

  void anomaliaMagnetica() {
    final e = List<double>.from(entropia);
    entropia.clear();
    final suspeito = DateTime.now().difference(ultimoMov).inMilliseconds < 1500 ||
        DateTime.now().difference(ultimoGiro).inMilliseconds < 1500;
    ultimaAnomalia = DateTime.now();
    origemAtual = usarDicionario && dicionario.isNotEmpty ? 'dicionário' : 'frases curtas (lista)';
    if (controlo) {
      origemAtual = 'controlo';
      registar('magnetico', 'Anomalia magnética (controlo)', valor: e.last, suspeito: suspeito);
      return;
    }
    final multi = usarDicionario && dicionario.isNotEmpty && palavrasPorFrase > 1;
    if (!multi && DateTime.now().difference(ultimaFrase).inSeconds < 4) return;
    if (multi && DateTime.now().difference(ultimaPalavra).inMilliseconds < 800) return;
    String f;
    if (usarDicionario && dicionario.isNotEmpty) {
      // uma palavra de todo o dicionário, escolhida só pelas leituras do sensor
      var h = 0;
      for (final v in e) {
        h = (h * 1000003 + (v.abs() * 1e6).floor()) & 0x7fffffffffff;
      }
      if (incluirNomes && nomes.isNotEmpty && h % 5 == 0) {
        f = nomes[(h ~/ 5) % nomes.length]; // cerca de 1 em cada 5 é um nome
        origemAtual = 'lista de nomes';
      } else {
        f = dicionario[h % dicionario.length];
      }
    } else {
      f = fraseComSentido(indice(e[0], sujeitos.length), indice(e[e.length ~/ 2], 1000000), indice(e.last, complementos.length));
    }
    if (!multi) {
      emitir(f, e.last, suspeito);
      return;
    }
    // várias palavras: junta-as numa frase quando chegam todas, ou passados 8 s
    ultimaPalavra = DateTime.now();
    buffer.add(f);
    bufSuspeito = bufSuspeito || suspeito;
    bufValor = e.last;
    timerBuffer?.cancel();
    if (buffer.length >= palavrasPorFrase) {
      emitirBuffer();
    } else {
      timerBuffer = Timer(const Duration(seconds: 8), emitirBuffer);
    }
  }

  void emitirBuffer() {
    timerBuffer?.cancel();
    if (buffer.isEmpty) return;
    final f = buffer.join(' ');
    final s = bufSuspeito;
    final v = bufValor;
    buffer.clear();
    bufSuspeito = false;
    emitir(f, v, s);
  }

  void emitir(String f, double valor, bool suspeito) {
    ultimaFrase = DateTime.now();
    registar('magnetico', f, valor: valor, suspeito: suspeito);
    setState(() => frase = f);
    if (!suspeito && falarPalavras) tts.speak(f); // se o telemóvel mexeu, não diz nada
  }

  void parar() {
    subMag?.cancel(); subMag = null;
    subAcc?.cancel(); subAcc = null;
    subGiro?.cancel(); subGiro = null;
    subBar?.cancel(); subBar = null;
    timerCtl?.cancel(); timerCtl = null;
    timerBruto?.cancel(); timerBruto = null;
    timerBuffer?.cancel();
    buffer.clear();
    pararVarrimento();
    tts.stop();
    pararVoz();
    guardarSessaoAtual();
    try { WakelockPlus.disable(); } catch (_) {}
    if (!mounted) return;
    setState(() { aCalibrar = false; aEscutar = false; estado = 'Parado'; });
  }

  Map<String, dynamic> dadosSessao(int id, String? audio) {
    final amostras = <List<num>>[];
    for (var i = 0; i < bruto.length; i += 5) { amostras.add(bruto[i]); }
    return {
      'id': id,
      'inicio': (inicioSessao ?? DateTime.now()).toIso8601String(),
      'fim': DateTime.now().toIso8601String(),
      'controlo': controlo,
      'campoMedio': mag.media,
      'desvio': mag.desvio,
      'limiar': limiar,
      'eventos': eventos.reversed.map((e) => e.toJson()).toList(),
      'amostras': amostras,
      'segundosControlo': segControlo,
      'segundosFala': segFala,
      'audio': audio,
    };
  }

  Future<void> guardarSessaoAtual() async {
    final ini = inicioSessao;
    if (ini == null) return;
    inicioSessao = null;
    final id = ini.millisecondsSinceEpoch;
    final audio = await gravador.parar(id);
    if (eventos.isEmpty && audio == null) return;
    await guardarSessao(dadosSessao(id, audio));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sessão guardada em "Sessões guardadas".')));
    }
  }

  // ---------------- Ouvir ----------------
  Future<void> comecarVoz() async {
    final ok = await stt.initialize(
      onStatus: (s) {
        if (aOuvir && (s == 'done' || s == 'notListening')) {
          Future.delayed(const Duration(milliseconds: 600), ouvir);
        }
      },
      onError: (_) {
        if (aOuvir) Future.delayed(const Duration(seconds: 1), ouvir);
      },
    );
    if (!ok) {
      if (mounted) setState(() => estado = 'Sem acesso ao reconhecimento de voz (microfone).');
      return;
    }
    setState(() => aOuvir = true);
    ouvir();
  }

  void ouvir() {
    if (!aOuvir || stt.isListening) return;
    stt.listen(
      localeId: langOuvir.replaceAll('-', '_'),
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 6),
      onResult: (r) {
        final texto = r.recognizedWords.trim();
        if (r.finalResult && texto.isNotEmpty) {
          final ev = registar('voz', texto, lingua: langOuvir);
          setState(() => destaque = ev); // traz a frase para a frente
          if (traduzirAuto) traduzirEvento(ev);
        }
      },
    );
  }

  Future<void> pararVoz() async {
    aOuvir = false;
    try { await stt.cancel(); } catch (_) {}
    if (mounted) setState(() {});
  }

  // ---------------- Tradutor (MyMemory, precisa de internet) ----------------
  Future<void> traduzirEvento(Ev ev) async {
    final de = (ev.lingua ?? 'pt-PT').substring(0, 2);
    final para = langDestino.substring(0, 2);
    String t;
    if (de == para) {
      t = ev.texto;
    } else {
      try {
        final r = await http
            .get(Uri.https('api.mymemory.translated.net', '/get', {'q': ev.texto, 'langpair': '$de|$para'}))
            .timeout(const Duration(seconds: 10));
        final j = jsonDecode(r.body);
        t = (j['responseData']?['translatedText'] ?? '(sem tradução)').toString();
      } catch (_) {
        t = '(sem ligação à internet para traduzir)';
      }
    }
    if (!mounted) return;
    setState(() => ev.traducao = t);
  }

  // ---------------- Rever ----------------
  Future<void> copiarDados() async {
    final dados = {
      'exportadoEm': DateTime.now().toIso8601String(),
      'ambiente': {'campoMedio_uT': mag.media, 'desvio': mag.desvio, 'limiar': limiar},
      'sessaoDeControlo': controlo,
      'eventos': eventos.reversed.map((e) => e.toJson()).toList(),
      'amostrasBrutas': {'colunas': ['t_ms', 'campo_uT', 'movimento_ms2'], 'linhas': bruto},
    };
    await Clipboard.setData(ClipboardData(text: jsonEncode(dados)));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dados copiados. Cola-os numa nota ou mensagem.')),
      );
    }
  }

  @override
  void dispose() {
    subMag?.cancel();
    subAcc?.cancel();
    subGiro?.cancel();
    subBar?.cancel();
    timerCtl?.cancel();
    timerBruto?.cancel();
    tts.stop();
    stt.cancel();
    timerBuffer?.cancel();
    cam?.dispose();
    timerVarrimento?.cancel();
    player.dispose();
    gravador.libertar();
    detetor.libertar();
    super.dispose();
  }

  // ---------------- Sons sem palavras e rádio ----------------
  int semente() =>
      (((magUt.abs() * 1e6).floor() * 31) ^ ((mov.abs() * 1e6).floor() << 7)) & 0x7fffffff;

  Future<void> carregarEstacoes() async {
    if (estacoes.isNotEmpty) return;
    try {
      final r = await http
          .get(Uri.parse(
              'https://de1.api.radio-browser.info/json/stations/search?limit=200&hidebroken=true&order=clickcount&reverse=true&codec=MP3'))
          .timeout(const Duration(seconds: 15));
      final l = jsonDecode(r.body) as List;
      estacoes = l
          .map((e) => (e['url_resolved'] ?? '').toString())
          .where((u) => u.startsWith('http'))
          .toList();
    } catch (_) {
      if (mounted) setState(() => estado = 'Sem ligação para obter as rádios.');
    }
  }

  Future<void> iniciarVarrimento() async {
    pararVarrimento();
    if (fonteSom == 0 || !aEscutar) return;
    if (fonteSom == 4) await carregarEstacoes();
    if (!aEscutar || fonteSom == 0) return;
    final ms = fonteSom == 4 ? (secRadio * 1000).round() : fragMs.round();
    timerVarrimento = Timer.periodic(Duration(milliseconds: ms), (_) => tickVarrimento());
    registar('sistema', 'Varrimento ligado: ${['', 'ruído', 'vogais', 'FM', 'rádio da internet'][fonteSom]}');
  }

  void pararVarrimento() {
    timerVarrimento?.cancel();
    timerVarrimento = null;
    try { player.stop(); } catch (_) {}
  }

  Future<void> tickVarrimento() async {
    if (ocupado) return;
    ocupado = true;
    try {
      final seed = semente();
      if (fonteSom == 4) {
        if (estacoes.isEmpty) return;
        await player.play(UrlSource(estacoes[seed % estacoes.length]));
      } else {
        final bytes = gerarFragmento(fonteSom - 1, seed, fragMs.round());
        await player.stop();
        await player.play(BytesSource(bytes));
      }
    } catch (_) {
    } finally {
      ocupado = false;
    }
  }

  // ---------------- Câmara ----------------
  Future<void> ligarCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => estado = 'Sem câmara disponível.');
        return;
      }
      final traseira = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cams.first);
      final c = CameraController(
        traseira,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await c.initialize();
      imgBase.reset();
      gradeAnterior = null;
      baseCelulas = null; _nBase = 0; mapaDiffs = [];
      for (var i = 0; i < _somaBase.length; i++) { _somaBase[i] = 0; }
      await c.startImageStream(aoFrame);
      if (!mounted) { await c.dispose(); return; }
      setState(() { cam = c; camLigada = true; });
    } catch (_) {
      if (mounted) setState(() { camLigada = false; estado = 'Não consegui abrir a câmara (permissão?).'; });
    }
  }

  Future<void> desligarCamera() async {
    final c = cam;
    setState(() { cam = null; camLigada = false; });
    try { await c?.stopImageStream(); } catch (_) {}
    try { await c?.dispose(); } catch (_) {}
  }

  // Visão noturna: além da cor, sobe a exposição da câmara ao máximo (mais luz real)
  Future<void> aplicarExposicao(int filtro) async {
    final c = cam;
    if (c == null) return;
    try {
      if (filtro == 1) {
        await c.setExposureOffset(await c.getMaxExposureOffset());
      } else {
        await c.setExposureOffset(0);
      }
    } catch (_) {}
  }

  Future<void> aoPose(CameraImage img) async {
    final c = cam;
    if (c == null) return;
    final r = await detetor.detetar(img, c.description);
    if (r == null || !mounted || !slsLigado) return;
    final tinha = figuras.isNotEmpty;
    setState(() => figuras = r);
    if (!tinha && r.isNotEmpty && (aEscutar || aCalibrar)) {
      registar('sistema', 'Câmara: figura de corpo detetada (${r.length})');
    }
  }

  void aoFrame(CameraImage img) {
    final agora = DateTime.now();
    if (slsLigado && agora.difference(ultPose).inMilliseconds > 250) {
      ultPose = agora;
      aoPose(img);
    }
    if (agora.difference(ultFrame).inMilliseconds < 150) return;
    ultFrame = agora;
    final p = img.planes[0];
    final bytes = p.bytes;
    final stride = p.bytesPerRow;
    final w = img.width, h = img.height;
    final bgra = img.format.group == ImageFormatGroup.bgra8888;
    const gx = 16, gy = 12;
    final grade = List<double>.filled(gx * gy, 0);
    for (var j = 0; j < gy; j++) {
      final y = ((j + 0.5) * h / gy).floor();
      for (var i = 0; i < gx; i++) {
        final x = ((i + 0.5) * w / gx).floor();
        double l;
        if (bgra) {
          final o = y * stride + x * 4;
          l = (bytes[o] + bytes[o + 1] + bytes[o + 2]) / 3;
        } else {
          l = bytes[y * stride + x].toDouble();
        }
        grade[j * gx + i] = l;
      }
    }
    // Mapa de mudanças: compara cada célula com o ambiente medido nas primeiras imagens
    if (baseCelulas == null) {
      for (var i = 0; i < grade.length; i++) { _somaBase[i] += grade[i]; }
      _nBase++;
      if (_nBase >= 20) baseCelulas = [for (final s in _somaBase) s / _nBase];
    } else if (mapaLigado) {
      final bc = baseCelulas!;
      var media = 0.0;
      for (var i = 0; i < grade.length; i++) { media += grade[i] - bc[i]; }
      media /= grade.length; // tira a variação global (exposição automática)
      // roda 90° para a orientação do ecrã (câmara traseira): 12 colunas x 16 linhas
      final out = List<double>.filled(grade.length, 0);
      for (var j = 0; j < gy; j++) {
        for (var i = 0; i < gx; i++) {
          out[i * gy + (gy - 1 - j)] = grade[j * gx + i] - bc[j * gx + i] - media;
        }
      }
      mapaDiffs = out;
    }
    final ant = gradeAnterior;
    gradeAnterior = grade;
    if (ant == null) return;
    var d = 0.0;
    for (var i = 0; i < grade.length; i++) { d += (grade[i] - ant[i]).abs(); }
    movImg = d / grade.length;
    aoMovimentoImagem(movImg);
    atualizarUi();
  }

  void aoMovimentoImagem(double v) {
    if (!imgBase.pronta) {
      imgBase.amostras.add(v);
      if (imgBase.amostras.length >= 30) imgBase.fechar();
      return;
    }
    if (!aEscutar) return;
    if (v - imgBase.media < 3 || imgBase.z(v) < limiar * 1.5) return;
    if (DateTime.now().difference(ultimaImagem).inSeconds < 3) return;
    ultimaImagem = DateTime.now();
    final suspeito = DateTime.now().difference(ultimoMov).inMilliseconds < 1500;
    final coincide = DateTime.now().difference(ultimaAnomalia).inSeconds < 3;
    registar('imagem',
        'Movimento na imagem (${v.toStringAsFixed(1)})${coincide ? ' · coincide com anomalia magnética' : ''}',
        valor: v, suspeito: suspeito);
  }

  Widget etiqueta(String t, {bool grande = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: TextStyle(fontSize: grande ? 22 : 13)),
      );

  Widget visor() {
    final c = cam;
    if (c == null || !c.value.isInitialized) return const SizedBox.shrink();
    final filtro = filtroCor(filtroIdx);
    Widget prev = CameraPreview(c);
    if (filtro != null) prev = ColorFiltered(colorFilter: filtro, child: prev);
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 1 / c.value.aspectRatio,
          child: Stack(fit: StackFit.expand, children: [
            prev,
            if (mapaLigado && mapaDiffs.isNotEmpty) CustomPaint(painter: MapaMudancas(mapaDiffs, 12, 16)),
            if (slsLigado) CustomPaint(painter: SlsPintor(figuras)),
            Positioned(left: 8, top: 8,
                child: etiqueta('${magUt.toStringAsFixed(1)} µT · imagem ${movImg.toStringAsFixed(1)}')),
            if (frase.isNotEmpty)
              Positioned(left: 8, right: 8, bottom: 8,
                  child: Center(child: etiqueta(frase, grande: true))),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (var i = 0; i < filtros.length; i++)
          ChoiceChip(
            label: Text(filtros[i]),
            selected: filtroIdx == i,
            onSelected: (_) {
              setState(() => filtroIdx = i);
              aplicarExposicao(i);
            },
          ),
      ]),
      SwitchListTile(
        dense: true,
        title: const Text('Mapa de mudanças'),
        subtitle: const Text('Laranja: ficou mais claro · Azul: ficou mais escuro, face ao ambiente medido ao ligar a câmara'),
        value: mapaLigado,
        onChanged: (v) => setState(() => mapaLigado = v),
      ),
      SwitchListTile(
        dense: true,
        title: const Text('Foto automática quando sai uma palavra'),
        subtitle: const Text('Guarda a imagem junto ao relatório'),
        value: fotoAuto,
        onChanged: (v) => setState(() => fotoAuto = v),
      ),
      SwitchListTile(
        dense: true,
        title: const Text('Modo SLS (figuras)'),
        subtitle: const Text('Desenha o esqueleto de corpos que o modelo de IA reconhece na imagem'),
        value: slsLigado,
        onChanged: (v) => setState(() { slsLigado = v; figuras = []; }),
      ),
      const Text('Os filtros são só efeitos de cor. O modo SLS só desenha corpos reais ou formas que o modelo confunde com corpos (casacos, sombras). Não deteta espíritos.',
          style: TextStyle(color: Colors.white38, fontSize: 11)),
      const SizedBox(height: 8),
    ]);
  }

  // ---------------- Interface ----------------
  Widget caixa(String titulo, String valor) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 4),
          Text(valor, style: const TextStyle(fontSize: 18)),
        ]),
      );

  Widget seletor(String titulo, String valor, void Function(String) aoMudar) => Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          DropdownButton<String>(
            value: valor,
            isExpanded: true,
            underline: const SizedBox(),
            dropdownColor: Colors.grey[900],
            items: linguas.map((l) => DropdownMenuItem(value: l[0], child: Text(l[1]))).toList(),
            onChanged: (v) { if (v != null) aoMudar(v); },
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final magn = eventos.where((e) => e.tipo == 'magnetico').toList();
    final validos = magn.where((e) => !e.suspeito).length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Center(child: Text('Universe Decipher',
              style: TextStyle(color: Colors.greenAccent, fontSize: 22))),
          const SizedBox(height: 12),
          Text(estado, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.greenAccent, fontSize: 16)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: caixa('Campo magnético', '${magUt.toStringAsFixed(1)} µT')),
            const SizedBox(width: 12),
            Expanded(child: caixa('Movimento', '${mov.toStringAsFixed(2)} m/s²')),
          ]),
          if (destaque != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0x4D14532D),
                border: Border.all(color: Colors.green),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${hora(destaque!.t)} · ${destaque!.lingua}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 6),
                Text(destaque!.texto, style: const TextStyle(fontSize: 24)),
                if (destaque!.traducao != null) ...[
                  const SizedBox(height: 6),
                  Text('→ ${destaque!.traducao}',
                      style: const TextStyle(fontSize: 20, color: Colors.lightGreenAccent)),
                ],
              ]),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 70,
            child: Center(child: Text(frase, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28))),
          ),
          Text('Sensibilidade: ${limiar.toStringAsFixed(1)} (menor = mais sensível)',
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          Slider(value: limiar, min: 0.5, max: 5, onChanged: (v) => setState(() => limiar = v)),
          ExpansionTile(
            title: const Text('Voz'),
            subtitle: const Text('Escolher voz, velocidade e tom'),
            children: [
              if (vozesPt.isNotEmpty)
                DropdownButton<String>(
                  isExpanded: true,
                  hint: const Text('Voz do telemóvel'),
                  value: vozesPt.contains(vozNome) ? vozNome : null,
                  items: [for (final v in vozesPt) DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))],
                  onChanged: (v) async { setState(() => vozNome = v); await aplicarVoz(); tts.speak('Estou a ouvir'); },
                ),
              Text('Velocidade: ${vozVel.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              Slider(value: vozVel, min: 0.2, max: 0.8, onChanged: (v) => setState(() => vozVel = v), onChangeEnd: (_) => aplicarVoz()),
              Text('Tom: ${vozTom.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              Slider(value: vozTom, min: 0.5, max: 1.5, onChanged: (v) => setState(() => vozTom = v), onChangeEnd: (_) => aplicarVoz()),
              TextButton(onPressed: () { aplicarVoz().then((_) => tts.speak('Estou a ouvir')); }, child: const Text('Testar voz')),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
            child: Text(
              'Campo: ${magUt.toStringAsFixed(1)} µT'
              '${mag.pronta ? '  ·  z ${mag.z(magUt).toStringAsFixed(1)} (dispara a ${limiar.toStringAsFixed(1)})' : ''}\n'
              'Movimento: ${mov.toStringAsFixed(2)}  ·  Giro: ${giro.toStringAsFixed(2)}'
              '${pressao > 0 ? '  ·  ${pressao.toStringAsFixed(1)} hPa' : ''}',
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
            ),
          ),
          GraficoCampo(
              pontos: grafico,
              media: mag.pronta ? mag.media : 0,
              limite: mag.pronta ? mag.media + limiar * mag.desvio : 0),
          SwitchListTile(
            title: const Text('Gravar áudio da sessão'),
            subtitle: const Text('Guarda o som do microfone (pode falhar junto com "Ouvir e transcrever")'),
            value: gravarAudio,
            onChanged: aEscutar || aCalibrar ? null : (v) => setState(() => gravarAudio = v),
          ),
          SwitchListTile(
            title: const Text('Visor com câmara'),
            subtitle: const Text('Imagem em direto com filtros e deteção de movimento'),
            value: camLigada,
            onChanged: (v) => v ? ligarCamera() : desligarCamera(),
          ),
          visor(),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sons e rádio (sem palavras)',
                  style: TextStyle(color: Colors.white54, fontSize: 12)),
              DropdownButton<int>(
                value: fonteSom,
                isExpanded: true,
                underline: const SizedBox(),
                dropdownColor: Colors.grey[900],
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Desligado')),
                  DropdownMenuItem(value: 1, child: Text('Sons gerados: ruído')),
                  DropdownMenuItem(value: 2, child: Text('Sons gerados: vogais')),
                  DropdownMenuItem(value: 3, child: Text('Sons gerados: FM')),
                  DropdownMenuItem(value: 4, child: Text('Rádio da internet (varrimento)')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => fonteSom = v);
                  if (aEscutar) { iniciarVarrimento(); }
                },
              ),
              if (fonteSom == 4) ...[
                Text('Mudar de estação a cada ${secRadio.toStringAsFixed(1)} s',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                Slider(
                  value: secRadio, min: 1, max: 8,
                  onChanged: (v) => setState(() => secRadio = v),
                  onChangeEnd: (_) { if (aEscutar) iniciarVarrimento(); },
                ),
              ] else if (fonteSom != 0) ...[
                Text('Duração de cada fragmento: ${fragMs.round()} ms',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                Slider(
                  value: fragMs, min: 150, max: 1200,
                  onChanged: (v) => setState(() => fragMs = v),
                  onChangeEnd: (_) { if (aEscutar) iniciarVarrimento(); },
                ),
              ],
            ]),
          ),
          SwitchListTile(
            title: const Text('Dizer as palavras em voz alta'),
            value: falarPalavras,
            onChanged: (v) => setState(() => falarPalavras = v),
          ),
          SwitchListTile(
            title: const Text('Dicionário completo (palavras soltas)'),
            subtitle: Text(dicionario.isEmpty
                ? 'A carregar palavras...'
                : '${dicionario.length} palavras em português'),
            value: usarDicionario,
            onChanged: (v) => setState(() => usarDicionario = v),
          ),
          SwitchListTile(
            title: const Text('Incluir nomes (pessoas e lugares)'),
            subtitle: Text('${nomes.length} nomes, cerca de 1 em cada 5 palavras'),
            value: incluirNomes,
            onChanged: (v) => setState(() => incluirNomes = v),
          ),
          if (usarDicionario) ...[
            Text('Palavras por frase: $palavrasPorFrase',
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
            Slider(
              value: palavrasPorFrase.toDouble(),
              min: 1,
              max: 6,
              divisions: 5,
              onChanged: (v) => setState(() => palavrasPorFrase = v.round()),
            ),
          ],
          SwitchListTile(
            title: const Text('Sessão de controlo (regista, mas não fala)'),
            value: controlo,
            onChanged: (v) => setState(() => controlo = v),
          ),
          SwitchListTile(
            title: const Text('Controlo automático (1 min a falar, 1 min só a registar)'),
            subtitle: const Text('Compara quantas anomalias há com e sem voz'),
            value: controloAuto,
            onChanged: aEscutar || aCalibrar ? null : (v) => setState(() => controloAuto = v),
          ),
          SwitchListTile(
            title: const Text('Ouvir e transcrever a minha voz'),
            value: aOuvir,
            onChanged: (v) => v ? comecarVoz() : pararVoz(),
          ),
          Row(children: [
            Expanded(child: seletor('Língua que ouço', langOuvir, (v) async {
              setState(() => langOuvir = v);
              if (aOuvir) { try { await stt.cancel(); } catch (_) {} }
            })),
            const SizedBox(width: 12),
            Expanded(child: seletor('Traduzir para', langDestino, (v) => setState(() => langDestino = v))),
          ]),
          SwitchListTile(
            title: const Text('Traduzir automaticamente'),
            value: traduzirAuto,
            onChanged: (v) => setState(() => traduzirAuto = v),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            ElevatedButton(onPressed: iniciar, child: const Text('Iniciar')),
            const SizedBox(width: 20),
            ElevatedButton(onPressed: parar, child: const Text('Parar')),
          ]),
          const Divider(color: Colors.white24, height: 36),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Rever sessão', style: TextStyle(color: Colors.white70)),
            TextButton(onPressed: copiarDados, child: const Text('Copiar dados')),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(
                onPressed: () => partilharRelatorio(dadosSessao(
                    (inicioSessao ?? DateTime.now()).millisecondsSinceEpoch, null)),
                child: const Text('Exportar relatório')),
            TextButton(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SessoesPage())),
                child: const Text('Sessões guardadas')),
          ]),
          Text('${magn.length} anomalias magnéticas, $validos sem movimento do telemóvel.',
              style: const TextStyle(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 8),
          ...eventos.take(100).map((e) => Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.only(left: 10),
                decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: Colors.white24, width: 2))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${hora(e.t)} · ${e.tipo}${e.suspeito ? ' · telemóvel a mexer' : ''}',
                      style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  if (e.ctx != null)
                    Text(
                        'campo ${e.ctx!['campo_uT']} µT · z ${e.ctx!['z']} · mov ${e.ctx!['movimento']} · giro ${e.ctx!['giro']}'
                        '${e.ctx!['pressao_hPa'] != null ? ' · ${e.ctx!['pressao_hPa']} hPa' : ''}'
                        '${(e.ctx!['origem'] ?? '').toString().isNotEmpty ? ' · origem: ${e.ctx!['origem']}' : ''}',
                        style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  Text(e.texto,
                      style: TextStyle(color: e.tipo == 'voz' ? Colors.lightGreenAccent : Colors.white70)),
                  if (e.traducao != null)
                    Text('→ ${e.traducao}', style: const TextStyle(color: Colors.lightGreenAccent)),
                  if (e.tipo != 'sistema' && e.traducao == null)
                    GestureDetector(
                      onTap: () => traduzirEvento(e),
                      child: const Text('Traduzir',
                          style: TextStyle(color: Colors.greenAccent, fontSize: 12,
                              decoration: TextDecoration.underline)),
                    ),
                ]),
              )),
        ]),
      ),
    );
  }
}
