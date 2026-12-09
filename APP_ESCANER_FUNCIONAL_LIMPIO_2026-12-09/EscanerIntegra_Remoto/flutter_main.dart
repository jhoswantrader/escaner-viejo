import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';

const String servidor = 'http://172.16.14.153:8766';
const String tokenRemoto = '30568608';

void main() {
  runApp(const EscanerIntegraApp());
}

class EscanerIntegraApp extends StatelessWidget {
  const EscanerIntegraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Escáner Integra',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF145DA0)),
        useMaterial3: true,
      ),
      home: const EscanerPage(),
    );
  }
}

class ProductoFila {
  final TextEditingController producto = TextEditingController();
  final TextEditingController pantalla = TextEditingController();
  bool core = false;

  void dispose() {
    producto.dispose();
    pantalla.dispose();
  }
}

class EscanerPage extends StatefulWidget {
  const EscanerPage({super.key});

  @override
  State<EscanerPage> createState() => _EscanerPageState();
}

class _EscanerPageState extends State<EscanerPage> {
  final List<ProductoFila> filas = List.generate(10, (_) => ProductoFila());
  bool enviando = false;
  String estado = 'Consultando conexión…';

  @override
  void initState() {
    super.initState();
    consultarEstado();
  }

  @override
  void dispose() {
    for (final fila in filas) {
      fila.dispose();
    }
    super.dispose();
  }

  Future<void> consultarEstado() async {
    try {
      final respuesta = await http
          .get(Uri.parse('$servidor/estado'))
          .timeout(const Duration(seconds: 4));
      if (respuesta.statusCode == 200) {
        final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
        if (mounted) setState(() => estado = datos['estado']?.toString() ?? 'Conectado');
      } else {
        if (mounted) setState(() => estado = 'Servidor respondió: ${respuesta.statusCode}');
      }
    } catch (_) {
      if (mounted) {
        setState(() => estado = 'Sin conexión. Revisa Wi-Fi, servidor y firewall.');
      }
    }
  }

  Future<String?> escanearCodigo(String titulo) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool detectado = false;
        return AlertDialog(
          title: Text(titulo),
          content: SizedBox(
            width: 360,
            height: 360,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MobileScanner(
                onDetect: (capture) {
                  if (detectado) return;
                  for (final barcode in capture.barcodes) {
                    final valor = barcode.rawValue?.trim();
                    if (valor != null && valor.isNotEmpty) {
                      detectado = true;
                      Navigator.of(dialogContext).pop(valor);
                      break;
                    }
                  }
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> escanearProducto(int indice) async {
    final codigo = await escanearCodigo('Escanear producto ${indice + 1}');
    if (codigo != null && mounted) {
      setState(() => filas[indice].producto.text = codigo);
    }
  }

  Future<void> escanearPantalla(int indice) async {
    final codigo = await escanearCodigo('Escanear pantalla ${indice + 1}');
    if (codigo != null && mounted) {
      setState(() => filas[indice].pantalla.text = codigo);
    }
  }

  Future<void> enviarLote() async {
    if (enviando) return;
    final productos = <Map<String, dynamic>>[];

    for (var i = 0; i < filas.length; i++) {
      final producto = filas[i].producto.text.trim();
      final pantalla = filas[i].pantalla.text.trim();

      if (producto.isEmpty && pantalla.isEmpty) continue;
      if (producto.isEmpty || pantalla.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Completa producto y pantalla en la fila ${i + 1}.')),
        );
        return;
      }
      productos.add({
        'producto': producto,
        'pantalla': pantalla,
        'core': filas[i].core,
      });
    }

    if (productos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escanea al menos un producto y una pantalla.')),
      );
      return;
    }

    setState(() => enviando = true);
    try {
      final respuesta = await http
          .post(
            Uri.parse('$servidor/procesar'),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'X-Token': tokenRemoto,
              'X-Lote-ID': DateTime.now().microsecondsSinceEpoch.toString(),
            },
            body: jsonEncode({'productos': productos}),
          )
          .timeout(const Duration(seconds: 12));

      final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
      if (respuesta.statusCode == 202) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lote enviado: ${datos['cantidad']} producto(s).')),
        );
        setState(() {
          for (final fila in filas) {
            fila.producto.clear();
            fila.pantalla.clear();
            fila.core = false;
          }
          estado = 'Lote enviado; actualiza el estado para ver el progreso.';
        });
      } else {
        throw Exception(datos['error'] ?? 'Error HTTP ${respuesta.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  Future<void> limpiar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Limpiar lote'),
        content: const Text('¿Borrar todos los códigos ingresados?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Limpiar')),
        ],
      ),
    );
    if (confirmado == true && mounted) {
      setState(() {
        for (final fila in filas) {
          fila.producto.clear();
          fila.pantalla.clear();
          fila.core = false;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escáner Integra'),
        actions: [
          IconButton(
            tooltip: 'Actualizar estado',
            onPressed: consultarEstado,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Text('PC: 172.16.14.153:8766\nEstado: $estado'),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: filas.length,
                itemBuilder: (context, i) {
                  final fila = filas[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Producto ${i + 1}', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: fila.producto,
                                  decoration: const InputDecoration(
                                    labelText: 'Código producto',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Escanear producto',
                                onPressed: () => escanearProducto(i),
                                icon: const Icon(Icons.qr_code_scanner),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: fila.pantalla,
                                  decoration: const InputDecoration(
                                    labelText: 'Código pantalla',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Escanear pantalla',
                                onPressed: () => escanearPantalla(i),
                                icon: const Icon(Icons.document_scanner_outlined),
                              ),
                            ],
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text('Modo CORE'),
                            value: fila.core,
                            onChanged: (value) => setState(() => fila.core = value ?? false),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: enviando ? null : limpiar,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Limpiar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: enviando ? null : enviarLote,
                      icon: enviando
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                      label: Text(enviando ? 'Enviando…' : 'Enviar lote'),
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
}
