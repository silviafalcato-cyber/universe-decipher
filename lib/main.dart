import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';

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
  Ev({required this.id, required this.t, required this.tipo, required this.texto,
      this.valor, this.suspeito = false, this.lingua, this.traducao});
  Map<String, dynamic> toJson() => {
        't': t.toIso8601String(), 'tipo': tipo, 'texto': texto, 'valor': valor,
        'suspeito': suspeito, 'lingua': lingua, 'traducao': traducao,
      };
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
  int proximoId = 1;

  bool aCalibrar = false, aEscutar = false, controlo = false;
  bool aOuvir = false, traduzirAuto = true;
  double limiar = 2.0, magUt = 0, mov = 0;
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
        valor: valor, suspeito: suspeito, lingua: lingua);
    setState(() {
      eventos.insert(0, e);
      if (eventos.length > 500) eventos.removeLast();
    });
    return e;
  }

  // ---------------- Sentir ----------------
  Future<void> iniciar() async {
    if (aCalibrar || aEscutar) return;
    await tts.setLanguage('pt-PT');
    await tts.setSpeechRate(0.4);
    await tts.setPitch(0.8);

    mag.reset(); acc.reset(); entropia.clear(); bruto.clear();
    setState(() { aCalibrar = true; estado = 'A medir o ambiente (8 s)... deixa o telemóvel imóvel'; });

    subMag = magnetometerEventStream().listen(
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
    timerBruto = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (aEscutar) bruto.add([DateTime.now().millisecondsSinceEpoch, magUt, mov]);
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
    if (entropia.length >= 3) anomaliaMagnetica();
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
    final suspeito = DateTime.now().difference(ultimoMov).inMilliseconds < 1500;
    if (controlo) {
      registar('magnetico', 'Anomalia magnética (controlo)', valor: e[2], suspeito: suspeito);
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
      } else {
        f = dicionario[h % dicionario.length];
      }
    } else {
      f = '${sujeitos[indice(e[0], sujeitos.length)]} '
          '${verbos[indice(e[1], verbos.length)]} '
          '${complementos[indice(e[2], complementos.length)]}';
    }
    if (!multi) {
      emitir(f, e[2], suspeito);
      return;
    }
    // várias palavras: junta-as numa frase quando chegam todas, ou passados 8 s
    ultimaPalavra = DateTime.now();
    buffer.add(f);
    bufSuspeito = bufSuspeito || suspeito;
    bufValor = e[2];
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
    if (!suspeito) tts.speak(f); // se o telemóvel mexeu, não diz nada
  }

  void parar() {
    subMag?.cancel(); subMag = null;
    subAcc?.cancel(); subAcc = null;
    timerBruto?.cancel(); timerBruto = null;
    timerBuffer?.cancel();
    buffer.clear();
    tts.stop();
    pararVoz();
    if (!mounted) return;
    setState(() { aCalibrar = false; aEscutar = false; estado = 'Parado'; });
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
    timerBruto?.cancel();
    tts.stop();
    stt.cancel();
    super.dispose();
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
