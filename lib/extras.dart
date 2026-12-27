import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------- Gráfico do campo magnético ----------------
class GraficoCampo extends StatelessWidget {
  final List<double> pontos;
  final double media;
  final double limite;
  const GraficoCampo({super.key, required this.pontos, required this.media, required this.limite});
  @override
  Widget build(BuildContext context) => Container(
        height: 90,
        margin: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: Colors.black26, borderRadius: BorderRadius.circular(8)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CustomPaint(
              size: const Size(double.infinity, 90),
              painter: _PintorGrafico(List.of(pontos), media, limite)),
        ),
      );
}

class _PintorGrafico extends CustomPainter {
  final List<double> p;
  final double media, limite;
  _PintorGrafico(this.p, this.media, this.limite);
  @override
  void paint(Canvas c, Size s) {
    if (p.length < 2) return;
    var lo = p.reduce((a, b) => a < b ? a : b);
    var hi = p.reduce((a, b) => a > b ? a : b);
    if (media > 0) {
      if (media < lo) lo = media;
      if (limite > hi) hi = limite;
    }
    if (hi - lo < 1) { hi += 0.5; lo -= 0.5; }
    double y(double v) => s.height - 6 - (v - lo) / (hi - lo) * (s.height - 12);
    if (media > 0) {
      final l = Paint()..color = Colors.redAccent.withOpacity(0.7)..strokeWidth = 1;
      c.drawLine(Offset(0, y(limite)), Offset(s.width, y(limite)), l);
      final m = Paint()..color = Colors.white24..strokeWidth = 1;
      c.drawLine(Offset(0, y(media)), Offset(s.width, y(media)), m);
    }
    final path = Path();
    for (var i = 0; i < p.length; i++) {
      final x = i / (p.length - 1) * s.width;
      i == 0 ? path.moveTo(x, y(p[i])) : path.lineTo(x, y(p[i]));
    }
    c.drawPath(path, Paint()
      ..color = Colors.lightGreenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6);
  }
  @override
  bool shouldRepaint(covariant _PintorGrafico o) => true;
}

// ---------------- Gravação de áudio ----------------
Uint8List pcmParaWav(Uint8List pcm, int sr) {
  final n = pcm.length;
  final b = ByteData(44 + n);
  void txt(int o, String t) {
    for (var i = 0; i < t.length; i++) { b.setUint8(o + i, t.codeUnitAt(i)); }
  }
  txt(0, 'RIFF');
  b.setUint32(4, 36 + n, Endian.little);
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
  b.setUint32(40, n, Endian.little);
  final out = b.buffer.asUint8List();
  out.setRange(44, 44 + n, pcm);
  return out;
}

Uint8List inverterWav(Uint8List wav) {
  final n = (wav.length - 44) ~/ 2;
  final out = Uint8List.fromList(wav);
  final src = ByteData.sublistView(wav);
  final dst = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    dst.setInt16(44 + i * 2, src.getInt16(44 + (n - 1 - i) * 2, Endian.little), Endian.little);
  }
  return out;
}

class Gravador {
  static const sr = 16000;
  final _rec = AudioRecorder();
  final _bytes = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _sub;
  bool ativo = false;

  Future<bool> iniciar() async {
    try {
      if (!await _rec.hasPermission()) return false;
      _bytes.clear();
      final s = await _rec.startStream(const RecordConfig(
          encoder: AudioEncoder.pcm16bits, sampleRate: sr, numChannels: 1));
      _sub = s.listen((d) {
        if (_bytes.length < sr * 2 * 60 * 30) _bytes.add(d); // máx. 30 min
      });
      ativo = true;
      return true;
    } catch (_) {
      ativo = false;
      return false;
    }
  }

  /// Para e guarda; devolve o caminho do ficheiro WAV (ou null).
  Future<String?> parar(int idSessao) async {
    if (!ativo) return null;
    ativo = false;
    try { await _rec.stop(); } catch (_) {}
    await _sub?.cancel();
    _sub = null;
    final pcm = _bytes.takeBytes();
    if (pcm.length < sr * 2) return null; // menos de 1 s
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/gravacao_$idSessao.wav');
    await f.writeAsBytes(pcmParaWav(pcm, sr));
    return f.path;
  }

  void libertar() { _sub?.cancel(); _rec.dispose(); }
}

// ---------------- Sessões guardadas ----------------
const _chave = 'sessoes_v1';

Future<List<Map<String, dynamic>>> listarSessoes() async {
  final p = await SharedPreferences.getInstance();
  final l = p.getStringList(_chave) ?? [];
  return l.map((s) => Map<String, dynamic>.from(jsonDecode(s) as Map)).toList().reversed.toList();
}

Future<void> guardarSessao(Map<String, dynamic> s) async {
  final p = await SharedPreferences.getInstance();
  final l = p.getStringList(_chave) ?? [];
  l.add(jsonEncode(s));
  while (l.length > 30) { l.removeAt(0); }
  await p.setStringList(_chave, l);
}

Future<void> apagarSessao(int id) async {
  final p = await SharedPreferences.getInstance();
  final l = p.getStringList(_chave) ?? [];
  l.removeWhere((s) => (jsonDecode(s) as Map)['id'] == id);
  await p.setStringList(_chave, l);
  try {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/gravacao_$id.wav');
    if (await f.exists()) await f.delete();
  } catch (_) {}
}

String _hhmmss(String iso) {
  final t = DateTime.tryParse(iso)?.toLocal();
  if (t == null) return '--:--:--';
  String d(int n) => n.toString().padLeft(2, '0');
  return '${d(t.hour)}:${d(t.minute)}:${d(t.second)}';
}

String relatorioTexto(Map<String, dynamic> s) {
  final b = StringBuffer();
  b.writeln('UNIVERSE DECIPHER - RELATORIO DE SESSAO');
  b.writeln('Inicio: ${s['inicio']}');
  b.writeln('Fim: ${s['fim']}');
  b.writeln('Sessao de controlo (sem falar): ${s['controlo'] == true ? 'sim' : 'nao'}');
  b.writeln('Campo medio: ${(s['campoMedio'] as num?)?.toStringAsFixed(2)} uT, desvio ${(s['desvio'] as num?)?.toStringAsFixed(2)}, limiar ${s['limiar']}');
  final ev = (s['eventos'] as List?) ?? [];
  b.writeln('Eventos: ${ev.length}');
  final segC = (s['segundosControlo'] as num?)?.toDouble() ?? 0;
  final segF = (s['segundosFala'] as num?)?.toDouble() ?? 0;
  var nC = 0, nF = 0, nSusp = 0;
  for (final e in ev) {
    final m = Map<String, dynamic>.from(e as Map);
    if (m['tipo'] != 'magnetico') continue;
    final c = m['ctx'];
    final emControlo = c is Map && c['modoControlo'] == true;
    if (emControlo) { nC++; } else { nF++; }
    if (m['suspeito'] == true) nSusp++;
  }
  b.writeln('');
  b.writeln('RESUMO DAS ANOMALIAS MAGNETICAS');
  b.writeln('A falar: $nF em ${(segF / 60).toStringAsFixed(1)} min'
      '${segF > 0 ? ' (${(nF / (segF / 60)).toStringAsFixed(2)} por min)' : ''}');
  b.writeln('Controlo (nao fala): $nC em ${(segC / 60).toStringAsFixed(1)} min'
      '${segC > 0 ? ' (${(nC / (segC / 60)).toStringAsFixed(2)} por min)' : ''}');
  b.writeln('Com movimento do telemovel (provavel artefacto): $nSusp');
  b.writeln('Se o ritmo for parecido a falar e em controlo, a voz da app nao esta a mudar nada.');
  final h = sha256.convert(utf8.encode(jsonEncode([s['eventos'], s['amostras']]))).toString();
  b.writeln('Assinatura SHA-256 dos dados: $h');
  b.writeln('');
  for (final e in ev) {
    final m = Map<String, dynamic>.from(e as Map);
    final v = m['valor'];
    b.write('${_hhmmss(m['t'].toString())}  [${m['tipo']}]  ${m['texto']}');
    if (v is num) b.write('  (campo ${v.toStringAsFixed(2)})');
    final cx = m['ctx'];
    if (cx is Map) b.write('  [z ${cx['z']}, mov ${cx['movimento']}, giro ${cx['giro']}, origem ${cx['origem']}]');
    if (cx is Map && cx['foto'] != null) b.write('  <com foto>');
    if (m['suspeito'] == true) b.write('  <telemovel a mexer>');
    if (m['traducao'] != null) b.write('  -> ${m['traducao']}');
    b.writeln();
  }
  return b.toString();
}

Future<void> partilharRelatorio(Map<String, dynamic> s) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/sessao_${s['id']}.txt');
  await f.writeAsString(relatorioTexto(s));
  await Share.shareXFiles([XFile(f.path, mimeType: 'text/plain')], text: 'Relatório Universe Decipher');
}

class SessoesPage extends StatefulWidget {
  const SessoesPage({super.key});
  @override
  State<SessoesPage> createState() => _SessoesPageState();
}

class _SessoesPageState extends State<SessoesPage> {
  List<Map<String, dynamic>> sessoes = [];
  final reprodutor = AudioPlayer();

  @override
  void initState() { super.initState(); carregar(); }

  Future<void> carregar() async {
    final l = await listarSessoes();
    if (mounted) setState(() => sessoes = l);
  }

  @override
  void dispose() { reprodutor.dispose(); super.dispose(); }

  Future<void> ouvir(String path, bool inverso) async {
    try {
      await reprodutor.stop();
      if (!inverso) {
        await reprodutor.play(DeviceFileSource(path));
      } else {
        final w = await File(path).readAsBytes();
        await reprodutor.play(BytesSource(inverterWav(w)));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sessões guardadas')),
        body: sessoes.isEmpty
            ? const Center(child: Text('Ainda não há sessões. Carrega em Parar no fim de cada sessão.'))
            : ListView(children: [
                for (final s in sessoes) _cartao(s),
              ]),
      );

  Widget _cartao(Map<String, dynamic> s) {
    final ev = ((s['eventos'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final audio = s['audio'] as String?;
    final ini = DateTime.tryParse(s['inicio'].toString())?.toLocal();
    final titulo = ini == null ? 'Sessão' : '${ini.day}/${ini.month}/${ini.year} ${_hhmmss(s['inicio'].toString())}';
    return ExpansionTile(
      title: Text('$titulo${s['controlo'] == true ? ' · controlo' : ''}'),
      subtitle: Text('${ev.length} eventos${audio != null ? ' · com áudio' : ''}'),
      children: [
        Wrap(spacing: 8, children: [
          TextButton(onPressed: () => partilharRelatorio(s), child: const Text('Exportar')),
          if (audio != null) TextButton(onPressed: () => ouvir(audio, false), child: const Text('Ouvir')),
          if (audio != null) TextButton(onPressed: () => ouvir(audio, true), child: const Text('Ao contrário')),
          if (audio != null)
            TextButton(
                onPressed: () => Share.shareXFiles([XFile(audio, mimeType: 'audio/wav')]),
                child: const Text('Partilhar áudio')),
          TextButton(
              onPressed: () async { await apagarSessao(s['id'] as int); carregar(); },
              child: const Text('Apagar')),
        ]),
        for (final e in ev.take(200))
          ListTile(
            dense: true,
            leading: (e['ctx'] is Map && (e['ctx'] as Map)['foto'] != null && File((e['ctx'] as Map)['foto'].toString()).existsSync())
                ? GestureDetector(
                    onTap: () => showDialog(
                        context: context,
                        builder: (_) => Dialog(child: Image.file(File((e['ctx'] as Map)['foto'].toString())))),
                    child: Image.file(File((e['ctx'] as Map)['foto'].toString()), width: 44, height: 44, fit: BoxFit.cover))
                : null,
            title: Text(e['texto'].toString()),
            subtitle: Text('${_hhmmss(e['t'].toString())} · ${e['tipo']}${e['suspeito'] == true ? ' · telemóvel a mexer' : ''}'),
          ),
      ],
    );
  }
}

// ---------------- Modo SLS: figuras de corpos detetadas pela câmara ----------------
// Usa um modelo de IA de deteção de pessoas (ML Kit). Só desenha corpos que o
// modelo reconhece na imagem; não deteta espíritos.
typedef Figura = Map<PoseLandmarkType, Offset>;

class DetetorFiguras {
  PoseDetector? _d;
  PoseDetector get _det => _d ??= PoseDetector(options: PoseDetectorOptions(mode: PoseDetectionMode.stream));
  bool _ocupado = false;

  Future<List<Figura>?> detetar(CameraImage img, CameraDescription cam) async {
    if (_ocupado) return null;
    _ocupado = true;
    try {
      final rot = InputImageRotationValue.fromRawValue(cam.sensorOrientation);
      final fmt = InputImageFormatValue.fromRawValue(img.format.raw);
      if (rot == null || fmt != InputImageFormat.nv21 || img.planes.isEmpty) return null;
      final pl = img.planes.first;
      final input = InputImage.fromBytes(
        bytes: pl.bytes,
        metadata: InputImageMetadata(
          size: Size(img.width.toDouble(), img.height.toDouble()),
          rotation: rot,
          format: InputImageFormat.nv21,
          bytesPerRow: pl.bytesPerRow,
        ),
      );
      final girado = rot == InputImageRotation.rotation90deg || rot == InputImageRotation.rotation270deg;
      final w = (girado ? img.height : img.width).toDouble();
      final h = (girado ? img.width : img.height).toDouble();
      final poses = await _det.processImage(input);
      final out = <Figura>[];
      for (final p in poses) {
        final f = <PoseLandmarkType, Offset>{};
        p.landmarks.forEach((k, v) {
          if (v.likelihood > 0.5) f[k] = Offset(v.x / w, v.y / h);
        });
        if (f.length >= 6) out.add(f);
      }
      return out;
    } catch (_) {
      return null;
    } finally {
      _ocupado = false;
    }
  }

  void libertar() { _d?.close(); }
}

class SlsPintor extends CustomPainter {
  final List<Figura> figuras;
  SlsPintor(this.figuras);
  static const ossos = [
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
  ];
  @override
  void paint(Canvas c, Size s) {
    final ponto = Paint()..color = Colors.white.withOpacity(0.22);
    for (double y = 6; y < s.height; y += 14) {
      for (double x = 6; x < s.width; x += 14) {
        c.drawCircle(Offset(x, y), 0.9, ponto);
      }
    }
    final linha = Paint()
      ..color = Colors.lightGreenAccent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    Offset o(Offset n) => Offset(n.dx * s.width, n.dy * s.height);
    for (final f in figuras) {
      for (final b in ossos) {
        final a = f[b[0]], d = f[b[1]];
        if (a != null && d != null) c.drawLine(o(a), o(d), linha);
      }
      final nariz = f[PoseLandmarkType.nose];
      if (nariz != null) {
        c.drawCircle(o(nariz), 14, linha..style = PaintingStyle.stroke);
        linha.style = PaintingStyle.fill;
      }
      for (final v in f.values) { c.drawCircle(o(v), 3.5, linha); }
    }
  }
  @override
  bool shouldRepaint(covariant SlsPintor o) => true;
}


// ---------------- Mapa de mudanças da câmara ----------------
// diffs: mudança de luminosidade de cada célula face ao ambiente medido (já sem a
// variação global da exposição automática). Células: cols x lins (já na orientação do ecrã).
class MapaMudancas extends CustomPainter {
  final List<double> diffs;
  final int cols, lins;
  MapaMudancas(this.diffs, this.cols, this.lins);
  @override
  void paint(Canvas c, Size s) {
    if (diffs.length != cols * lins) return;
    final cw = s.width / cols, ch = s.height / lins;
    for (var j = 0; j < lins; j++) {
      for (var i = 0; i < cols; i++) {
        final d = diffs[j * cols + i];
        final a = (d.abs() / 60).clamp(0.0, 1.0);
        if (d.abs() < 14) continue; // abaixo disto é ruído
        final cor = (d > 0 ? Colors.orangeAccent : Colors.lightBlueAccent).withOpacity(0.15 + 0.5 * a);
        c.drawRect(Rect.fromLTWH(i * cw, j * ch, cw, ch), Paint()..color = cor);
      }
    }
  }
  @override
  bool shouldRepaint(covariant MapaMudancas o) => true;
}
